import Foundation
import SQLite

extension NewSetViewModel //OBJECTIVE FC-1.1
{
    // clears stored game data
    func clearGameData()
    {
        // requires a saved file
        guard let _fileURL = savedFileURL else
        {
            clearDataMessage = "Please save this set before clearing game data."
            showClearDataResult = true
            return
        }
        // requires a signed in user
        guard let _username = UserSession.currentUsername else
        {
            clearDataMessage = "No user is currently logged in."
            showClearDataResult = true
            return
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            // opens the database connection
            guard let _database = self.openDatabase() else
            {
                DispatchQueue.main.async
                {
                    self.clearDataMessage = "Failed to access database."
                    self.showClearDataResult = true
                }
                return
            }

            let _userId = self.resolveUserId(_database, username: _username)
            if _userId == 0
            {
                // handles missing users
                DispatchQueue.main.async
                {
                    self.clearDataMessage = "User not found in database."
                    self.showClearDataResult = true
                }
                return
            }

            let _setId = self.resolveSetId(_database, userId: _userId, filePath: _fileURL.path)
            if _setId == 0
            {
                // handles missing sets
                DispatchQueue.main.async
                {
                    self.clearDataMessage = "Flashcard set not found in database."
                    self.showClearDataResult = true
                }
                return
            }

            // deletes flashcard progress first
            let _deleteFlashcardProgressSQL =
                """
                DELETE FROM flashcard_progress
                WHERE user_id = ? AND flashcard_id IN (
                    SELECT id
                    FROM flashcards
                    WHERE set_id = ?
                );
                """

            let _deleteSetProgressSQL =
                """
                DELETE FROM set_progress
                WHERE user_id = ? AND set_id = ?;
                """

            let _deleteLadderSessionsSQL =
                """
                DELETE FROM ladder_sessions
                WHERE user_id = ? AND set_id = ?;
                """

            let _deleteGameSessionsSQL =
                """
                DELETE FROM game_sessions
                WHERE user_id = ? AND set_id = ?;
                """

            let _deleteQuizSessionsSQL =
                """
                DELETE FROM quiz_sessions
                WHERE user_id = ? AND set_id = ?;
                """

            let _deleteFlashcardReviewSessionsSQL =
                """
                DELETE FROM flashcard_review_sessions
                WHERE user_id = ? AND set_id = ?;
                """

            let _deleteTTTSessionsSQL =
                """
                DELETE FROM ttt_sessions
                WHERE user_id = ? AND set_id = ?;
                """

            let _deleteBlocksSessionsSQL =
                """
                DELETE FROM blocks_sessions
                WHERE user_id = ? AND set_id = ?;
                """

            // deletes related session data
            let _statements: [(String, [Binding?])] = [
                (_deleteFlashcardProgressSQL, [_userId, _setId]), (_deleteSetProgressSQL, [_userId, _setId]),
                (_deleteLadderSessionsSQL, [_userId, _setId]), (_deleteGameSessionsSQL, [_userId, _setId]),
                (_deleteQuizSessionsSQL, [_userId, _setId]), (_deleteFlashcardReviewSessionsSQL, [_userId, _setId]),
                (_deleteTTTSessionsSQL, [_userId, _setId]), (_deleteBlocksSessionsSQL, [_userId, _setId])
            ]

            // processes the delete statements
            for _statement in _statements
            {
                let _sql = _statement.0
                let _bindings = _statement.1
                let _ = try? _database.run(_sql, _bindings)
            }

            DispatchQueue.main.async
            {
                Sound.delete()
                self.clearDataMessage = "Game data has been cleared for this set."
                self.showClearDataResult = true
            }
        }
    }

    // loads set difficulty info
    func loadDifficultyLevel()
    {
        guard let _username = UserSession.currentUsername else
        {
            return
        }

        var _setURL: URL? = nil
        if let _set = editingSet
        {
            _setURL = UserSession.getSetURL(for: _set.name)
        }
        else if let _saved = savedFileURL
        {
            _setURL = _saved
        }

        guard let _setURL else
        {
            return
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            guard let _database = self.openDatabase() else
            {
                return
            }

            let _userId = self.resolveUserId(_database, username: _username)
            if _userId == 0
            {
                return
            }

            let _setId = self.resolveSetId(_database, userId: _userId, filePath: _setURL.path)
	            if _setId == 0
	            {
	                return
	            }

	            // queries for the average difficulty
	            let _sql =
	                """
	                SELECT avg_difficulty
	                FROM set_progress
	                WHERE user_id = ? AND set_id = ?
	                LIMIT 1;
	                """

	            // reads the average value
	            var _average: Double = 0.0
	            if let _row = (try? _database.prepare(_sql, [_userId, _setId]))?.makeIterator().next()
	            {
                var _avgValue: Double? = nil
                if let _value = _row[0] as? Double
                {
                    _avgValue = _value
                }
                else if let _value = _row[0] as? Int64
                {
                    _avgValue = Double(_value)
                }
                if let _value = _avgValue
                {
                    _average = _value
                }
            }

            DispatchQueue.main.async
            {
                // updates the label text
                if _average > 0
                {
                    self.difficultyLevelText = DifficultyLabeler.label(forAverage: _average)
                }
                else
                {
                    self.difficultyLevelText = "—"
                }
            }
        }
    }

    // reads play counts for each mode
    func loadGameModePlayCounts()
    {
        guard let _username = UserSession.currentUsername else
        {
            return
        }

        var _setURL: URL? = nil
        if let _set = editingSet
        {
            _setURL = UserSession.getSetURL(for: _set.name)
        }
        else if let _saved = savedFileURL
        {
            _setURL = _saved
        }

        guard let _setURL else
        {
            return
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            guard let _database = self.openDatabase() else
            {
                return
            }

            let _userId = self.resolveUserId(_database, username: _username)
            if _userId == 0
            {
                return
            }

            let _setId = self.resolveSetId(_database, userId: _userId, filePath: _setURL.path)
            if _setId == 0
            {
                return
            }

            // collects totals per mode
            var _counts: [String: Int] = [:]
            var _modes: [(String, String)] = []
            _modes.append(("Flashcard", "flashcard_review_sessions"))
            _modes.append(("Quiz", "quiz_sessions"))
            _modes.append(("Blocks", "blocks_sessions"))
            _modes.append(("Memory Ladder", "ladder_sessions"))
            _modes.append(("Tic Tac Toe", "ttt_sessions"))

            // counts sessions per mode
	            for _mode in _modes
	            {
	                let _modeName = _mode.0
	                let _tableName = _mode.1
	                let _sql =
	                    """
	                    SELECT COUNT(*)
	                    FROM \(_tableName)
	                    WHERE user_id = ? AND set_id = ? AND ended_at IS NOT NULL;
	                    """

	                if let _row = (try? _database.prepare(_sql, [_userId, _setId]))?.makeIterator().next()
	                {
	                    var _count: Int? = nil
	                    if let _value = _row[0] as? Int64, _value > 0
                    {
                        _count = Int(_value)
                    }
                    else if let _value = _row[0] as? Int, _value > 0
                    {
                        _count = _value
                    }
                    if let _value = _count
                    {
                        _counts[_modeName] = _value
                    }
                }
            }

            DispatchQueue.main.async
            {
                // updates the published counts
                self.gameModePlayCounts = _counts
            }
        }
    }

    // opens the database
    private func openDatabase() -> Connection?
    {
        // ensures the database exists
        let _dbReady = try? DatabaseManager.checkIfDatabaseExists()
        if _dbReady == nil
        {
            return nil
        }

        // opens the connection
        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }

        // enables foreign keys
        let _ = try? _database.run("PRAGMA foreign_keys = ON;")
        return _database
    }

    // resolves a user id
	    private func resolveUserId(_ _database: Connection, username: String) -> Int64
	    {
	        // reads the user id
	        let _sql =
	            """
	            SELECT id
	            FROM users
	            WHERE username = ?
	            LIMIT 1;
	            """

	        var _userId: Int64 = 0
	        if let _row = (try? _database.prepare(_sql, [username]))?.makeIterator().next()
	        {
            if let _id = _row[0] as? Int64
            {
                _userId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _userId = Int64(_id)
            }
        }

        return _userId
    }

    // resolves a set id
	    private func resolveSetId(_ _database: Connection, userId: Int64, filePath: String) -> Int64
	    {
	        // reads the set id
	        let _sql =
	            """
	            SELECT id
	            FROM flashcard_sets
	            WHERE user_id = ? AND file_path = ?
	            LIMIT 1;
	            """

	        var _setId: Int64 = 0
	        if let _row = (try? _database.prepare(_sql, [userId, filePath]))?.makeIterator().next()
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

        return _setId
    }

}
