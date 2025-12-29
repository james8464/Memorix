// humanised
import Foundation
import SQLite3

// provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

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
        
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return (success: false, error: "Could not connect to database")
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _query = "INSERT INTO users (username, password) VALUES (?, ?)"
        var _stmt: OpaquePointer?
        
        if sqlite3_prepare_v2(_db, _query, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, username, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 2, passwordHash, -1, SQLITE_TRANSIENT)
            
            let _result = sqlite3_step(_stmt)
            if _result == SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                return (success: true, error: nil)
            }
            else if _result == SQLITE_CONSTRAINT
            {
                sqlite3_finalize(_stmt)
                return (success: false, error: "Username already exists")
            }
            else
            {
                sqlite3_finalize(_stmt)
                return (success: false, error: "Failed to create user account")
            }
        }
        
        sqlite3_finalize(_stmt)
        return (success: false, error: "Database query preparation failed")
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
        
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return nil
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _query = "SELECT id, password FROM users WHERE username = ?"
        var _stmt: OpaquePointer?
        
        if sqlite3_prepare_v2(_db, _query, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, username, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _id = Int(sqlite3_column_int(_stmt, 0))
                let _passwordHash = String(cString: sqlite3_column_text(_stmt, 1))
                sqlite3_finalize(_stmt)
                return (id: _id, passwordHash: _passwordHash)
            }
        }
        
        sqlite3_finalize(_stmt)
        return nil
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
        
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return (success: false, error: "Could not connect to database")
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _query = "UPDATE users SET password = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE username = ?"
        var _stmt: OpaquePointer?
        
        if sqlite3_prepare_v2(_db, _query, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, newPasswordHash, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 2, username, -1, SQLITE_TRANSIENT)
            
            let _result = sqlite3_step(_stmt)
            if _result == SQLITE_DONE
            {
                let _rowsChanged = sqlite3_changes(_db)
                sqlite3_finalize(_stmt)
                if _rowsChanged > 0
                {
                    return (success: true, error: nil)
                }
                else
                {
                    return (success: false, error: "Username not found")
                }
            }
            else
            {
                sqlite3_finalize(_stmt)
                return (success: false, error: "Failed to update password")
            }
        }
        
        sqlite3_finalize(_stmt)
        return (success: false, error: "Database query preparation failed")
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
        
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return false
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _query = "DELETE FROM users WHERE id = ?"
        var _stmt: OpaquePointer?
        
        if sqlite3_prepare_v2(_db, _query, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int(_stmt, 1, Int32(userId))
            
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                return true
            }
        }
        
        sqlite3_finalize(_stmt)
        return false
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
        
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return false
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        
        let _query = "INSERT INTO flashcard_sets (name, user_id, file_path) VALUES (?, ?, ?)"
        var _stmt: OpaquePointer?
        
        if sqlite3_prepare_v2(_db, _query, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, name, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(_stmt, 2, Int32(userId))
            sqlite3_bind_text(_stmt, 3, filePath, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                return true
            }
        }
        
        sqlite3_finalize(_stmt)
        return false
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
        
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return []
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        
        let _query = "SELECT id, name, file_path FROM flashcard_sets WHERE user_id = ?"
        var _stmt: OpaquePointer?
        var _sets: [(id: Int, name: String, filePath: String)] = []
        
        if sqlite3_prepare_v2(_db, _query, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int(_stmt, 1, Int32(userId))
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _id = Int(sqlite3_column_int(_stmt, 0))
                let _name = String(cString: sqlite3_column_text(_stmt, 1))
                let _filePath = String(cString: sqlite3_column_text(_stmt, 2))
                _sets.append((id: _id, name: _name, filePath: _filePath))
            }
        }
        
        sqlite3_finalize(_stmt)
        return _sets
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
        
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return false
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        
        let _query = "DELETE FROM flashcard_sets WHERE id = ?"
        var _stmt: OpaquePointer?
        
        if sqlite3_prepare_v2(_db, _query, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int(_stmt, 1, Int32(setId))
            
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                return true
            }
        }
        
        sqlite3_finalize(_stmt)
        return false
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
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var _stmt: OpaquePointer?
        
        // get current progress or create new record
        var _progressId: Int64 = 0
        var _totalAttempts: Int64 = 0
        var _correctAttempts: Int64 = 0
        var _streak: Int64 = 0
        
        let _findProgressSQL = "SELECT id, total_attempts, correct_attempts, streak FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, _findProgressSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, userId)
            sqlite3_bind_int64(_stmt, 2, flashcardId)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _progressId = sqlite3_column_int64(_stmt, 0)
                _totalAttempts = sqlite3_column_int64(_stmt, 1)
                _correctAttempts = sqlite3_column_int64(_stmt, 2)
                _streak = sqlite3_column_int64(_stmt, 3)
            }
            sqlite3_finalize(_stmt)
        }
        
        // create new progress record if it doesn't exist
        if _progressId == 0
        {
            let _nextProgressId = DatabaseManager.nextAvailableId(db: _db, table: "flashcard_progress") ?? 1
            let _insertProgressSQL = "INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
            if sqlite3_prepare_v2(_db, _insertProgressSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _nextProgressId)
                sqlite3_bind_int64(_stmt, 2, userId)
                sqlite3_bind_int64(_stmt, 3, flashcardId)
                sqlite3_bind_int64(_stmt, 4, 0)
                sqlite3_bind_int64(_stmt, 5, 0)
                sqlite3_bind_int64(_stmt, 6, 0)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
                
                // re-fetch the progress record
                if sqlite3_prepare_v2(_db, _findProgressSQL, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_stmt, 1, userId)
                    sqlite3_bind_int64(_stmt, 2, flashcardId)
                    if sqlite3_step(_stmt) == SQLITE_ROW
                    {
                        _progressId = sqlite3_column_int64(_stmt, 0)
                        _totalAttempts = sqlite3_column_int64(_stmt, 1)
                        _correctAttempts = sqlite3_column_int64(_stmt, 2)
                        _streak = sqlite3_column_int64(_stmt, 3)
                    }
                    sqlite3_finalize(_stmt)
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
        
        let _updateProgressSQL = "UPDATE flashcard_progress SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
        if sqlite3_prepare_v2(_db, _updateProgressSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, _newTotal)
            sqlite3_bind_int64(_stmt, 2, _newCorrect)
            sqlite3_bind_int64(_stmt, 3, _newStreak)
            sqlite3_bind_int64(_stmt, 4, _progressId)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
        
        // update set progress - get set_id for this flashcard
        var _setId: Int64 = 0
        let _getSetIdSQL = "SELECT set_id FROM flashcards WHERE id=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, _getSetIdSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, flashcardId)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        
        guard _setId != 0 else
        {
            return
        }
        
        // calculate aggregated set statistics
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        
        let _setStatsSQL = """
            SELECT 
                COALESCE(SUM(total_attempts), 0) as total_attempts,
                COALESCE(SUM(correct_attempts), 0) as correct_attempts,
                COALESCE(AVG(avg_difficulty), 0.0) as avg_difficulty
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id = ? AND f.set_id = ?;
        """
        if sqlite3_prepare_v2(_db, _setStatsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, userId)
            sqlite3_bind_int64(_stmt, 2, _setId)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setTotalAttempts = sqlite3_column_int64(_stmt, 0)
                _setCorrectAttempts = sqlite3_column_int64(_stmt, 1)
                _setAvgDifficulty = sqlite3_column_double(_stmt, 2)
            }
            sqlite3_finalize(_stmt)
        }
        
        // calculate due cards for this set
        var _dueToday: Int64 = 0
        
        let _dueCardsSQL = """
            SELECT 
                SUM(CASE 
                    WHEN next_due_at IS NULL OR next_due_at <= strftime('%Y-%m-%dT%H:%M:%fZ','now') 
                    THEN 1 ELSE 0 
                END) as due_today
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id = ? AND f.set_id = ?;
        """
        if sqlite3_prepare_v2(_db, _dueCardsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, userId)
            sqlite3_bind_int64(_stmt, 2, _setId)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _dueToday = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        
        // simple upsert for set_progress - only update SM2Scheduler columns
        let _upsertSetProgressSQL = """
            INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
            VALUES (?,?,?,?,?,?,?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                last_reviewed_at=excluded.last_reviewed_at,
                total_attempts=excluded.total_attempts,
                correct_attempts=excluded.correct_attempts,
                avg_difficulty=excluded.avg_difficulty,
                cards_due_today=excluded.cards_due_today;
        """
        if sqlite3_prepare_v2(_db, _upsertSetProgressSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, userId)
            sqlite3_bind_int64(_stmt, 2, _setId)
            sqlite3_bind_text(_stmt, 3, (isoNow() as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 4, _setTotalAttempts)
            sqlite3_bind_int64(_stmt, 5, _setCorrectAttempts)
            sqlite3_bind_double(_stmt, 6, _setAvgDifficulty)
            sqlite3_bind_int64(_stmt, 7, _dueToday)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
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
