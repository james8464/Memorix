// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

enum BlocksPersistenceError: Error
{
    case databaseError(String)
    
    var message: String
    {
        switch self
        {
        case .databaseError(let msg):
            return msg
        }
    }
}

final class BlocksSessionDAO
{
    static let shared = BlocksSessionDAO()
    
    private init() {}
    
    func startSession(userId: Int, setId: Int) -> Int64?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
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
        
        // check for existing open session first
        let _selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _existingId: Int64 = 0
        
        if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _existingId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        
        if _existingId != 0
        {
            #if DEBUG
            print("[Blocks][DAO] Found existing open session: \(_existingId)")
            #endif
            return _existingId
        }
        
        // create new session if none exists
        let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "blocks_sessions") ?? 1
        let _insertSQL = "INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared) VALUES (?, ?, ?, ?, 0, 0, 0);"
        
        if sqlite3_prepare_v2(_db, _insertSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(_stmt, 1, _nextId)
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
            sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                #if DEBUG
                print("[Blocks][DAO] Created new session: \(_nextId)")
                #endif
                return _nextId
            }
            sqlite3_finalize(_stmt)
        }
        
        print("[Blocks][DAO ERROR] Failed to create session")
        return nil
    }
    
    // end the active session for user and set (async)
    func endSession(userId: Int, setId: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
                return
            }
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
            else
            {
                print("[Blocks][DAO ERROR] Failed to open database")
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
            
            // find the open session
            let _selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _sessionId: Int64 = 0
            
            if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _sessionId = sqlite3_column_int64(_stmt, 0)
                }
                sqlite3_finalize(_stmt)
            }
            
            guard _sessionId != 0
            else
            {
                #if DEBUG
                print("[Blocks][DAO] No open session to end")
                #endif
                return
            }
            
            // update session end time
            let _updateSQL = "UPDATE blocks_sessions SET ended_at=? WHERE id=?;"
            if sqlite3_prepare_v2(_db, _updateSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                let _now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_text(_stmt, 1, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(_stmt, 2, _sessionId)
                
                if sqlite3_step(_stmt) == SQLITE_DONE
                {
                    #if DEBUG
                    print("[Blocks][DAO] Ended session: \(_sessionId)")
                    #endif
                }
                sqlite3_finalize(_stmt)
            }
        }
    }
    
    // MARK: - Session Updates
    
    // update session stats during gameplay
    func updateSessionStats(userId: Int, setId: Int, score: Int, blocksPlaced: Int, linesCleared: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
                return
            }
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
            else
            {
                print("[Blocks][DAO ERROR] Failed to open database")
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
            
            // find the open session
            let _selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _sessionId: Int64 = 0
            
            if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _sessionId = sqlite3_column_int64(_stmt, 0)
                }
                sqlite3_finalize(_stmt)
            }
            
            guard _sessionId != 0
            else
            {
                #if DEBUG
                print("[Blocks][DAO] No open session to update")
                #endif
                return
            }
            
            // update the stats
            let _updateSQL = "UPDATE blocks_sessions SET score=?, blocks_placed=?, lines_cleared=? WHERE id=?;"
            if sqlite3_prepare_v2(_db, _updateSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(score))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(blocksPlaced))
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(linesCleared))
                sqlite3_bind_int64(_stmt, 4, _sessionId)
                
                if sqlite3_step(_stmt) == SQLITE_DONE
                {
                    #if DEBUG
                    print("[Blocks][DAO] Updated session stats: score=\(score), blocks=\(blocksPlaced), lines=\(linesCleared)")
                    #endif
                }
                sqlite3_finalize(_stmt)
            }
        }
    }
    
    // MARK: - High Score Queries
    
    // get the high score for a user and set
    func getHighScore(userId: Int, setId: Int) -> Int
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return 0
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return 0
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
        var _highScore: Int = 0
        
        let _selectSQL = "SELECT MAX(score) FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;"
        
        if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _highScore = Int(sqlite3_column_int64(_stmt, 0))
            }
            sqlite3_finalize(_stmt)
        }
        
        return _highScore
    }
    
    // get session statistics for a user and set
    func getSessionStats(userId: Int, setId: Int) -> (totalSessions: Int, avgScore: Double, bestScore: Int)
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return (0, 0.0, 0)
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return (0, 0.0, 0)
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
        var _totalSessions: Int = 0
        var _avgScore: Double = 0.0
        var _bestScore: Int = 0
        
        let _selectSQL = """
            SELECT 
                COUNT(*) as total_sessions,
                AVG(score) as avg_score,
                MAX(score) as best_score
            FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        
        if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _totalSessions = Int(sqlite3_column_int64(_stmt, 0))
                _avgScore = sqlite3_column_double(_stmt, 1)
                _bestScore = Int(sqlite3_column_int64(_stmt, 2))
            }
            sqlite3_finalize(_stmt)
        }
        
        return (_totalSessions, _avgScore, _bestScore)
    }
    
    // MARK: - Transactional Session Completion
    
    // complete a session using an existing database connection (for use with GameSessionTracker)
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
    ) -> Result<Int64, BlocksPersistenceError>
    {
        guard let _db = db
        else
        {
            return .failure(.databaseError("Database connection is nil"))
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // begin transaction
        if sqlite3_exec(_db, "BEGIN TRANSACTION;", nil, nil, nil) != SQLITE_OK
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            return .failure(.databaseError("Failed to begin transaction: \(_msg)"))
        }
        
        func rollback(_ msg: String) -> Result<Int64, BlocksPersistenceError>
        {
            _ = sqlite3_exec(_db, "ROLLBACK;", nil, nil, nil)
            print("[Blocks][DAO ERROR] \(msg)")
            return .failure(.databaseError(msg))
        }
        
        var _stmt: OpaquePointer?
        
        // find and update the session
        var _sessionId: Int64 = 0
        let _selectSessionSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        
        if sqlite3_prepare_v2(_db, _selectSessionSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _sessionId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            return rollback("Failed to query session")
        }
        
        // create session if not found (shouldn't happen in normal flow)
        if _sessionId == 0
        {
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "blocks_sessions") ?? 1
            let _insertSessionSQL = "INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, placement_data) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);"
            
            if sqlite3_prepare_v2(_db, _insertSessionSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                let _now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_int64(_stmt, 1, _nextId)
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
                sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(_stmt, 5, sqlite3_int64(finalScore))
                sqlite3_bind_int64(_stmt, 6, sqlite3_int64(blocksPlaced))
                sqlite3_bind_int64(_stmt, 7, sqlite3_int64(linesCleared))
                sqlite3_bind_int64(_stmt, 8, sqlite3_int64(hintsUsed))
                sqlite3_bind_int64(_stmt, 9, sqlite3_int64(questionsCorrect))
                sqlite3_bind_int64(_stmt, 10, sqlite3_int64(questionsTotal))
                sqlite3_bind_text(_stmt, 11, (placementData as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(_stmt) == SQLITE_DONE
                {
                    _sessionId = _nextId
                }
                else
                {
                    sqlite3_finalize(_stmt)
                    return rollback("Failed to create session")
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                return rollback("Failed to prepare session insert")
            }
        }
        
        // update session with final stats and end time
        let _updateSessionSQL = """
            UPDATE blocks_sessions 
            SET score=?, blocks_placed=?, lines_cleared=?, 
                hints_used=?, questions_correct=?, questions_total=?,
                placement_data=?, ended_at=? 
            WHERE id=?;
        """
        
        if sqlite3_prepare_v2(_db, _updateSessionSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(finalScore))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(blocksPlaced))
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(linesCleared))
            sqlite3_bind_int64(_stmt, 4, sqlite3_int64(hintsUsed))
            sqlite3_bind_int64(_stmt, 5, sqlite3_int64(questionsCorrect))
            sqlite3_bind_int64(_stmt, 6, sqlite3_int64(questionsTotal))
            sqlite3_bind_text(_stmt, 7, (placementData as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 8, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 9, _sessionId)
            
            if sqlite3_step(_stmt) != SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                return rollback("Failed to update session")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            return rollback("Failed to prepare session update")
        }
        
        // update set_progress session count
        let _upsertSQL = """
            INSERT INTO set_progress (user_id, set_id, last_reviewed_at, sessions_count_blocks)
            VALUES (?,?,strftime('%Y-%m-%dT%H:%M:%fZ','now'),1)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                sessions_count_blocks = sessions_count_blocks + 1,
                last_reviewed_at = excluded.last_reviewed_at;
        """
        
        if sqlite3_prepare_v2(_db, _upsertSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(_stmt) != SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                return rollback("Failed to update set_progress")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            return rollback("Failed to prepare set_progress upsert")
        }
        
        // commit transaction
        if sqlite3_exec(_db, "COMMIT;", nil, nil, nil) != SQLITE_OK
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            return rollback("Failed to commit: \(_msg)")
        }
        
        #if DEBUG
        print("[Blocks][COMMIT OK] session=\(_sessionId) score=\(finalScore) blocks=\(blocksPlaced) lines=\(linesCleared)")
        #endif
        
        return .success(_sessionId)
    }
    
    // complete a session with final stats in a single transaction (opens its own DB connection)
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
    ) -> Result<Int64, BlocksPersistenceError>
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return .failure(.databaseError("Database initialization failed: \(error.localizedDescription)"))
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return .failure(.databaseError("Failed to open database"))
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        
        return completeSessionWithConnection(
            db: _db,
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
    
    // get aggregated placement heat map data for a user and set
    func getPlacementHeatMapData(userId: Int, setId: Int) -> [[Int]]
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return Array(repeating: Array(repeating: 0, count: 10), count: 10)
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return Array(repeating: Array(repeating: 0, count: 10), count: 10)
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
        var _heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)
        
        let _selectSQL = setId == 0
            ? "SELECT placement_data FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL;"
            : "SELECT placement_data FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL;"
        
        if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                if let _jsonData = sqlite3_column_text(_stmt, 0)
                {
                    let _jsonString = String(cString: _jsonData)
                    if let _tracker = PlacementTracker.fromJSON(_jsonString)
                    {
                        let _sessionHeatMap = _tracker.getHeatMapData()
                        for _row in 0..<10
                        {
                            for _col in 0..<10
                            {
                                _heatMap[_row][_col] += _sessionHeatMap[_row][_col]
                            }
                        }
                    }
                }
            }
            sqlite3_finalize(_stmt)
        }
        
        return _heatMap
    }
    
    // get comprehensive analytics data for a user and set
    func getAnalyticsData(userId: Int, setId: Int) -> BlocksAnalyticsData?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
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
        
        // get aggregated stats
        let _statsSQL = setId == 0 ? """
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
        
        var _totalSessions = 0
        var _averageScore = 0.0
        var _bestScore = 0
        var _totalBlocksPlaced = 0
        var _totalLinesCleared = 0
        var _totalHintsUsed = 0
        var _totalQuestionsCorrect = 0
        var _totalQuestionsAsked = 0
        
        if sqlite3_prepare_v2(_db, _statsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _totalSessions = Int(sqlite3_column_int64(_stmt, 0))
                _averageScore = sqlite3_column_double(_stmt, 1)
                _bestScore = Int(sqlite3_column_int64(_stmt, 2))
                _totalBlocksPlaced = Int(sqlite3_column_int64(_stmt, 3))
                _totalLinesCleared = Int(sqlite3_column_int64(_stmt, 4))
                _totalHintsUsed = Int(sqlite3_column_int64(_stmt, 5))
                _totalQuestionsCorrect = Int(sqlite3_column_int64(_stmt, 6))
                _totalQuestionsAsked = Int(sqlite3_column_int64(_stmt, 7))
            }
            sqlite3_finalize(_stmt)
        }
        
        // get heat map data
        let _heatMapData = getPlacementHeatMapData(userId: userId, setId: setId)
        
        // get score progression (last 20 sessions)
        let _progressionSQL = setId == 0 ? """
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
        
        var _scoreProgression: [Int] = []
        if sqlite3_prepare_v2(_db, _progressionSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                _scoreProgression.append(Int(sqlite3_column_int64(_stmt, 0)))
            }
            sqlite3_finalize(_stmt)
        }
        
        // get recent sessions
        let _recentSQL = setId == 0 ? """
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
        
        var _recentSessions: [BlocksSessionSummary] = []
        if sqlite3_prepare_v2(_db, _recentSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _sessionId = sqlite3_column_int64(_stmt, 0)
                let _score = Int(sqlite3_column_int64(_stmt, 1))
                let _blocksPlaced = Int(sqlite3_column_int64(_stmt, 2))
                let _linesCleared = Int(sqlite3_column_int64(_stmt, 3))
                let _hintsUsed = Int(sqlite3_column_int64(_stmt, 4))
                let _questionsCorrect = Int(sqlite3_column_int64(_stmt, 5))
                let _questionsTotal = Int(sqlite3_column_int64(_stmt, 6))
                
                let _startedAtString = String(cString: sqlite3_column_text(_stmt, 7))
                let _endedAtString = String(cString: sqlite3_column_text(_stmt, 8))
                
                let _formatter = ISO8601DateFormatter()
                let _startedAt = _formatter.date(from: _startedAtString) ?? Date()
                let _endedAt = _formatter.date(from: _endedAtString) ?? Date()
                let _duration = _endedAt.timeIntervalSince(_startedAt)
                
                let _session = BlocksSessionSummary(
                    sessionId: _sessionId,
                    score: _score,
                    blocksPlaced: _blocksPlaced,
                    linesCleared: _linesCleared,
                    hintsUsed: _hintsUsed,
                    questionsCorrect: _questionsCorrect,
                    questionsTotal: _questionsTotal,
                    sessionDate: _endedAt,
                    duration: _duration
                )
                _recentSessions.append(_session)
            }
            sqlite3_finalize(_stmt)
        }
        
        return BlocksAnalyticsData(
            totalSessions: _totalSessions,
            averageScore: _averageScore,
            bestScore: _bestScore,
            totalBlocksPlaced: _totalBlocksPlaced,
            totalLinesCleared: _totalLinesCleared,
            totalHintsUsed: _totalHintsUsed,
            totalQuestionsCorrect: _totalQuestionsCorrect,
            totalQuestionsAsked: _totalQuestionsAsked,
            heatMapData: _heatMapData,
            scoreProgression: _scoreProgression.reversed(), // show oldest to newest
            recentSessions: _recentSessions
        )
    }
    
    // get all sessions for a user and set
    func getAllSessions(userId: Int, setId: Int) -> [BlocksSessionSummary]
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return []
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return []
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
        var _sessions: [BlocksSessionSummary] = []
        
        let _sessionsSQL = setId == 0 ? """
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
        
        if sqlite3_prepare_v2(_db, _sessionsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _sessionId = sqlite3_column_int64(_stmt, 0)
                let _score = Int(sqlite3_column_int64(_stmt, 1))
                let _blocksPlaced = Int(sqlite3_column_int64(_stmt, 2))
                let _linesCleared = Int(sqlite3_column_int64(_stmt, 3))
                let _hintsUsed = Int(sqlite3_column_int64(_stmt, 4))
                let _questionsCorrect = Int(sqlite3_column_int64(_stmt, 5))
                let _questionsTotal = Int(sqlite3_column_int64(_stmt, 6))
                
                var _startDate = Date()
                if let _startStr = sqlite3_column_text(_stmt, 7)
                {
                    let _startString = String(cString: _startStr)
                    if let _date = ISO8601DateFormatter().date(from: _startString)
                    {
                        _startDate = _date
                    }
                }
                
                var _duration: TimeInterval?
                if let _endStr = sqlite3_column_text(_stmt, 8)
                {
                    let _endString = String(cString: _endStr)
                    if let _date = ISO8601DateFormatter().date(from: _endString)
                    {
                        _duration = _date.timeIntervalSince(_startDate)
                    }
                }
                
                _sessions.append(BlocksSessionSummary(
                    sessionId: _sessionId,
                    score: _score,
                    blocksPlaced: _blocksPlaced,
                    linesCleared: _linesCleared,
                    hintsUsed: _hintsUsed,
                    questionsCorrect: _questionsCorrect,
                    questionsTotal: _questionsTotal,
                    sessionDate: _startDate,
                    duration: _duration
                ))
            }
            sqlite3_finalize(_stmt)
        }
        
        return _sessions
    }
    
    // get detailed information for a specific session
    func getSessionDetail(sessionId: Int64) -> BlocksSessionDetail?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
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
        
        let _detailSQL = """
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
        
        if sqlite3_prepare_v2(_db, _detailSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sessionId)
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _score = Int(sqlite3_column_int64(_stmt, 0))
                let _blocksPlaced = Int(sqlite3_column_int64(_stmt, 1))
                let _linesCleared = Int(sqlite3_column_int64(_stmt, 2))
                let _hintsUsed = Int(sqlite3_column_int64(_stmt, 3))
                let _questionsCorrect = Int(sqlite3_column_int64(_stmt, 4))
                let _questionsTotal = Int(sqlite3_column_int64(_stmt, 5))
                
                var _startDate = Date()
                if let _startStr = sqlite3_column_text(_stmt, 6)
                {
                    let _startString = String(cString: _startStr)
                    if let _date = ISO8601DateFormatter().date(from: _startString)
                    {
                        _startDate = _date
                    }
                }
                
                var _endDate: Date?
                var _duration: TimeInterval?
                if let _endStr = sqlite3_column_text(_stmt, 7)
                {
                    let _endString = String(cString: _endStr)
                    if let _date = ISO8601DateFormatter().date(from: _endString)
                    {
                        _endDate = _date
                        _duration = _date.timeIntervalSince(_startDate)
                    }
                }
                
                var _placementData: String?
                if let _placementStr = sqlite3_column_text(_stmt, 8)
                {
                    _placementData = String(cString: _placementStr)
                }
                
                let _accuracy = _questionsTotal > 0 ? Double(_questionsCorrect) / Double(_questionsTotal) : 0.0
                let _hintsEfficiency = _blocksPlaced > 0 ? Double(_hintsUsed) / Double(_blocksPlaced) : 0.0
                
                sqlite3_finalize(_stmt)
                
                return BlocksSessionDetail(
                    sessionId: sessionId,
                    score: _score,
                    blocksPlaced: _blocksPlaced,
                    linesCleared: _linesCleared,
                    hintsUsed: _hintsUsed,
                    questionsCorrect: _questionsCorrect,
                    questionsTotal: _questionsTotal,
                    startDate: _startDate,
                    endDate: _endDate,
                    duration: _duration,
                    placementData: _placementData,
                    accuracy: _accuracy,
                    hintsEfficiency: _hintsEfficiency
                )
            }
            sqlite3_finalize(_stmt)
        }
        
        return nil
    }
}
