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
    
    /// Complete a session using an existing database connection (for use with GameSessionTracker)
    func completeSessionWithConnection(
        db: OpaquePointer?,
        userId: Int,
        setId: Int,
        finalScore: Int,
        blocksPlaced: Int,
        linesCleared: Int,
        hintsUsed: Int,
        questionsCorrect: Int,
        questionsTotal: Int,
        placementData: String
    ) -> Result<Int64, BlocksPersistenceError> {
        guard let db = db else {
            return .failure(.databaseError("Database connection is nil"))
        }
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
            let insertSessionSQL = "INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, placement_data) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);"
            
            if sqlite3_prepare_v2(db, insertSessionSQL, -1, &stmt, nil) == SQLITE_OK {
                let now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_int64(stmt, 1, nextId)
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 3, sqlite3_int64(setId))
                sqlite3_bind_text(stmt, 4, (now as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(stmt, 5, sqlite3_int64(finalScore))
                sqlite3_bind_int64(stmt, 6, sqlite3_int64(blocksPlaced))
                sqlite3_bind_int64(stmt, 7, sqlite3_int64(linesCleared))
                sqlite3_bind_int64(stmt, 8, sqlite3_int64(hintsUsed))
                sqlite3_bind_int64(stmt, 9, sqlite3_int64(questionsCorrect))
                sqlite3_bind_int64(stmt, 10, sqlite3_int64(questionsTotal))
                sqlite3_bind_text(stmt, 11, (placementData as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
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
            SET score=?, blocks_placed=?, lines_cleared=?, 
                hints_used=?, questions_correct=?, questions_total=?,
                placement_data=?, ended_at=? 
            WHERE id=?;
        """
        
        if sqlite3_prepare_v2(db, updateSessionSQL, -1, &stmt, nil) == SQLITE_OK {
            let now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(finalScore))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(blocksPlaced))
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(linesCleared))
            sqlite3_bind_int64(stmt, 4, sqlite3_int64(hintsUsed))
            sqlite3_bind_int64(stmt, 5, sqlite3_int64(questionsCorrect))
            sqlite3_bind_int64(stmt, 6, sqlite3_int64(questionsTotal))
            sqlite3_bind_text(stmt, 7, (placementData as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 8, (now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 9, sessionId)
            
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
    
    /// Complete a session with final stats in a single transaction (opens its own DB connection)
    func completeSession(
        userId: Int,
        setId: Int,
        finalScore: Int,
        blocksPlaced: Int,
        linesCleared: Int,
        hintsUsed: Int,
        questionsCorrect: Int,
        questionsTotal: Int,
        placementData: String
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
        
        return completeSessionWithConnection(
            db: db,
            userId: userId,
            setId: setId,
            finalScore: finalScore,
            blocksPlaced: blocksPlaced,
            linesCleared: linesCleared,
            hintsUsed: hintsUsed,
            questionsCorrect: questionsCorrect,
            questionsTotal: questionsTotal,
            placementData: placementData
        )
    }
    
    // MARK: - Analytics Queries
    
    /// Get aggregated placement heat map data for a user and set
    func getPlacementHeatMapData(userId: Int, setId: Int) -> [[Int]] {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return Array(repeating: Array(repeating: 0, count: 10), count: 10)
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[Blocks][DAO ERROR] Failed to open database")
            return Array(repeating: Array(repeating: 0, count: 10), count: 10)
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        var heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)
        
        let selectSQL = setId == 0
            ? "SELECT placement_data FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL;"
            : "SELECT placement_data FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL;"
        
        if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let jsonData = sqlite3_column_text(stmt, 0) {
                    let jsonString = String(cString: jsonData)
                    if let tracker = PlacementTracker.fromJSON(jsonString) {
                        let sessionHeatMap = tracker.getHeatMapData()
                        for row in 0..<10 {
                            for col in 0..<10 {
                                heatMap[row][col] += sessionHeatMap[row][col]
                            }
                        }
                    }
                }
            }
            sqlite3_finalize(stmt)
        }
        
        return heatMap
    }
    
    /// Get comprehensive analytics data for a user and set
    func getAnalyticsData(userId: Int, setId: Int) -> BlocksAnalyticsData? {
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
        
        // Get aggregated stats
        let statsSQL = setId == 0 ? """
            SELECT 
                COUNT(*) as total_sessions,
                AVG(score) as avg_score,
                MAX(score) as best_score,
                SUM(blocks_placed) as total_blocks,
                SUM(lines_cleared) as total_lines,
                SUM(hints_used) as total_hints,
                SUM(questions_correct) as total_correct,
                SUM(questions_total) as total_questions
            FROM blocks_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT 
                COUNT(*) as total_sessions,
                AVG(score) as avg_score,
                MAX(score) as best_score,
                SUM(blocks_placed) as total_blocks,
                SUM(lines_cleared) as total_lines,
                SUM(hints_used) as total_hints,
                SUM(questions_correct) as total_correct,
                SUM(questions_total) as total_questions
            FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        
        var totalSessions = 0
        var averageScore = 0.0
        var bestScore = 0
        var totalBlocksPlaced = 0
        var totalLinesCleared = 0
        var totalHintsUsed = 0
        var totalQuestionsCorrect = 0
        var totalQuestionsAsked = 0
        
        if sqlite3_prepare_v2(db, statsSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            
            if sqlite3_step(stmt) == SQLITE_ROW {
                totalSessions = Int(sqlite3_column_int64(stmt, 0))
                averageScore = sqlite3_column_double(stmt, 1)
                bestScore = Int(sqlite3_column_int64(stmt, 2))
                totalBlocksPlaced = Int(sqlite3_column_int64(stmt, 3))
                totalLinesCleared = Int(sqlite3_column_int64(stmt, 4))
                totalHintsUsed = Int(sqlite3_column_int64(stmt, 5))
                totalQuestionsCorrect = Int(sqlite3_column_int64(stmt, 6))
                totalQuestionsAsked = Int(sqlite3_column_int64(stmt, 7))
            }
            sqlite3_finalize(stmt)
        }
        
        // Get heat map data
        let heatMapData = getPlacementHeatMapData(userId: userId, setId: setId)
        
        // Get score progression (last 20 sessions)
        let progressionSQL = setId == 0 ? """
            SELECT score FROM blocks_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL 
            ORDER BY ended_at DESC 
            LIMIT 20;
        """ : """
            SELECT score FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL 
            ORDER BY ended_at DESC 
            LIMIT 20;
        """
        
        var scoreProgression: [Int] = []
        if sqlite3_prepare_v2(db, progressionSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            
            while sqlite3_step(stmt) == SQLITE_ROW {
                scoreProgression.append(Int(sqlite3_column_int64(stmt, 0)))
            }
            sqlite3_finalize(stmt)
        }
        
        // Get recent sessions
        let recentSQL = setId == 0 ? """
            SELECT id, score, blocks_placed, lines_cleared, hints_used, 
                   questions_correct, questions_total, started_at, ended_at
            FROM blocks_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL 
            ORDER BY ended_at DESC 
            LIMIT 10;
        """ : """
            SELECT id, score, blocks_placed, lines_cleared, hints_used, 
                   questions_correct, questions_total, started_at, ended_at
            FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL 
            ORDER BY ended_at DESC 
            LIMIT 10;
        """
        
        var recentSessions: [BlocksSessionSummary] = []
        if sqlite3_prepare_v2(db, recentSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            
            while sqlite3_step(stmt) == SQLITE_ROW {
                let sessionId = sqlite3_column_int64(stmt, 0)
                let score = Int(sqlite3_column_int64(stmt, 1))
                let blocksPlaced = Int(sqlite3_column_int64(stmt, 2))
                let linesCleared = Int(sqlite3_column_int64(stmt, 3))
                let hintsUsed = Int(sqlite3_column_int64(stmt, 4))
                let questionsCorrect = Int(sqlite3_column_int64(stmt, 5))
                let questionsTotal = Int(sqlite3_column_int64(stmt, 6))
                
                let startedAtString = String(cString: sqlite3_column_text(stmt, 7))
                let endedAtString = String(cString: sqlite3_column_text(stmt, 8))
                
                let formatter = ISO8601DateFormatter()
                let startedAt = formatter.date(from: startedAtString) ?? Date()
                let endedAt = formatter.date(from: endedAtString) ?? Date()
                let duration = endedAt.timeIntervalSince(startedAt)
                
                let session = BlocksSessionSummary(
                    sessionId: sessionId,
                    score: score,
                    blocksPlaced: blocksPlaced,
                    linesCleared: linesCleared,
                    hintsUsed: hintsUsed,
                    questionsCorrect: questionsCorrect,
                    questionsTotal: questionsTotal,
                    sessionDate: endedAt,
                    duration: duration
                )
                recentSessions.append(session)
            }
            sqlite3_finalize(stmt)
        }
        
        return BlocksAnalyticsData(
            totalSessions: totalSessions,
            averageScore: averageScore,
            bestScore: bestScore,
            totalBlocksPlaced: totalBlocksPlaced,
            totalLinesCleared: totalLinesCleared,
            totalHintsUsed: totalHintsUsed,
            totalQuestionsCorrect: totalQuestionsCorrect,
            totalQuestionsAsked: totalQuestionsAsked,
            heatMapData: heatMapData,
            scoreProgression: scoreProgression.reversed(), // Show oldest to newest
            recentSessions: recentSessions
        )
    }
    
    /// Get all sessions for a user and set
    func getAllSessions(userId: Int, setId: Int) -> [BlocksSessionSummary] {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return []
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[Blocks][DAO ERROR] Failed to open database")
            return []
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        var sessions: [BlocksSessionSummary] = []
        
        let sessionsSQL = setId == 0 ? """
            SELECT 
                id,
                score,
                blocks_placed,
                lines_cleared,
                hints_used,
                questions_correct,
                questions_total,
                started_at,
                ended_at
            FROM blocks_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """ : """
            SELECT 
                id,
                score,
                blocks_placed,
                lines_cleared,
                hints_used,
                questions_correct,
                questions_total,
                started_at,
                ended_at
            FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """
        
        if sqlite3_prepare_v2(db, sessionsSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            
            while sqlite3_step(stmt) == SQLITE_ROW {
                let sessionId = sqlite3_column_int64(stmt, 0)
                let score = Int(sqlite3_column_int64(stmt, 1))
                let blocksPlaced = Int(sqlite3_column_int64(stmt, 2))
                let linesCleared = Int(sqlite3_column_int64(stmt, 3))
                let hintsUsed = Int(sqlite3_column_int64(stmt, 4))
                let questionsCorrect = Int(sqlite3_column_int64(stmt, 5))
                let questionsTotal = Int(sqlite3_column_int64(stmt, 6))
                
                var startDate = Date()
                if let startStr = sqlite3_column_text(stmt, 7) {
                    let startString = String(cString: startStr)
                    if let date = ISO8601DateFormatter().date(from: startString) {
                        startDate = date
                    }
                }
                
                var duration: TimeInterval?
                if let endStr = sqlite3_column_text(stmt, 8) {
                    let endString = String(cString: endStr)
                    if let date = ISO8601DateFormatter().date(from: endString) {
                        duration = date.timeIntervalSince(startDate)
                    }
                }
                
                sessions.append(BlocksSessionSummary(
                    sessionId: sessionId,
                    score: score,
                    blocksPlaced: blocksPlaced,
                    linesCleared: linesCleared,
                    hintsUsed: hintsUsed,
                    questionsCorrect: questionsCorrect,
                    questionsTotal: questionsTotal,
                    sessionDate: startDate,
                    duration: duration
                ))
            }
            sqlite3_finalize(stmt)
        }
        
        return sessions
    }
    
    /// Get detailed information for a specific session
    func getSessionDetail(sessionId: Int64) -> BlocksSessionDetail? {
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
        
        let detailSQL = """
            SELECT 
                score,
                blocks_placed,
                lines_cleared,
                hints_used,
                questions_correct,
                questions_total,
                started_at,
                ended_at,
                placement_data
            FROM blocks_sessions 
            WHERE id=?;
        """
        
        if sqlite3_prepare_v2(db, detailSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sessionId)
            
            if sqlite3_step(stmt) == SQLITE_ROW {
                let score = Int(sqlite3_column_int64(stmt, 0))
                let blocksPlaced = Int(sqlite3_column_int64(stmt, 1))
                let linesCleared = Int(sqlite3_column_int64(stmt, 2))
                let hintsUsed = Int(sqlite3_column_int64(stmt, 3))
                let questionsCorrect = Int(sqlite3_column_int64(stmt, 4))
                let questionsTotal = Int(sqlite3_column_int64(stmt, 5))
                
                var startDate = Date()
                if let startStr = sqlite3_column_text(stmt, 6) {
                    let startString = String(cString: startStr)
                    if let date = ISO8601DateFormatter().date(from: startString) {
                        startDate = date
                    }
                }
                
                var endDate: Date?
                var duration: TimeInterval?
                if let endStr = sqlite3_column_text(stmt, 7) {
                    let endString = String(cString: endStr)
                    if let date = ISO8601DateFormatter().date(from: endString) {
                        endDate = date
                        duration = date.timeIntervalSince(startDate)
                    }
                }
                
                var placementData: String?
                if let placementStr = sqlite3_column_text(stmt, 8) {
                    placementData = String(cString: placementStr)
                }
                
                let accuracy = questionsTotal > 0 ? Double(questionsCorrect) / Double(questionsTotal) : 0.0
                let hintsEfficiency = blocksPlaced > 0 ? Double(hintsUsed) / Double(blocksPlaced) : 0.0
                
                sqlite3_finalize(stmt)
                
                return BlocksSessionDetail(
                    sessionId: sessionId,
                    score: score,
                    blocksPlaced: blocksPlaced,
                    linesCleared: linesCleared,
                    hintsUsed: hintsUsed,
                    questionsCorrect: questionsCorrect,
                    questionsTotal: questionsTotal,
                    startDate: startDate,
                    endDate: endDate,
                    duration: duration,
                    placementData: placementData,
                    accuracy: accuracy,
                    hintsEfficiency: hintsEfficiency
                )
            }
            sqlite3_finalize(stmt)
        }
        
        return nil
    }
}
