import Foundation
import SQLite

extension NewSetViewModel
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
            guard let _db = self.openDatabase() else
            {
                DispatchQueue.main.async
                {
                    self.clearDataMessage = "Failed to access database."
                    self.showClearDataResult = true
                }
                return
            }

            let _userId = self.resolveUserId(_db, username: _username)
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

            let _setId = self.resolveSetId(_db, userId: _userId, filePath: _fileURL.path)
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
            let _deleteFlashcardProgressSQL = """
                DELETE
                FROM flashcard_progress
                WHERE user_id = ? AND flashcard_id IN (
                    SELECT id
                    FROM flashcards
                    WHERE set_id = ?
                );
            """

            // deletes related session data
            let _statements: [(String, [Binding?])] = [
                (_deleteFlashcardProgressSQL, [_userId, _setId]),
                ("""
                DELETE
                FROM set_progress
                WHERE user_id = ? AND set_id = ?;
                """, [_userId, _setId]),
                ("""
                DELETE
                FROM ladder_sessions
                WHERE user_id = ? AND set_id = ?;
                """, [_userId, _setId]),
                ("""
                DELETE
                FROM game_sessions
                WHERE user_id = ? AND set_id = ?;
                """, [_userId, _setId]),
                ("""
                DELETE
                FROM quiz_sessions
                WHERE user_id = ? AND set_id = ?;
                """, [_userId, _setId]),
                ("""
                DELETE
                FROM flashcard_review_sessions
                WHERE user_id = ? AND set_id = ?;
                """, [_userId, _setId]),
                ("""
                DELETE
                FROM ttt_sessions
                WHERE user_id = ? AND set_id = ?;
                """, [_userId, _setId]),
                ("""
                DELETE
                FROM blocks_sessions
                WHERE user_id = ? AND set_id = ?;
                """, [_userId, _setId])
            ]

            // runs the delete statements
            for _statement in _statements
            {
                let _sql = _statement.0
                let _bindings = _statement.1
                let _ = try? _db.run(_sql, _bindings)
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
            guard let _db = self.openDatabase() else
            {
                return
            }

            let _userId = self.resolveUserId(_db, username: _username)
            if _userId == 0
            {
                return
            }

            let _setId = self.resolveSetId(_db, userId: _userId, filePath: _setURL.path)
            if _setId == 0
            {
                return
            }

            // queries for the average difficulty
            let _sql = """
                SELECT avg_difficulty
                FROM set_progress
                WHERE user_id = ? AND set_id = ?
                LIMIT 1;
            """

            // reads the average value
            var _avg: Double = 0.0
            if let _row = (try? _db.prepare(_sql, [_userId, _setId]))?.makeIterator().next()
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
                    _avg = _value
                }
            }

            DispatchQueue.main.async
            {
                // updates the label text
                if _avg > 0
                {
                    self.difficultyLevelText = DifficultyLabeler.label(forAverage: _avg)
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
            guard let _db = self.openDatabase() else
            {
                return
            }

            let _userId = self.resolveUserId(_db, username: _username)
            if _userId == 0
            {
                return
            }

            let _setId = self.resolveSetId(_db, userId: _userId, filePath: _setURL.path)
            if _setId == 0
            {
                return
            }

            // collects totals per mode
            var _counts: [String: Int] = [:]
            let _modes: [(String, String)] = [
                ("Flashcard", "flashcard_review_sessions"),
                ("Quiz", "quiz_sessions"),
                ("Blocks", "blocks_sessions"),
                ("Memory Ladder", "ladder_sessions"),
                ("Tic Tac Toe", "ttt_sessions")
            ]

            // counts sessions per mode
            for _mode in _modes
            {
                let _modeName = _mode.0
                let _tableName = _mode.1
                let _sql = """
                SELECT COUNT(*)
                FROM \(_tableName)
                WHERE user_id = ?
                  AND set_id = ?
                  AND ended_at IS NOT NULL;
                """
                if let _row = (try? _db.prepare(_sql, [_userId, _setId]))?.makeIterator().next()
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
        let _dbReady = try? DatabaseManager.ensureDatabaseExists()
        if _dbReady == nil
        {
            return nil
        }

        // opens the connection
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }

        // enables foreign keys
        let _ = try? _db.run("PRAGMA foreign_keys = ON;")
        return _db
    }

    // resolves a user id
    private func resolveUserId(_ db: Connection, username: String) -> Int64
    {
        // reads the user id
        let _sql = """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1;
        """

        var _userId: Int64 = 0
        if let _row = (try? db.prepare(_sql, [username]))?.makeIterator().next()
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
    private func resolveSetId(_ db: Connection, userId: Int64, filePath: String) -> Int64
    {
        // reads the set id
        let _sql = """
            SELECT id
            FROM flashcard_sets
            WHERE user_id = ? AND file_path = ?
            LIMIT 1;
        """

        var _setId: Int64 = 0
        if let _row = (try? db.prepare(_sql, [userId, filePath]))?.makeIterator().next()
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
