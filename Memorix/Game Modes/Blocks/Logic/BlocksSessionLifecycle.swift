import SwiftUI
import SQLite


// prepares the database and loads session data for blocks mode
func setupBlocksDatabaseAndSession(setName: String, blocksDAO: BlocksSessionDAO, onSetup: @escaping (Connection?, Int?, Int?, Int, [String: Int], [Int: AdaptiveCardSelector.SM2FlashcardData]) -> Void)
{
    do
    {
        _ = try DatabaseManager.checkIfDatabaseExists()
    }
    catch
    {
        onSetup(nil, nil, nil, 0, [:], [:])
        return
    }

    // opens the shared sqlite database
    guard let _database = try? Connection(DatabaseManager.databaseURL.path)
    else
    {
        onSetup(nil, nil, nil, 0, [:], [:])
        return
    }

    // resolves the current user id when logged in
    var _userId: Int? = nil
    if let _username = UserSession.currentUsername
    {
        _userId = SetPersistence.databaseUserId(for: _username, database: _database)
    }

    // resolves the set id for the provided set name
    var _setId: Int? = nil

    let _sql =
        """
        SELECT id
        FROM flashcard_sets
        WHERE name=?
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
        if let _id = _row[0] as? Int64
        {
            _setId = Int(_id)
        }
        else if let _id = _row[0] as? Int
        {
            _setId = _id
        }
    }


    var _highScore = 0

    // starts a session when both user and set are available
    if let _userId = _userId, let _setId = _setId
    {
        _ = blocksDAO.startSession(userId: _userId, setId: _setId)
        _highScore = blocksDAO.getHighScore(userId: _userId, setId: _setId)

        // loads set flashcards so ids and sm2 data can be preloaded
        guard let _setURL = UserSession.getSetURL(for: setName)
        else
        {
            onSetup(_database, _userId, _setId, _highScore, [:], [:])
            return
        }

        // creates stable mapping for the adaptive scheduler
        let _allCards = MarkupParser.loadFlashcardsFromJSON(fileURL: _setURL)
        let _flashcardIdMapping = AdaptiveCardSelector.findFlashcardID(setId: _setId, flashcards: _allCards)

        let _flashcardSM2Progress = AdaptiveCardSelector.getSM2FlashcardData(userId: _userId, setId: _setId)

        onSetup(_database, _userId, _setId, _highScore, _flashcardIdMapping, _flashcardSM2Progress)
        return
    }

    onSetup(_database, _userId, _setId, _highScore, [:], [:])
}

// finalises the session and persists game results
func finishBlocksGame(answeredQuestions: [(question: Flashcard, isCorrect: Bool)], database: Connection?, userId: Int?, setId: Int?, sessionStarted: Bool, sessionEnded: Bool, finalScore: Int, blocksPlaced: Int, linesCleared: Int, hintsRemaining: Int, placementJSON: String, blocksDAO: BlocksSessionDAO, scheduler: SM2Scheduler, onComplete: @escaping (Bool, Int) -> Void) //OBJECTIVE GM-3.8, GM-3.9
{
    guard let userId = userId, let setId = setId
    else
    {
        onComplete(false, 0)
        return
    }

    // updates flashcard progress based on answers
    for _answeredQuestion in answeredQuestions
    {
        let _question = _answeredQuestion.question
        let _isCorrect = _answeredQuestion.isCorrect

        let _score: Score
        if _isCorrect
        {
            _score = .good
        }
        else
        {
            _score = .blackout
        }

        let _evaluation = Evaluation(score: _score)

        if let _flashcardId = ensureBlocksFlashcardId(question: _question, database: database, setId: setId),
        let _database = database
        {
            scheduler.updateProgress(database: _database, for: Int(_flashcardId), userId: userId, evaluation: _evaluation)
        }
    }

    // ensures the session is valid before saving results
    guard sessionStarted, !sessionEnded
    else
    {
        onComplete(false, 0)
        return
    }
    do
    {
        _ = try DatabaseManager.checkIfDatabaseExists()
    }
    catch
    {
        onComplete(false, 0)
        return
    }


    // opens a fresh connection for the final write
    guard let _database = try? Connection(DatabaseManager.databaseURL.path)
    else
    {
        onComplete(false, 0)
        return
    }


    do {
        _ = try _database.run("PRAGMA foreign_keys = ON;")
    }
    catch {
        _ = error
    }
    // counts correct answers for session stats
    var _questionsCorrect = 0
    for _item in answeredQuestions
    {
        if _item.isCorrect
        {
            _questionsCorrect += 1
        }
    }

    // persists all results in one write
    let _result = blocksDAO.completeSessionWithConnection(database: _database, userId: userId, setId: setId, finalScore: finalScore, blocksPlaced: blocksPlaced, linesCleared: linesCleared, hintsUsed: 3 - hintsRemaining, questionsCorrect: _questionsCorrect, questionsTotal: answeredQuestions.count, placementData: placementJSON)
    switch _result
    {
        case .success(_):
            GameSessionTracker.shared.endSessionWithConnection(database: _database, userId: userId, setId: setId, mode: .blocks)
            onComplete(true, finalScore)
        case .failure(_):
            onComplete(false, 0)
    }
}
