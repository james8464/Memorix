import Foundation
import SwiftUI
import SQLite


extension MemoryLadder
{
    // loads game data
    func loadGameData()
    {
        // shows a loading state while the set is read in
        isLoading = true

        guard let _username = UserSession.currentUsername
        else
        {
            isLoading = false
            return
        }

        guard let _root = UserSession.getCurrentUserRoot()
        else
        {
            isLoading = false
            return
        }

        guard let _setUrl = AllSetsActions.findSetFileURL(named: set.name, under: _root)
        else
        {
            isLoading = false
            return
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            // reads the flashcards from the json file
            let _cards = MarkupParser.loadFlashcardsFromJSON(fileURL: _setUrl)

            // preloads any media used by the cards
            var _allMediaPaths: [String] = []
            for _card in _cards
            {
                if let _termPath = _card.termMediaPath, !_termPath.isEmpty
                {
                    _allMediaPaths.append(_termPath)
                }
                if let _defPath = _card.definitionMediaPath, !_defPath.isEmpty
                {
                    _allMediaPaths.append(_defPath)
                }
            }
            MediaCache.shared.preloadMedia(paths: _allMediaPaths)

            // makes sure the database exists before trying to open it
            do {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch {
                return
            }
            let _optionalDatabase = {
                do {
                    return Optional(try Connection(DatabaseManager.databaseURL.path))
                }
                catch {
                    return nil
                }
            }()
            if _optionalDatabase == nil
            {
                return
            }
            guard let _database = _optionalDatabase
            else
            {
                return
            }

            do {
                _ = try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                _ = error
            }
            // starts a tracked session if the set exists in the database
            if let _userId = SetPersistence.databaseUserId(for: _username, database: _database)
            {
                var _setId: Int64 = 0
                let _setSql =
                    """
                    SELECT id
                    FROM flashcard_sets
                    WHERE user_id=? AND file_path=?
                    LIMIT 1;
                    """

                let _setStatement = {
                    do {
                        return Optional(try _database.prepare(_setSql, _userId, _setUrl.path))
                    }
                    catch {
                        return nil
                    }
                }()
                if let _row = _setStatement?.makeIterator().next()
                {
                    if let _id = _row[0] as? Int64
                    {
                        _setId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _setId = Int64(_id)
                    }
                }

                if _setId != 0
                {
                    GameSessionTracker.shared.startSession(userId: _userId, setId: Int(_setId), mode: .memoryLadder)

                    DispatchQueue.main.async
                    {
                        self.sessionUserId = _userId
                        self.sessionSetId = Int(_setId)
                        self.sessionEnded = false
                    }
                }
            }

            // updates ui state back on the main thread
            DispatchQueue.main.async
            {
                self.availableCards = _cards
                self.allAvailableCards = _cards
                self.isLoading = false
            }
        }
    }


    // processes end game
    func endGame()
    {
        gameEnded = true
        timer?.invalidate()
        endSession()
    }


    // resets game
    func resetGame()
    {
        currentLevel = 1
        currentBatch = []
        orderedBatch = []
        currentCardIndex = 0
        showingFront = true
        timeRemaining = 0
        gameStarted = false
        gameEnded = false
        isCorrect = false
        roundScore = 0
        roundResult = .hold
        roundSummary = nil
        totalMsBudget = 0
        effectiveBatchSize = 0
        isBackgrounded = false
        roundAborted = false
        timer?.invalidate()
    }

    // processes end session
    func endSession() //OBJECTIVE GM-4.7
    {

        guard let _userId = sessionUserId
        else
        {
            return
        }
        guard let _setId = sessionSetId
        else
        {
            return
        }

        sessionEnded = true

        // opens the database connection
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return
        }
        let _optionalDatabase2 = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase2 == nil
        {
            return
        }
        guard let _database = _optionalDatabase2
        else
        {
            return
        }
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // deletes the session if nothing was completed
        if roundsCompleted == 0
        {
            _ = LadderSessionDao.shared.deleteEmptySessionWithConnection(database: _database, userId: _userId, setId: _setId)
            return
        }

        // ends the active session row in the database
        guard LadderSessionDao.shared.endActiveSessionWithConnection(database: _database, userId: _userId, setId: _setId) != nil
        else
        {
            // no active session to end - user likely exited without starting
            return
        }

        // lets the tracker finalise achievements using the same connection
        GameSessionTracker.shared.endSessionWithConnection(database: _database, userId: _userId, setId: _setId, mode: .memoryLadder)
    }


    // processes start session
    func startSession(for _: FlashcardSet)
    {
        resetGame()
        loadGameData()
    }

}
