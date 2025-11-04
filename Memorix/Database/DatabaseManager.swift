import Foundation
import SQLite3

// provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public class DatabaseOperations {
    
    // MARK: - Centralised Database Operations
    
    // Create a new user account
    public static func createUser(username: String, passwordHash: String) -> (success: Bool, error: String?) {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return (success: false, error: "Database initialization failed")
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return (success: false, error: "Could not connect to database")
        }
        
        defer { sqlite3_close(db) }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let query = "INSERT INTO users (username, password) VALUES (?, ?)"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, username, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, passwordHash, -1, SQLITE_TRANSIENT)
            
            let result = sqlite3_step(statement)
            if result == SQLITE_DONE {
                sqlite3_finalize(statement)
                return (success: true, error: nil)
            } else if result == SQLITE_CONSTRAINT {
                sqlite3_finalize(statement)
                return (success: false, error: "Username already exists")
            } else {
                sqlite3_finalize(statement)
                return (success: false, error: "Failed to create user account")
            }
        }
        
        sqlite3_finalize(statement)
        return (success: false, error: "Database query preparation failed")
    }
    
    // Get user by username
    public static func getUserByUsername(_ username: String) -> (id: Int, passwordHash: String)? {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return nil
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return nil
        }
        
        defer { sqlite3_close(db) }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let query = "SELECT id, password FROM users WHERE username = ?"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, username, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(statement) == SQLITE_ROW {
                let id = Int(sqlite3_column_int(statement, 0))
                let passwordHash = String(cString: sqlite3_column_text(statement, 1))
                sqlite3_finalize(statement)
                return (id: id, passwordHash: passwordHash)
            }
        }
        
        sqlite3_finalize(statement)
        return nil
    }
    
    // Update user password
    public static func updateUserPassword(username: String, newPasswordHash: String) -> (success: Bool, error: String?) {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return (success: false, error: "Database initialization failed")
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return (success: false, error: "Could not connect to database")
        }
        
        defer { sqlite3_close(db) }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let query = "UPDATE users SET password = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE username = ?"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, newPasswordHash, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, username, -1, SQLITE_TRANSIENT)
            
            let result = sqlite3_step(statement)
            if result == SQLITE_DONE {
                let rowsChanged = sqlite3_changes(db)
                sqlite3_finalize(statement)
                if rowsChanged > 0 {
                    return (success: true, error: nil)
                } else {
                    return (success: false, error: "Username not found")
                }
            } else {
                sqlite3_finalize(statement)
                return (success: false, error: "Failed to update password")
            }
        }
        
        sqlite3_finalize(statement)
        return (success: false, error: "Database query preparation failed")
    }
    
    // Delete user
    public static func deleteUser(_ userId: Int) -> Bool {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return false
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return false
        }
        
        defer { sqlite3_close(db) }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let query = "DELETE FROM users WHERE id = ?"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(userId))
            
            if sqlite3_step(statement) == SQLITE_DONE {
                sqlite3_finalize(statement)
                return true
            }
        }
        
        sqlite3_finalize(statement)
        return false
    }
    
    // Create flashcard set
    public static func createFlashcardSet(name: String, userId: Int, filePath: String) -> Bool {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return false
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return false
        }
        
        defer { sqlite3_close(db) }
        
        let query = "INSERT INTO flashcard_sets (name, user_id, file_path) VALUES (?, ?, ?)"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, name, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(statement, 2, Int32(userId))
            sqlite3_bind_text(statement, 3, filePath, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(statement) == SQLITE_DONE {
                sqlite3_finalize(statement)
                return true
            }
        }
        
        sqlite3_finalize(statement)
        return false
    }
    
    // Get flashcard sets for user
    public static func getFlashcardSets(for userId: Int) -> [(id: Int, name: String, filePath: String)] {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return []
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return []
        }
        
        defer { sqlite3_close(db) }
        
        let query = "SELECT id, name, file_path FROM flashcard_sets WHERE user_id = ?"
        var statement: OpaquePointer?
        var sets: [(id: Int, name: String, filePath: String)] = []
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(userId))
            
            while sqlite3_step(statement) == SQLITE_ROW {
                let id = Int(sqlite3_column_int(statement, 0))
                let name = String(cString: sqlite3_column_text(statement, 1))
                let filePath = String(cString: sqlite3_column_text(statement, 2))
                sets.append((id: id, name: name, filePath: filePath))
            }
        }
        
        sqlite3_finalize(statement)
        return sets
    }
    
    // Delete flashcard set
    public static func deleteFlashcardSet(_ setId: Int) -> Bool {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return false
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return false
        }
        
        defer { sqlite3_close(db) }
        
        let query = "DELETE FROM flashcard_sets WHERE id = ?"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(setId))
            
            if sqlite3_step(statement) == SQLITE_DONE {
                sqlite3_finalize(statement)
                return true
            }
        }
        
        sqlite3_finalize(statement)
        return false
    }
    
    // MARK: - Centralized Progress Update
    
    /// Updates both flashcard_progress and set_progress tables
    /// This ensures consistency between individual card progress and set-level aggregated progress
    public static func updateFlashcardProgress(
        userId: Int64,
        flashcardId: Int64,
        quality: Int, // 1 for correct, 0 for incorrect
        useSM2Scheduler: Bool = false
    ) {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        
        // Get current progress or create new record
        var progressId: Int64 = 0
        var totalAttempts: Int64 = 0
        var correctAttempts: Int64 = 0
        var streak: Int64 = 0
        
        let findProgressSQL = "SELECT id, total_attempts, correct_attempts, streak FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
        if sqlite3_prepare_v2(db, findProgressSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, userId)
            sqlite3_bind_int64(stmt, 2, flashcardId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                progressId = sqlite3_column_int64(stmt, 0)
                totalAttempts = sqlite3_column_int64(stmt, 1)
                correctAttempts = sqlite3_column_int64(stmt, 2)
                streak = sqlite3_column_int64(stmt, 3)
            }
            sqlite3_finalize(stmt)
        }
        
        // Create new progress record if it doesn't exist
        if progressId == 0 {
            let nextProgressId = DatabaseManager.nextAvailableId(db: db, table: "flashcard_progress") ?? 1
            let insertProgressSQL = "INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
            if sqlite3_prepare_v2(db, insertProgressSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, nextProgressId)
                sqlite3_bind_int64(stmt, 2, userId)
                sqlite3_bind_int64(stmt, 3, flashcardId)
                sqlite3_bind_int64(stmt, 4, 0)
                sqlite3_bind_int64(stmt, 5, 0)
                sqlite3_bind_int64(stmt, 6, 0)
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
                
                // Re-fetch the progress record
                if sqlite3_prepare_v2(db, findProgressSQL, -1, &stmt, nil) == SQLITE_OK {
                    sqlite3_bind_int64(stmt, 1, userId)
                    sqlite3_bind_int64(stmt, 2, flashcardId)
                    if sqlite3_step(stmt) == SQLITE_ROW {
                        progressId = sqlite3_column_int64(stmt, 0)
                        totalAttempts = sqlite3_column_int64(stmt, 1)
                        correctAttempts = sqlite3_column_int64(stmt, 2)
                        streak = sqlite3_column_int64(stmt, 3)
                    }
                    sqlite3_finalize(stmt)
                }
            }
        }
        
        guard progressId != 0 else { return }
        
        // Update flashcard progress
        let newTotal = totalAttempts + 1
        let newCorrect = correctAttempts + (quality == 1 ? 1 : 0)
        let newStreak = (quality == 1) ? (streak + 1) : 0
        
        let updateProgressSQL = "UPDATE flashcard_progress SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
        if sqlite3_prepare_v2(db, updateProgressSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, newTotal)
            sqlite3_bind_int64(stmt, 2, newCorrect)
            sqlite3_bind_int64(stmt, 3, newStreak)
            sqlite3_bind_int64(stmt, 4, progressId)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
        
        // Update set progress - get set_id for this flashcard
        var setId: Int64 = 0
        let getSetIdSQL = "SELECT set_id FROM flashcards WHERE id=? LIMIT 1;"
        if sqlite3_prepare_v2(db, getSetIdSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, flashcardId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                setId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        
        guard setId != 0 else { return }
        
        // Calculate aggregated set statistics
        var setTotalAttempts: Int64 = 0
        var setCorrectAttempts: Int64 = 0
        var setAvgDifficulty: Double = 0.0
        
        let setStatsSQL = """
            SELECT 
                COALESCE(SUM(total_attempts), 0) as total_attempts,
                COALESCE(SUM(correct_attempts), 0) as correct_attempts,
                COALESCE(AVG(avg_difficulty), 0.0) as avg_difficulty
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id = ? AND f.set_id = ?;
        """
        if sqlite3_prepare_v2(db, setStatsSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, userId)
            sqlite3_bind_int64(stmt, 2, setId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                setTotalAttempts = sqlite3_column_int64(stmt, 0)
                setCorrectAttempts = sqlite3_column_int64(stmt, 1)
                setAvgDifficulty = sqlite3_column_double(stmt, 2)
            }
            sqlite3_finalize(stmt)
        }
        
        // Calculate due cards for this set
        var dueToday: Int64 = 0
        
        let dueCardsSQL = """
            SELECT 
                SUM(CASE 
                    WHEN next_due_at IS NULL OR next_due_at <= strftime('%Y-%m-%dT%H:%M:%fZ','now') 
                    THEN 1 ELSE 0 
                END) as due_today
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id = ? AND f.set_id = ?;
        """
        if sqlite3_prepare_v2(db, dueCardsSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, userId)
            sqlite3_bind_int64(stmt, 2, setId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                dueToday = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        
        // Simple upsert for set_progress - only update SM2Scheduler columns
        let upsertSetProgressSQL = """
            INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
            VALUES (?,?,?,?,?,?,?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                last_reviewed_at=excluded.last_reviewed_at,
                total_attempts=excluded.total_attempts,
                correct_attempts=excluded.correct_attempts,
                avg_difficulty=excluded.avg_difficulty,
                cards_due_today=excluded.cards_due_today;
        """
        if sqlite3_prepare_v2(db, upsertSetProgressSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, userId)
            sqlite3_bind_int64(stmt, 2, setId)
            sqlite3_bind_text(stmt, 3, (isoNow() as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 4, setTotalAttempts)
            sqlite3_bind_int64(stmt, 5, setCorrectAttempts)
            sqlite3_bind_double(stmt, 6, setAvgDifficulty)
            sqlite3_bind_int64(stmt, 7, dueToday)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
        
        #if DEBUG
        print("[DatabaseOperations] Updated flashcard and set progress — user_id=\(userId), flashcard_id=\(flashcardId), set_id=\(setId), quality=\(quality), cards_due_today=\(dueToday)")
        #endif
    }
    
    // Helper function to get current ISO timestamp
    private static func isoNow() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: Date())
    }
}
