import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Persistence error types for Blocks sessions
enum BlocksPersistenceError: Error {
    case databaseError(String)
    
    var message: String {
        switch self {
        case .databaseError(let msg): return msg
        }
    }
}

/// Data Access Object for Blocks sessions and high score tracking
final class BlocksSessionDAO {
    
    static let shared = BlocksSessionDAO()
    
    private init() {}
    
    // MARK: - Session Management
    
    /// Start or get existing open session for user and set
    func startSession(userId: Int, setId: Int) -> Int64? {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        
        // Check for existing open session
        let selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var existingId: Int64 = 0
        
        if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(stmt) == SQLITE_ROW {
                existingId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        
        if existingId != 0 {
            #if DEBUG
            print("[Blocks][DAO] Found existing open session: \(existingId)")
            #endif
            return existingId
        }
        
        // Create new session
        let nextId = DatabaseManager.nextAvailableId(db: db, table: "blocks_sessions") ?? 1
        let insertSQL = "INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared) VALUES (?, ?, ?, ?, 0, 0, 0);"
        
        if sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK {
            let now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(stmt, 1, nextId)
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(setId))
            sqlite3_bind_text(stmt, 4, (now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(stmt) == SQLITE_DONE {
                sqlite3_finalize(stmt)
                #if DEBUG
                print("[Blocks][DAO] Created new session: \(nextId)")
                #endif
                return nextId
            }
            sqlite3_finalize(stmt)
        }
        
        print("[Blocks][DAO ERROR] Failed to create session")
        return nil
    }
    
    /// End the active session for user and set
    func endSession(userId: Int, setId: Int) {
        DatabaseManager.databaseQueue.async {
            do {
                _ = try DatabaseManager.ensureDatabaseExists()
            } catch {
                print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
                return
            }
            
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
                print("[Blocks][DAO ERROR] Failed to open database")
                return
            }
            defer { if let db { sqlite3_close(db) } }
            
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var stmt: OpaquePointer?
            
            // Find open session
            let selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var sessionId: Int64 = 0
            
            if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(stmt) == SQLITE_ROW {
                    sessionId = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
            }
            
            guard sessionId != 0 else {
                #if DEBUG
                print("[Blocks][DAO] No open session to end")
                #endif
                return
            }
            
            // Update session end time
            let updateSQL = "UPDATE blocks_sessions SET ended_at=? WHERE id=?;"
            if sqlite3_prepare_v2(db, updateSQL, -1, &stmt, nil) == SQLITE_OK {
                let now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_text(stmt, 1, (now as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(stmt, 2, sessionId)
                
                if sqlite3_step(stmt) == SQLITE_DONE {
                    #if DEBUG
                    print("[Blocks][DAO] Ended session: \(sessionId)")
                    #endif
                }
                sqlite3_finalize(stmt)
            }
        }
    }
    
    // MARK: - Session Updates
    
    /// Update session stats during gameplay
    func updateSessionStats(userId: Int, setId: Int, score: Int, blocksPlaced: Int, linesCleared: Int) {
        DatabaseManager.databaseQueue.async {
            do {
                _ = try DatabaseManager.ensureDatabaseExists()
            } catch {
                print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
                return
            }
            
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
                print("[Blocks][DAO ERROR] Failed to open database")
                return
            }
            defer { if let db { sqlite3_close(db) } }
            
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var stmt: OpaquePointer?
            
            // Find open session
            let selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var sessionId: Int64 = 0
            
            if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(stmt) == SQLITE_ROW {
                    sessionId = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
            }
            
            guard sessionId != 0 else {
                #if DEBUG
                print("[Blocks][DAO] No open session to update")
                #endif
                return
            }
            
            // Update session stats
            let updateSQL = "UPDATE blocks_sessions SET score=?, blocks_placed=?, lines_cleared=? WHERE id=?;"
            if sqlite3_prepare_v2(db, updateSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(score))
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(blocksPlaced))
                sqlite3_bind_int64(stmt, 3, sqlite3_int64(linesCleared))
                sqlite3_bind_int64(stmt, 4, sessionId)
                
                if sqlite3_step(stmt) == SQLITE_DONE {
                    #if DEBUG
                    print("[Blocks][DAO] Updated session stats: score=\(score), blocks=\(blocksPlaced), lines=\(linesCleared)")
                    #endif
                }
                sqlite3_finalize(stmt)
            }
        }
    }
    
    // MARK: - High Score Queries
    
    /// Get the high score for a user and set
    func getHighScore(userId: Int, setId: Int) -> Int {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return 0
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[Blocks][DAO ERROR] Failed to open database")
            return 0
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        var highScore: Int = 0
        
        let selectSQL = "SELECT MAX(score) FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;"
        
        if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(stmt) == SQLITE_ROW {
                highScore = Int(sqlite3_column_int64(stmt, 0))
            }
            sqlite3_finalize(stmt)
        }
        
        return highScore
    }
    
    /// Get session statistics for a user and set
    func getSessionStats(userId: Int, setId: Int) -> (totalSessions: Int, avgScore: Double, bestScore: Int) {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return (0, 0.0, 0)
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[Blocks][DAO ERROR] Failed to open database")
            return (0, 0.0, 0)
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        var totalSessions: Int = 0
        var avgScore: Double = 0.0
        var bestScore: Int = 0
        
        let selectSQL = """
            SELECT 
                COUNT(*) as total_sessions,
                AVG(score) as avg_score,
                MAX(score) as best_score
            FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        
        if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(stmt) == SQLITE_ROW {
                totalSessions = Int(sqlite3_column_int64(stmt, 0))
                avgScore = sqlite3_column_double(stmt, 1)
                bestScore = Int(sqlite3_column_int64(stmt, 2))
            }
            sqlite3_finalize(stmt)
        }
        
        return (totalSessions, avgScore, bestScore)
    }
    
    // MARK: - Transactional Session Completion
    
    /// Complete a session with final stats in a single transaction
    func completeSession(
        userId: Int,
        setId: Int,
        finalScore: Int,
        blocksPlaced: Int,
        linesCleared: Int
    ) -> Result<Int64, BlocksPersistenceError> {
        
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return .failure(.databaseError("Database initialization failed: \(error.localizedDescription)"))
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            return .failure(.databaseError("Failed to open database"))
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // BEGIN TRANSACTION
        if sqlite3_exec(db, "BEGIN TRANSACTION;", nil, nil, nil) != SQLITE_OK {
            let msg = String(cString: sqlite3_errmsg(db))
            return .failure(.databaseError("Failed to begin transaction: \(msg)"))
        }
        
        func rollback(_ msg: String) -> Result<Int64, BlocksPersistenceError> {
            _ = sqlite3_exec(db, "ROLLBACK;", nil, nil, nil)
            print("[Blocks][DAO ERROR] \(msg)")
            return .failure(.databaseError(msg))
        }
        
        var stmt: OpaquePointer?
        
        // 1. Find and update the session
        var sessionId: Int64 = 0
        let selectSessionSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        
        if sqlite3_prepare_v2(db, selectSessionSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(stmt) == SQLITE_ROW {
                sessionId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        } else {
            return rollback("Failed to query session")
        }
        
        // Create session if not found (shouldn't happen in normal flow)
        if sessionId == 0 {
            let nextId = DatabaseManager.nextAvailableId(db: db, table: "blocks_sessions") ?? 1
            let insertSessionSQL = "INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared) VALUES (?, ?, ?, ?, ?, ?, ?);"
            
            if sqlite3_prepare_v2(db, insertSessionSQL, -1, &stmt, nil) == SQLITE_OK {
                let now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_int64(stmt, 1, nextId)
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 3, sqlite3_int64(setId))
                sqlite3_bind_text(stmt, 4, (now as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(stmt, 5, sqlite3_int64(finalScore))
                sqlite3_bind_int64(stmt, 6, sqlite3_int64(blocksPlaced))
                sqlite3_bind_int64(stmt, 7, sqlite3_int64(linesCleared))
                
                if sqlite3_step(stmt) == SQLITE_DONE {
                    sessionId = nextId
                } else {
                    sqlite3_finalize(stmt)
                    return rollback("Failed to create session")
                }
                sqlite3_finalize(stmt)
            } else {
                return rollback("Failed to prepare session insert")
            }
        }
        
        // 2. Update session with final stats and end time
        let updateSessionSQL = """
            UPDATE blocks_sessions 
            SET score=?, blocks_placed=?, lines_cleared=?, ended_at=? 
            WHERE id=?;
        """
        
        if sqlite3_prepare_v2(db, updateSessionSQL, -1, &stmt, nil) == SQLITE_OK {
            let now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(finalScore))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(blocksPlaced))
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(linesCleared))
            sqlite3_bind_text(stmt, 4, (now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 5, sessionId)
            
            if sqlite3_step(stmt) != SQLITE_DONE {
                sqlite3_finalize(stmt)
                return rollback("Failed to update session")
            }
            sqlite3_finalize(stmt)
        } else {
            return rollback("Failed to prepare session update")
        }
        
        // 3. Update set_progress session count
        let upsertSQL = """
            INSERT INTO set_progress (user_id, set_id, last_reviewed_at, sessions_count_blocks)
            VALUES (?,?,strftime('%Y-%m-%dT%H:%M:%fZ','now'),1)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                sessions_count_blocks = sessions_count_blocks + 1,
                last_reviewed_at = excluded.last_reviewed_at;
        """
        
        if sqlite3_prepare_v2(db, upsertSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(stmt) != SQLITE_DONE {
                sqlite3_finalize(stmt)
                return rollback("Failed to update set_progress")
            }
            sqlite3_finalize(stmt)
        } else {
            return rollback("Failed to prepare set_progress upsert")
        }
        
        // 4. COMMIT
        if sqlite3_exec(db, "COMMIT;", nil, nil, nil) != SQLITE_OK {
            let msg = String(cString: sqlite3_errmsg(db))
            return rollback("Failed to commit: \(msg)")
        }
        
        #if DEBUG
        print("[Blocks][COMMIT OK] session=\(sessionId) score=\(finalScore) blocks=\(blocksPlaced) lines=\(linesCleared)")
        #endif
        
        return .success(sessionId)
    }
}
