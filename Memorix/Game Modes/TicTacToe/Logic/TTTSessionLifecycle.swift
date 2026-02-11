import Foundation
import SQLite

// database setup logic
func setupTicTacToeDatabaseAndSession(setName: String, onSetup: @escaping (Connection?, Int?, Int?, Double, [Int: SM2Snapshot], [String: Int], TTTAIConfig) -> Void)
{
    do
    {
        _ = try DatabaseManager.checkIfDatabaseExists()
    }
    catch
    {
        onSetup(nil, nil, nil, 0.0, [:], [:], TTTAIConfig(depth: 4, tau: 0.5))
        return
    }

    // open database connection
    guard let _database = try? Connection(DatabaseManager.databaseURL.path)
    else
    {
        onSetup(nil, nil, nil, 0.0, [:], [:], TTTAIConfig(depth: 4, tau: 0.5))
        return
    }

    // enable foreign keys
    do {
        _ = try _database.run("PRAGMA foreign_keys = ON;")
    }
    catch {
        _ = error
    }
    var userId: Int? = nil
    // get user ID from UserSession
    if let username = UserSession.currentUsername
    {
        userId = SetPersistence.databaseUserId(for: username, database: _database)
    }


    var setId: Int? = nil
    // read set id from database
    let _sql =
        """
        SELECT id
        FROM flashcard_sets
        WHERE name = ?
        LIMIT 1;
        """

    let _statement = {
        do {
            return Optional(try _database.prepare(_sql, setName))
        }
        catch {
            return nil
        }
    }()
    if let _row = _statement?.makeIterator().next()
    {
        // read first column
        if let id = _row[0] as? Int64
        {
            setId = Int(id)
        }
        else if let id = _row[0] as? Int
        {
            setId = id
        }
    }


    var userTheta: Double = 0.0
    var flashcardSM2Progress: [Int: SM2Snapshot] = [:]
    var flashcardIdMapping: [String: Int] = [:]
    var aiConfig = TTTAIConfig(depth: 4, tau: 0.5)

    // fetch user theta for adaptive AI
    if let userId = userId, let setId = setId
    {
        let _thetaSQL =
            """
            SELECT user_theta
            FROM set_progress
            WHERE user_id = ? AND set_id = ?
            LIMIT 1;
            """

        let _thetaStatement = {
            do {
                return Optional(try _database.prepare(_thetaSQL, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _thetaStatement?.makeIterator().next()
        {
            // read first column
            if let theta = _row[0] as? Double
            {
                userTheta = theta
            }
            else if let theta = _row[0] as? Int64
            {
                userTheta = Double(theta)
            }
            else if let theta = _row[0] as? Int
            {
                userTheta = Double(theta)
            }
        }

        // configure AI based on user theta
        aiConfig = TTTAIConfig.adaptive(userTheta: userTheta)

        // prefetch SM2 data for adaptive question selection
        let questionSelector = TTTQuestionSelector()
        flashcardSM2Progress = questionSelector.prefetchFlashcardData(userId: userId, setId: setId)

        // load flashcards and create ID mapping
        let flashcards = loadTicTacToeCardsFromSet(setName: setName)
        flashcardIdMapping = questionSelector.createFlashcardIdMapping(userId: userId, setId: setId, flashcards: flashcards)
    }

    onSetup(_database, userId, setId, userTheta, flashcardSM2Progress, flashcardIdMapping, aiConfig)
}


// game completion logic


// finishes the game and persists results
func finishTicTacToeGame(gameState: TicTacToeGameState, gameStats: TTTGameStats, gameMoves: [TTTMove], aiConfig: TTTAIConfig, userId: Int?, setId: Int?, sessionStarted: Bool, sessionEnded: Bool, onComplete: @escaping (String?, String?) -> Void) //OBJECTIVE GM-5.8
{
    // determine result
    let result: String
    switch gameState
    {
    case .won(let player, _):
        if player == .x
        {
            result = "win"
        }
        else
        {
            result = "loss"
        }
    case .draw:
        result = "draw"
    default:
        result = "draw"
    }


    // persist game using DAO
    if let userId = userId, let setId = setId
    {
        let persistResult = TTTSessionDAO.shared.persistGame(userId: userId, setId: setId, gameStats: gameStats, moves: gameMoves, result: result, aiDepth: aiConfig.depth, aiTau: aiConfig.tau)

        switch persistResult
        {
        case .success(_):
            // end session tracking
            if sessionStarted, !sessionEnded
            {
                do
                {
                    _ = try DatabaseManager.checkIfDatabaseExists()
                }
                catch
                {
                    onComplete("success", nil)
                    return
                }

                // open database connection
                guard let _database = try? Connection(DatabaseManager.databaseURL.path)
                else
                {
                    onComplete("success", nil)
                    return
                }
                // enable foreign keys
                do {
                    _ = try _database.run("PRAGMA foreign_keys = ON;")
                }
                catch {
                    _ = error
                }
                // end the session in the database first
                guard TTTSessionDAO.shared.endActiveSessionWithConnection(database: _database, userId: userId, setId: setId) != nil
                else
                {
                    // no active session to end - user likely exited without starting
                    onComplete("success", nil)
                    return
                }

                // then call GameSessionTracker which will check achievements
                GameSessionTracker.shared.endSessionWithConnection(database: _database, userId: userId, setId: setId, mode: GameMode.ticTacToe)
            }
            onComplete("success", nil)
        case .failure(let error):
            onComplete("failed", error.message)
        }
    }
    else
    {
        onComplete("success", nil)
    }
}

// session cleanup logic
func cleanupTicTacToeSession(database: Connection?, userId: Int?, setId: Int?, sessionStarted: Bool, sessionEnded: Bool)
{
    guard let userId = userId else
    {
        return
    }
    guard let setId = setId else
    {
        return
    }

    if let database = database
    {
        // check if session has any finished games
        let _hasGames = TTTSessionDAO.shared.hasSessionWithGames(database: database, userId: userId, setId: setId)

        if !_hasGames
        {
            // no games finished, delete any empty session
            _ = TTTSessionDAO.shared.deleteEmptySessionWithConnection(database: database, userId: userId, setId: setId)
        }
        else
        {
            // games were finished, end the session normally
            _ = TTTSessionDAO.shared.endActiveSessionWithConnection(database: database, userId: userId, setId: setId)

            // end GameSessionTracker session since games were finished
            if sessionStarted, !sessionEnded
            {
                GameSessionTracker.shared.endSessionWithConnection(database: database, userId: userId, setId: setId, mode: GameMode.ticTacToe)
            }
        }
    }
    else
    {
        // no database connection, use async endSession
        TTTSessionDAO.shared.endSession(userId: userId, setId: setId)
    }
}
