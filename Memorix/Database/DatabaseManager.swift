import Foundation
import SQLite

public class DatabaseOperations
{
    // creates a new user account
    public static func createUser(username: String, passwordHash: String, recoveryCodeHash: String) -> (success: Bool, error: String?) //OBJECTIVE UA-1.5
    {
        // checks if database file is ready
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return (success: false, error: "Database initialisation failed") // database issue?
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return (success: false, error: "Cant connect to database") // database issue?
        }

        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        // inserts the new user with the hashes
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
        catch let _error as SQLite.Result
        {
            // error handling
            if case .error(_, let _code, _) = _error, _code == 19 {return (success: false, error: "Username already exists")} //OBJECTIVE UA-1.6
            return (success: false, error: "Failed to create user account")
        }
        catch
        {
            return (success: false, error: "Failed to create user account") // database issue/interuption?
        }
    }

    // gets a user record by username
    public static func getUserByUsername(_ username: String) -> (id: Int, passwordHash: String, recoveryCodeHash: String?)?
    {
        // checks to see if  database file is ready
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return nil
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return nil
        }

        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        // loads the account row in question from the database
        let _query =
            """
            SELECT id, password, recovery_code_hash
            FROM users
            WHERE username = ?
            """

        guard let _statement = try? _database.prepare(_query, username)
        else
        {
            return nil
        }

        guard let _row = _statement.makeIterator().next()
        else
        {
            return nil
        }

        // reads the sqlite values
        let _idValue = _row[0]
        if let _id = _idValue as? Int64
        {
            let _passwordValue = _row[1]
            if let _passwordHash = _passwordValue as? String // changes the type to a swift supported type
            {
                // keeps optional recovery hash as optional text
                let _recoveryCodeHash = _row[2] as? String
                let _userId = Int(_id)
                return (id: _userId, passwordHash: _passwordHash, recoveryCodeHash: _recoveryCodeHash)
            }
        }

        return nil
    }

    // updates a user password
    public static func updateUserPassword(username: String, newPasswordHash: String) -> (success: Bool, error: String?)
    {
        // checks to see if database file is ready
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return (success: false, error: "Database initialisation failed") // error handling for database
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return (success: false, error: "Failed to update password") // error handling general
        }


        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        // adds the new password hash and timestamp to the database
        let _query =
            """
            UPDATE users
            SET password = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now')
            WHERE username = ?
            """

        do
        {
            try _database.run(_query, newPasswordHash, username)
        }
        catch
        {
            return (success: false, error: "Failed to update password")
        }

        // checks whether any row was actually updated
        if _database.changes > 0 {return (success: true, error: nil)}
        return (success: false, error: "Username not found")
    }

    // deletes a user record
    public static func deleteUser(_ userId: Int) -> Bool
    {
        // checks that the database file is ready
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return false
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return false
        }

        // enables foreign key checks so cascades are applied
        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        // deletes the target user row
        let _query =
            """
            DELETE FROM users
            WHERE id = ?
            """

        do
        {
            try _database.run(_query, userId)
            return true
        }
        catch
        {
            return false
        }
    }

    // creates a flashcard set
    public static func createFlashcardSet(name: String, userId: Int, filePath: String) -> Bool //OBJECTIVE FS-1.7
    {
        // checks that the database file is ready
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return false
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return false
        }

        // inserts a saved set reference for this user
        let _query =
            """
            INSERT INTO flashcard_sets (name, user_id, file_path)
            VALUES (?, ?, ?)
            """

        do
        {
            try _database.run(_query, name, userId, filePath)
            return true
        }
        catch
        {
            return false
        }
    }

    // gets flashcard sets for one user
    public static func getFlashcardSets(for userId: Int) -> [(id: Int, name: String, filePath: String)]
    {
        // checks that the database file is ready
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return []
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return []
        }

        // reads all set records for the supplied user
        let _query =
            """
            SELECT id, name, file_path
            FROM flashcard_sets
            WHERE user_id = ?
            """

        guard let _statement = try? _database.prepare(_query, userId)
        else
        {
            return []
        }

        // builds a strongly typed list from sqlite rows
        var _sets: [(id: Int, name: String, filePath: String)] = []
        for _row in _statement
        {
            var _idValue: Int?
            if var _id = _row[0] as? Int64
            {
                _idValue = Int(_id)
            }
            else if var _id = _row[0] as? Int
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

    // deletes a flashcard set
    public static func deleteFlashcardSet(_ setId: Int) -> Bool
    {
        // checks that the database file is ready
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return false
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return false
        }

        // removes a set record by id
        let _query =
            """
            DELETE FROM flashcard_sets
            WHERE id = ?
            """

        do
        {
            try _database.run(_query, setId)
            return true
        }
        catch
        {
            return false
        }
    }

    // updates progress after a flashcard answer
    public static func updateFlashcardProgress(userId: Int64, flashcardId: Int64, quality: Int, useSM2Scheduler: Bool = false) //OBJECTIVE SS-3.2
    {
        // keeps the existing api shape while this flag is unused
        _ = useSM2Scheduler

        // checks that the database file is ready
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return
        }

        // enables foreign key checks for this connection
        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        // loads any existing progress row for this card
        let _findProgressSQL =
            """
            SELECT id, total_attempts, correct_attempts, streak
            FROM flashcard_progress
            WHERE user_id=? AND flashcard_id=?
            LIMIT 1
            """

        var _progressId: Int64 = 0
        var _totalAttempts: Int64 = 0
        var _correctAttempts: Int64 = 0
        var _streak: Int64 = 0

        if let _statement = try? _database.prepare(_findProgressSQL, userId, flashcardId)
        {
            if let _row = _statement.makeIterator().next()
            {
                if let _id = _row[0] as? Int64,
                   let _total = _row[1] as? Int64,
                   let _correct = _row[2] as? Int64,
                   let _streakValue = _row[3] as? Int64
                {
                    _progressId = _id
                    _totalAttempts = _total
                    _correctAttempts = _correct
                    _streak = _streakValue
                }
            }
        }

        // creates the progress row when this is the first attempt
        if _progressId == 0
        {
            let _nextProgressIdOption = DatabaseManager.nextAvailableId(database: _database, table: "flashcard_progress")
            let _nextProgressId: Int64
            if let _nextProgressIdValue = _nextProgressIdOption
            {
                _nextProgressId = _nextProgressIdValue
            }
            else
            {
                _nextProgressId = 1
            }

            let _insertProgressSQL =
                """
                INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at)
                VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                """

            _ = try? _database.run(_insertProgressSQL, _nextProgressId, userId, flashcardId, 0, 0, 0)
            _progressId = _nextProgressId
            _totalAttempts = 0
            _correctAttempts = 0
            _streak = 0
        }

        // converts the answer quality into score increments
        var _correctIncrement: Int64 = 0
        if quality == 1
        {
            _correctIncrement = 1
        }

        let _newTotal = _totalAttempts + 1
        let _newCorrect = _correctAttempts + _correctIncrement
        let _newStreak: Int64
        if quality == 1
        {
            _newStreak = _streak + 1
        }
        else
        {
            _newStreak = 0
        }

        // stores the refreshed card level totals
        let _updateProgressSQL =
            """
            UPDATE flashcard_progress
            SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE id=?
            """

        _ = try? _database.run(_updateProgressSQL, _newTotal, _newCorrect, _newStreak, _progressId)

        // finds which set owns this flashcard
        let _getSetIdSQL =
            """
            SELECT set_id
            FROM flashcards
            WHERE id=?
            LIMIT 1
            """

        var _setId: Int64 = 0
        if let _statement = try? _database.prepare(_getSetIdSQL, flashcardId)
        {
            if let _row = _statement.makeIterator().next()
            {
                if let _setIdValue = _row[0] as? Int64
                {
                    _setId = _setIdValue
                }
            }
        }

        // loads all flashcard ids in that set
        let _getFlashcardIdsSQL =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=?
            """

        var _flashcardIds: [Int64] = []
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

        // aggregates attempts and difficulty across the full set
        var _totalSum: Int64 = 0
        var _correctSum: Int64 = 0
        var _difficultySum: Double = 0.0
        var _difficultyCount: Int64 = 0

        // reads each card progress row to build set level totals
        for _currentFlashcardId in _flashcardIds
        {
            let _getProgressSQL =
                """
                SELECT total_attempts, correct_attempts, avg_difficulty
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1
                """

            if let _statement = try? _database.prepare(_getProgressSQL, userId, _currentFlashcardId)
            {
                if let _row = _statement.makeIterator().next()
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
        }

        // converts aggregate sums into final set metrics
        let _setTotalAttempts = _totalSum
        let _setCorrectAttempts = _correctSum
        let _setAvgDifficulty: Double
        if _difficultyCount > 0
        {
            _setAvgDifficulty = _difficultySum / Double(_difficultyCount)
        }
        else
        {
            _setAvgDifficulty = 0.0
        }

        // counts cards due now using due timestamps
        var _dueToday: Int64 = 0
        for _currentFlashcardId in _flashcardIds
        {
            let _getDueSQL =
                """
                SELECT next_due_at
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1
                """

            if let _statement = try? _database.prepare(_getDueSQL, userId, _currentFlashcardId)
            {
                if let _row = _statement.makeIterator().next()
                {
                    let _dueAtText = _row[0] as? String
                    if _dueAtText == nil
                    {
                        _dueToday += 1
                    }
                    else
                    {
                        let _dueAt = _dueAtText!
                        let _nowText = isoNow()
                        if _dueAt <= _nowText
                        {
                            _dueToday += 1
                        }
                    }
                }
                else
                {
                    _dueToday += 1
                }
            }
            else
            {
                _dueToday += 1
            }
        }

        // checks if a set progress row already exists
        let _checkExistsQuery =
            """
            SELECT id
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1
            """

        var _setProgressExists = false
        if let _statement = try? _database.prepare(_checkExistsQuery, userId, _setId)
        {
            _setProgressExists = (_statement.makeIterator().next() != nil)
        }

        // updates existing set metrics or inserts a new record
        let _nowText = isoNow()
        if _setProgressExists
        {
            let _updateQuery =
                """
                UPDATE set_progress
                SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                WHERE user_id=? AND set_id=?
                """

            _ = try? _database.run(_updateQuery, _nowText, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, _setId)
        }
        else
        {
            let _insertQuery =
                """
                INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                VALUES (?,?,?,?,?,?,?)
                """

            _ = try? _database.run(_insertQuery, userId, _setId, _nowText, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
        }
    }

    // gets the current iso timestamp
    private static func isoNow() -> String
    {
        let _formatter = ISO8601DateFormatter()
        _formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return _formatter.string(from: Date())
    }
}
