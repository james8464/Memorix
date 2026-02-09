import Foundation
import SQLite

public class DatabaseOperations
{


    // centralised Database Operations

    // create a new user account
    public static func createUser(username: String, passwordHash: String, recoveryCodeHash: String) -> (success: Bool, error: String?)
    {
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return (success: false, error: "Database initialization failed")
        }
        do
        {
            let _database = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            let _query =
                """
                INSERT INTO users (username, password, recovery_code_hash)
                VALUES (?, ?, ?)
                """

            do
            {
                try _database.run(_query, username, passwordHash, recoveryCodeHash)
                return (success: true, error: nil)
            }
            catch let error as SQLite.Result
            {
                if case .error(_, let code, _) = error, code == 19
                {
                    return (success: false, error: "Username already exists")
                }
                return (success: false, error: "Failed to create user account")
            }
            catch
            {
                return (success: false, error: "Failed to create user account")
            }
        }
        catch
        {
            return (success: false, error: "Could not connect to database")
        }
    }

    // get user's ID from their username
    public static func getUserByUsername(_ username: String) -> (id: Int, passwordHash: String, recoveryCodeHash: String?)?
    {
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return nil
        }
        do
        {
            let _database = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            let _query =
                """
                SELECT id, password, recovery_code_hash
                FROM users
                WHERE username = ?
                """

            let _statement = try _database.prepare(_query, username)
            if let _row = _statement.makeIterator().next()
            {
                if let _id = _row[0] as? Int64,
                   let _passwordHash = _row[1] as? String
                {
                    let _recoveryCodeHash = _row[2] as? String
                    return (id: Int(_id), passwordHash: _passwordHash, recoveryCodeHash: _recoveryCodeHash)
                }
            }
            return nil
        }
        catch
        {
            return nil
        }
    }

    // update user password
    public static func updateUserPassword(username: String, newPasswordHash: String) -> (success: Bool, error: String?)
    {
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return (success: false, error: "Database initialization failed")
        }
        do
        {
            let _database = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            let _query =
                """
                UPDATE users
                SET password = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now')
                WHERE username = ?
                """

            try _database.run(_query, newPasswordHash, username)

            if _database.changes > 0
            {
                return (success: true, error: nil)
            }
            else
            {
                return (success: false, error: "Username not found")
            }
        }
        catch
        {
            return (success: false, error: "Failed to update password")
        }
    }

    // delete user
    public static func deleteUser(_ userId: Int) -> Bool
    {
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return false
        }
        do
        {
            let _database = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            let _query =
                """
                DELETE FROM users
                WHERE id = ?
                """

            try _database.run(_query, userId)
            return true
        }
        catch
        {
            return false
        }
    }

    // create flashcard set
    public static func createFlashcardSet(name: String, userId: Int, filePath: String) -> Bool
    {
        do
        {
            // is database is ready?
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return false
        }

        do
        {
            // open database connection
            let _database = try Connection(DatabaseManager.databaseURL.path)

            // insert the new set record
            let _query =
                """
                INSERT INTO flashcard_sets (name, user_id, file_path)
                VALUES (?, ?, ?)
                """

            try _database.run(_query, name, userId, filePath)
            return true
        }
        catch
        {
            return false
        }
    }

    // get flashcard sets for user
    public static func getFlashcardSets(for userId: Int) -> [(id: Int, name: String, filePath: String)]
    {
        do
        {
            // is database ready
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return []
        }

        do
        {
            // open database connection
            let _database = try Connection(DatabaseManager.databaseURL.path)

            // select query
            let _query =
                """
                SELECT id, name, file_path
                FROM flashcard_sets
                WHERE user_id = ?
                """

            var _sets: [(id: Int, name: String, filePath: String)] = []

            // look through all rows for the user
            for _row in try _database.prepare(_query, userId)
            {
                var _idValue: Int?
                if let _id = _row[0] as? Int64
                {
                    _idValue = Int(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _idValue = _id
                }

                let _name = _row[1] as? String
                let _filePath = _row[2] as? String
                if let _idValue = _idValue, let _name = _name, let _filePath = _filePath
                {
                    _sets.append((id: _idValue, name: _name, filePath: _filePath))
                }
            }
            return _sets
        }
        catch
        {
            return []
        }
    }

    // delete flashcard set
    public static func deleteFlashcardSet(_ setId: Int) -> Bool
    {
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return false
        }
        do
        {
            let _database = try Connection(DatabaseManager.databaseURL.path)

            let _query =
                """
                DELETE FROM flashcard_sets
                WHERE id = ?
                """

            try _database.run(_query, setId)
            return true
        }
        catch
        {
            return false
        }
    }

    // centralized Progress Update

    // updates flashcard progress tables
    public static func updateFlashcardProgress(userId: Int64, flashcardId: Int64, quality: Int, useSM2Scheduler: Bool = false)
    {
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
        var _progressId: Int64 = 0
        var _totalAttempts: Int64 = 0
        var _correctAttempts: Int64 = 0
        var _streak: Int64 = 0

        let _findProgressSQL =
            """
            SELECT id, total_attempts, correct_attempts, streak
            FROM flashcard_progress
            WHERE user_id=? AND flashcard_id=?
            LIMIT 1
            """

        let _findProgressStatement = {
            do {
                return Optional(try _database.prepare(_findProgressSQL, userId, flashcardId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _findProgressStatement?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64,
               let _total = _row[1] as? Int64,
               let _correct = _row[2] as? Int64,
               let _streakVal = _row[3] as? Int64
            {
                _progressId = _id
                _totalAttempts = _total
                _correctAttempts = _correct
                _streak = _streakVal
            }
        }

        // create new progress record if it doesn't exist
        if _progressId == 0
        {
            let _nextProgressId = DatabaseManager.nextAvailableId(database: _database, table: "flashcard_progress") ?? 1
            let _insertProgressSQL =
                """
                INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at)
                VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                """

            do {
                _ = try _database.run(_insertProgressSQL, _nextProgressId, userId, flashcardId, 0, 0, 0)
            }
            catch {
                _ = error
            }
            // re-fetch the progress record
            let _refetchStatement = {
                do {
                    return Optional(try _database.prepare(_findProgressSQL, userId, flashcardId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _refetchStatement?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64,
                   let _total = _row[1] as? Int64,
                   let _correct = _row[2] as? Int64,
                   let _streakVal = _row[3] as? Int64
                {
                    _progressId = _id
                    _totalAttempts = _total
                    _correctAttempts = _correct
                    _streak = _streakVal
                }
            }
        }

        // update flashcard progress
        let _newTotal = _totalAttempts + 1
        let _newCorrect = _correctAttempts + (quality == 1 ? 1 : 0)
        let _newStreak = (quality == 1) ? (_streak + 1) : 0

        let _updateProgressSQL =
            """
            UPDATE flashcard_progress
            SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE id=?
            """

        do {
            _ = try _database.run(_updateProgressSQL, _newTotal, _newCorrect, _newStreak, _progressId)
        }
        catch {
            _ = error
        }
        // update set progress - get set_id for this flashcard
        var _setId: Int64 = 0
        let _getSetIdSQL =
            """
            SELECT set_id
            FROM flashcards
            WHERE id=?
            LIMIT 1
            """

        let _getSetIdStatement = {
            do {
                return Optional(try _database.prepare(_getSetIdSQL, flashcardId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _getSetIdStatement?.makeIterator().next()
        {
            if let _setIdVal = _row[0] as? Int64
            {
                _setId = _setIdVal
            }
        }

        // calculate aggregated set statistics
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0

        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=?
            """

        if let _statement = try? _database.prepare(_getFlashcardIdsSQL, _setId)
        {
            for _row in _statement
            {
                if let _id = _row[0] as? Int64
                {
                    _flashcardIds.append(_id)
                }
            }
        }

        // calculate totals for each flashcard
        var _totalSum: Int64 = 0
        var _correctSum: Int64 = 0
        var _difficultySum: Double = 0.0
        var _difficultyCount: Int64 = 0

        for _flashcardId in _flashcardIds
        {
            let _getProgressSQL =
                """
                SELECT total_attempts, correct_attempts, avg_difficulty
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1
                """

            let _progressStatement = {
                do {
                    return Optional(try _database.prepare(_getProgressSQL, userId, _flashcardId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _progressStatement?.makeIterator().next()
            {
                if let _attempts = _row[0] as? Int64,
                   let _correct = _row[1] as? Int64,
                   let _difficulty = _row[2] as? Double
                {
                    _totalSum += _attempts
                    _correctSum += _correct
                    if _difficulty > 0.0
                    {
                        _difficultySum += _difficulty
                        _difficultyCount += 1
                    }
                }
            }
        }


        _setTotalAttempts = _totalSum
        _setCorrectAttempts = _correctSum
        if _difficultyCount > 0
        {
            _setAvgDifficulty = _difficultySum / Double(_difficultyCount)
        }
        else
        {
            _setAvgDifficulty = 0.0
        }

        // calculate due cards for this set
        var _dueToday: Int64 = 0

        // count cards that are due (NULL or past due date)
        for _flashcardId in _flashcardIds
        {
            let _getDueSQL =
                """
                SELECT next_due_at
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1
                """

            let _dueStatement = {
                do {
                    return Optional(try _database.prepare(_getDueSQL, userId, _flashcardId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _dueStatement?.makeIterator().next()
            {
                let _dueAtText = _row[0] as? String
                if _dueAtText == nil
                {
                    _dueToday += 1
                }
                else
                {
                    let _dueAt = _dueAtText!
                    let _now = isoNow()
                    if _dueAt <= _now
                    {
                        _dueToday += 1
                    }
                }
            }
            else
            {
                // no progress record means card is due
                _dueToday += 1
            }
        }

        // simple upsert for set_progress - check if exists first
        let _checkExistsQuery =
            """
            SELECT id
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1
            """

        let _existsStatement = try? _database.prepare(_checkExistsQuery, userId, _setId)
        let _setProgressExists = (_existsStatement?.makeIterator().next() != nil)
        let _now = isoNow()

        if _setProgressExists
        {
            // update existing record
            let _updateQuery =
                """
                UPDATE set_progress
                SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                WHERE user_id=? AND set_id=?
                """

            do {
                _ = try _database.run(_updateQuery, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, _setId)
            }
            catch {
                _ = error
            }
        }
        else
        {
            // insert new record
            let _insertQuery =
                """
                INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                VALUES (?,?,?,?,?,?,?)
                """

            do {
                _ = try _database.run(_insertQuery, userId, _setId, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
            }
            catch {
                _ = error
            }
        }
    }


    // helper function to get current ISO timestamp
    private static func isoNow() -> String
    {
        let _formatter = ISO8601DateFormatter()
        _formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return _formatter.string(from: Date())
    }
}
