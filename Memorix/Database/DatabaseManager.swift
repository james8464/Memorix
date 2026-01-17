/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection` from SQLite.swift
 * - Replaced `sqlite3_open`/`sqlite3_close` with `Connection(path)` initialization
 * - Replaced `sqlite3_exec` with `db.run(sql)` for executing SQL statements
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare(sql)` and row iteration
 * - Replaced `sqlite3_column_*` with row index access (e.g., `row[0] as? Int`, `row[1] as? String`)
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.run("INSERT ... VALUES (?,?,?)", arg1, arg2, arg3)`
 * - Replaced `sqlite3_changes` with `db.changes` property
 * - All SQL execution now uses raw SQL strings via `db.run()` to keep code readable and "A-Level friendly"
 */

// humanised
import Foundation
import SQLite

public class DatabaseOperations
{
    
    // MARK: - Centralised Database Operations
    
    // create a new user account
    public static func createUser(username: String, passwordHash: String) -> (success: Bool, error: String?)
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return (success: false, error: "Database initialization failed")
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        do
        {
            let _db = try Connection(DatabaseManager.databaseURL.path)
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            try _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _query = """
                INSERT INTO users (username, password)
                VALUES (?, ?)
                """
            do
            {
                try _db.run(_query, username, passwordHash)
                return (success: true, error: nil)
            }
            catch let error as SQLite.Result
            {
                // SQLite.swift throws `SQLite.Result` for statement failures.
                // 19 is SQLITE_CONSTRAINT (e.g. UNIQUE constraint on username).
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
    
    // get user by username
    public static func getUserByUsername(_ username: String) -> (id: Int, passwordHash: String)?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return nil
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        do
        {
            let _db = try Connection(DatabaseManager.databaseURL.path)
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            try _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            let _query = """
                SELECT id, password
                FROM users
                WHERE username = ?
                """
            let _stmt = try _db.prepare(_query, username)
            if let _row = _stmt.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int/sqlite3_column_text)
                if let _id = _row[0] as? Int64,
                   let _passwordHash = _row[1] as? String
                {
                    return (id: Int(_id), passwordHash: _passwordHash)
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
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return (success: false, error: "Database initialization failed")
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        do
        {
            let _db = try Connection(DatabaseManager.databaseURL.path)
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            try _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _query = """
                UPDATE users
                SET password = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now')
                WHERE username = ?
                """
            try _db.run(_query, newPasswordHash, username)
            
            // SQLite.swift: Use db.changes property (replaces sqlite3_changes)
            if _db.changes > 0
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
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return false
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        do
        {
            let _db = try Connection(DatabaseManager.databaseURL.path)
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            try _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _query = """
                DELETE FROM users
                WHERE id = ?
                """
            try _db.run(_query, userId)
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
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return false
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        do
        {
            let _db = try Connection(DatabaseManager.databaseURL.path)
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _query = """
                INSERT INTO flashcard_sets (name, user_id, file_path)
                VALUES (?, ?, ?)
                """
            try _db.run(_query, name, userId, filePath)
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
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return []
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        do
        {
            let _db = try Connection(DatabaseManager.databaseURL.path)
            
            // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
            let _query = """
                SELECT id, name, file_path
                FROM flashcard_sets
                WHERE user_id = ?
                """
            var _sets: [(id: Int, name: String, filePath: String)] = []
            
            for _row in try _db.prepare(_query, userId)
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int/sqlite3_column_text)
                if let _id = _row[0] as? Int64,
                   let _name = _row[1] as? String,
                   let _filePath = _row[2] as? String
                {
                    _sets.append((id: Int(_id), name: _name, filePath: _filePath))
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
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return false
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        do
        {
            let _db = try Connection(DatabaseManager.databaseURL.path)
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _query = """
                DELETE FROM flashcard_sets
                WHERE id = ?
                """
            try _db.run(_query, setId)
            return true
        }
        catch
        {
            return false
        }
    }
    
    // MARK: - Centralized Progress Update
    
    // updates both flashcard_progress and set_progress tables
    // this ensures consistency between individual card progress and set-level aggregated progress
    public static func updateFlashcardProgress(
        userId: Int64,
        flashcardId: Int64,
        quality: Int, // 1 for correct, 0 for incorrect
        useSM2Scheduler: Bool = false
    )
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        var _progressId: Int64 = 0
        var _totalAttempts: Int64 = 0
        var _correctAttempts: Int64 = 0
        var _streak: Int64 = 0
        
        let _findProgressSQL = """
            SELECT id, total_attempts, correct_attempts, streak
            FROM flashcard_progress
            WHERE user_id=? AND flashcard_id=?
            LIMIT 1
            """
        let _findProgressStmt = try? _db.prepare(_findProgressSQL, userId, flashcardId)
        if let _row = _findProgressStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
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
            let _nextProgressId = DatabaseManager.nextAvailableId(db: _db, table: "flashcard_progress") ?? 1
            let _insertProgressSQL = """
                INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at)
                VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                """
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            _ = try? _db.run(_insertProgressSQL, _nextProgressId, userId, flashcardId, 0, 0, 0)
            
            // re-fetch the progress record
            let _refetchStmt = try? _db.prepare(_findProgressSQL, userId, flashcardId)
            if let _row = _refetchStmt?.makeIterator().next()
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
        
        guard _progressId != 0 else
        {
            return
        }
        
        // update flashcard progress
        let _newTotal = _totalAttempts + 1
        let _newCorrect = _correctAttempts + (quality == 1 ? 1 : 0)
        let _newStreak = (quality == 1) ? (_streak + 1) : 0
        
        let _updateProgressSQL = """
            UPDATE flashcard_progress
            SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE id=?
            """
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        _ = try? _db.run(_updateProgressSQL, _newTotal, _newCorrect, _newStreak, _progressId)
        
        // update set progress - get set_id for this flashcard
        var _setId: Int64 = 0
        let _getSetIdSQL = """
            SELECT set_id
            FROM flashcards
            WHERE id=?
            LIMIT 1
            """
        let _getSetIdStmt = try? _db.prepare(_getSetIdSQL, flashcardId)
        if let _row = _getSetIdStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _setIdVal = _row[0] as? Int64
            {
                _setId = _setIdVal
            }
        }
        
        guard _setId != 0 else
        {
            return
        }
        
        // calculate aggregated set statistics
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        
        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL = """
            SELECT id
            FROM flashcards
            WHERE set_id=?
            """
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, _setId)
        {
            for _row in _stmt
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
            let _getProgressSQL = """
                SELECT total_attempts, correct_attempts, avg_difficulty
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1
                """
            let _progressStmt = try? _db.prepare(_getProgressSQL, userId, _flashcardId)
            if let _row = _progressStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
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
            let _getDueSQL = """
                SELECT next_due_at
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1
                """
            let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
            if let _row = _dueStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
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
        var _setProgressExists = false
        let _checkExistsSQL = """
            SELECT id
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1
            """
        let _existsStmt = try? _db.prepare(_checkExistsSQL, userId, _setId)
        if let _row = _existsStmt?.makeIterator().next()
        {
            _setProgressExists = true
        }
        
        if _setProgressExists
        {
            // update existing record
            let _updateSQL = """
                UPDATE set_progress
                SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                WHERE user_id=? AND set_id=?
                """
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            try? _db.run(_updateSQL, isoNow(), _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, _setId)
        }
        else
        {
            // insert new record
            let _insertSQL = """
                INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                VALUES (?,?,?,?,?,?,?)
                """
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            _ = try? _db.run(_insertSQL, userId, _setId, isoNow(), _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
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
