/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_open`/`sqlite3_close` with `Connection(path)` initialization
 * - Replaced `sqlite3_exec` with `db.run(sql)` for executing SQL statements
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()` and `db.run()`
 * - Replaced transactions with `db.run("BEGIN TRANSACTION;")` and `db.run("COMMIT;")`
 * - All SQL execution now uses raw SQL strings via `db.run()` or `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import Foundation
import SQLite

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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // check for existing open session first
        let _selectSQL = """
            SELECT id
            FROM blocks_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1
            """
        var _existingId: Int64 = 0
        
        let _selectStmt = try? _db.prepare(_selectSQL, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _existingId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _existingId = Int64(_id)
            }
        }
        
        if _existingId != 0
        {
            #if DEBUG
            print("[Blocks][DAO] Found existing open session: \(_existingId)")
            #endif
            return _existingId
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // create new session if none exists
        let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "blocks_sessions") ?? 1
        let _insertSQL = """
            INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared)
            VALUES (?, ?, ?, ?, 0, 0, 0)
            """
        
        do
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            try _db.run(_insertSQL, _nextId, userId, setId, _now)
            #if DEBUG
            print("[Blocks][DAO] Created new session: \(_nextId)")
            #endif
            return _nextId
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to create session")
            return nil
        }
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
            
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                print("[Blocks][DAO ERROR] Failed to open database")
                return
            }
            
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            // find the open session
            let _selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _sessionId: Int64 = 0
            
            let _selectStmt = try? _db.prepare(_selectSQL, userId, setId)
            if let _row = _selectStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _sessionId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _sessionId = Int64(_id)
                }
            }
            
            guard _sessionId != 0
            else
            {
                #if DEBUG
                print("[Blocks][DAO] No open session to end")
                #endif
                return
            }
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            // update session end time
            let _updateSQL = """
                UPDATE blocks_sessions
                SET ended_at=?
                WHERE id=?
                """
            let _now = ISO8601DateFormatter().string(from: Date())
            try? _db.run(_updateSQL, _now, _sessionId)
            #if DEBUG
            print("[Blocks][DAO] Ended session: \(_sessionId)")
            #endif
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
            
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                print("[Blocks][DAO ERROR] Failed to open database")
                return
            }
            
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            // find the open session
            let _selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _sessionId: Int64 = 0
            
            let _selectStmt = try? _db.prepare(_selectSQL, userId, setId)
            if let _row = _selectStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _sessionId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _sessionId = Int64(_id)
                }
            }
            
            guard _sessionId != 0
            else
            {
                #if DEBUG
                print("[Blocks][DAO] No open session to update")
                #endif
                return
            }
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            // update the stats
            let _updateSQL = """
                UPDATE blocks_sessions
                SET score=?, blocks_placed=?, lines_cleared=?
                WHERE id=?
                """
            _ = try? _db.run(_updateSQL, score, blocksPlaced, linesCleared, _sessionId)
            #if DEBUG
            print("[Blocks][DAO] Updated session stats: score=\(score), blocks=\(blocksPlaced), lines=\(linesCleared)")
            #endif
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return 0
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _selectSQL = """
            SELECT MAX(score)
            FROM blocks_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            """
        
        var _highScore: Int = 0
        let _stmt = try? _db.prepare(_selectSQL, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _score = _row[0] as? Int64
            {
                _highScore = Int(_score)
            }
            else if let _score = _row[0] as? Int
            {
                _highScore = _score
            }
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return (0, 0.0, 0)
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        let _stmt = try? _db.prepare(_selectSQL, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
            if let _total = _row[0] as? Int64
            {
                _totalSessions = Int(_total)
            }
            else if let _total = _row[0] as? Int
            {
                _totalSessions = _total
            }
            
            if let _avg = _row[1] as? Double
            {
                _avgScore = _avg
            }
            else if let _avg = _row[1] as? Int64
            {
                _avgScore = Double(_avg)
            }
            else if let _avg = _row[1] as? Int
            {
                _avgScore = Double(_avg)
            }
            
            if let _best = _row[2] as? Int64
            {
                _bestScore = Int(_best)
            }
            else if let _best = _row[2] as? Int
            {
                _bestScore = _best
            }
        }
        
        return (_totalSessions, _avgScore, _bestScore)
    }
    
    // MARK: - Transactional Session Completion
    
    // complete a session using an existing database connection (for use with GameSessionTracker)
    func completeSessionWithConnection(
        db: Connection,
        userId: Int,
        setId: Int,
        finalScore: Int,
        blocksPlaced: Int,
        linesCleared: Int,
        hintsUsed: Int,
        questionsCorrect: Int,
        questionsTotal: Int,
        placementData: String
    ) -> Swift.Result<Int64, BlocksPersistenceError>
    {
        let _db = db
        var _sessionId: Int64 = 0
        let _now = ISO8601DateFormatter().string(from: Date())

        do
        {
            // SQLite.swift has a built-in transaction helper that automatically commits/rolls back.
            try _db.transaction
            {
                // 1) Find open session (if it exists)
                let _selectSessionSQL = """
                    SELECT id
                    FROM blocks_sessions
                    WHERE user_id=? AND set_id=? AND ended_at IS NULL
                    LIMIT 1
                    """

                if let _row = try _db.prepare(_selectSessionSQL, userId, setId).makeIterator().next()
                {
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                }

                // 2) If there was no open session, create one (rare, but keeps the old behaviour)
                if _sessionId == 0
                {
                    let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "blocks_sessions") ?? 1
                    let _insertSessionSQL = """
                        INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, placement_data)
                        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """
                    try _db.run(
                        _insertSessionSQL,
                        _nextId,
                        userId,
                        setId,
                        _now,
                        finalScore,
                        blocksPlaced,
                        linesCleared,
                        hintsUsed,
                        questionsCorrect,
                        questionsTotal,
                        placementData
                    )
                    _sessionId = _nextId
                }

                // 3) Update session with final stats + end time
                let _updateSessionSQL = """
                    UPDATE blocks_sessions
                    SET score=?, blocks_placed=?, lines_cleared=?,
                        hints_used=?, questions_correct=?, questions_total=?,
                        placement_data=?, ended_at=?
                    WHERE id=?;
                    """

                try _db.run(
                    _updateSessionSQL,
                    finalScore,
                    blocksPlaced,
                    linesCleared,
                    hintsUsed,
                    questionsCorrect,
                    questionsTotal,
                    placementData,
                    _now,
                    _sessionId
                )

                // 4) Update set_progress (sessions_count_blocks + 1)
                let _checkExistsSQL = """
                    SELECT id
                    FROM set_progress
                    WHERE user_id=? AND set_id=?
                    LIMIT 1
                    """

                let _exists = (try _db.prepare(_checkExistsSQL, userId, setId).makeIterator().next() != nil)

                if _exists
                {
                    let _updateSQL = """
                        UPDATE set_progress
                        SET sessions_count_blocks = sessions_count_blocks + 1, last_reviewed_at=?
                        WHERE user_id=? AND set_id=?
                        """
                    try _db.run(_updateSQL, _now, userId, setId)
                }
                else
                {
                    let _insertSQL = """
                        INSERT INTO set_progress (user_id, set_id, last_reviewed_at, sessions_count_blocks)
                        VALUES (?,?,?,1)
                        """
                    try _db.run(_insertSQL, userId, setId, _now)
                }
            }

            #if DEBUG
            print("[Blocks][COMMIT OK] session=\(_sessionId) score=\(finalScore) blocks=\(blocksPlaced) lines=\(linesCleared)")
            #endif

            return .success(_sessionId)
        }
        catch
        {
            return .failure(.databaseError("Failed to save Blocks session: \(error.localizedDescription)"))
        }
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
    ) -> Swift.Result<Int64, BlocksPersistenceError>
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return .failure(.databaseError("Database initialization failed: \(error.localizedDescription)"))
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return .failure(.databaseError("Failed to open database"))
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return Array(repeating: Array(repeating: 0, count: 10), count: 10)
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        var _heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)
        
        let _selectSQL = setId == 0
            ? """
                SELECT placement_data
                FROM blocks_sessions
                WHERE user_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL
                """
            : """
                SELECT placement_data
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL
                """
        
        // SQLite.swift: Handle conditional SQL with different parameter counts
        if setId == 0
        {
            if let _stmt = try? _db.prepare(_selectSQL, userId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                    if let _jsonString = _row[0] as? String
                    {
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
            }
        }
        else
        {
            if let _stmt = try? _db.prepare(_selectSQL, userId, setId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                    if let _jsonString = _row[0] as? String
                    {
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
            }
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        if setId == 0
        {
            let _stmt = try? _db.prepare(_statsSQL, userId)
            if let _row = _stmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
                if let _total = _row[0] as? Int64
                {
                    _totalSessions = Int(_total)
                }
                else if let _total = _row[0] as? Int
                {
                    _totalSessions = _total
                }
                
                if let _avg = _row[1] as? Double
                {
                    _averageScore = _avg
                }
                else if let _avg = _row[1] as? Int64
                {
                    _averageScore = Double(_avg)
                }
                else if let _avg = _row[1] as? Int
                {
                    _averageScore = Double(_avg)
                }
                
                if let _best = _row[2] as? Int64
                {
                    _bestScore = Int(_best)
                }
                else if let _best = _row[2] as? Int
                {
                    _bestScore = _best
                }
                
                if let _blocks = _row[3] as? Int64
                {
                    _totalBlocksPlaced = Int(_blocks)
                }
                else if let _blocks = _row[3] as? Int
                {
                    _totalBlocksPlaced = _blocks
                }
                
                if let _lines = _row[4] as? Int64
                {
                    _totalLinesCleared = Int(_lines)
                }
                else if let _lines = _row[4] as? Int
                {
                    _totalLinesCleared = _lines
                }
                
                if let _hints = _row[5] as? Int64
                {
                    _totalHintsUsed = Int(_hints)
                }
                else if let _hints = _row[5] as? Int
                {
                    _totalHintsUsed = _hints
                }
                
                if let _correct = _row[6] as? Int64
                {
                    _totalQuestionsCorrect = Int(_correct)
                }
                else if let _correct = _row[6] as? Int
                {
                    _totalQuestionsCorrect = _correct
                }
                
                if let _total = _row[7] as? Int64
                {
                    _totalQuestionsAsked = Int(_total)
                }
                else if let _total = _row[7] as? Int
                {
                    _totalQuestionsAsked = _total
                }
            }
        }
        else
        {
            let _stmt = try? _db.prepare(_statsSQL, userId, setId)
            if let _row = _stmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
                if let _total = _row[0] as? Int64
                {
                    _totalSessions = Int(_total)
                }
                else if let _total = _row[0] as? Int
                {
                    _totalSessions = _total
                }
                
                if let _avg = _row[1] as? Double
                {
                    _averageScore = _avg
                }
                else if let _avg = _row[1] as? Int64
                {
                    _averageScore = Double(_avg)
                }
                else if let _avg = _row[1] as? Int
                {
                    _averageScore = Double(_avg)
                }
                
                if let _best = _row[2] as? Int64
                {
                    _bestScore = Int(_best)
                }
                else if let _best = _row[2] as? Int
                {
                    _bestScore = _best
                }
                
                if let _blocks = _row[3] as? Int64
                {
                    _totalBlocksPlaced = Int(_blocks)
                }
                else if let _blocks = _row[3] as? Int
                {
                    _totalBlocksPlaced = _blocks
                }
                
                if let _lines = _row[4] as? Int64
                {
                    _totalLinesCleared = Int(_lines)
                }
                else if let _lines = _row[4] as? Int
                {
                    _totalLinesCleared = _lines
                }
                
                if let _hints = _row[5] as? Int64
                {
                    _totalHintsUsed = Int(_hints)
                }
                else if let _hints = _row[5] as? Int
                {
                    _totalHintsUsed = _hints
                }
                
                if let _correct = _row[6] as? Int64
                {
                    _totalQuestionsCorrect = Int(_correct)
                }
                else if let _correct = _row[6] as? Int
                {
                    _totalQuestionsCorrect = _correct
                }
                
                if let _total = _row[7] as? Int64
                {
                    _totalQuestionsAsked = Int(_total)
                }
                else if let _total = _row[7] as? Int
                {
                    _totalQuestionsAsked = _total
                }
            }
        }
        
        // get heat map data
        let _heatMapData = getPlacementHeatMapData(userId: userId, setId: setId)
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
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
        if setId == 0
        {
            if let _stmt = try? _db.prepare(_progressionSQL, userId)
            {
                for _row in _stmt
                {
                    if let _score = _row[0] as? Int64
                    {
                        _scoreProgression.append(Int(_score))
                    }
                    else if let _score = _row[0] as? Int
                    {
                        _scoreProgression.append(_score)
                    }
                }
            }
        }
        else
        {
            if let _stmt = try? _db.prepare(_progressionSQL, userId, setId)
            {
                for _row in _stmt
                {
                    if let _score = _row[0] as? Int64
                    {
                        _scoreProgression.append(Int(_score))
                    }
                    else if let _score = _row[0] as? Int
                    {
                        _scoreProgression.append(_score)
                    }
                }
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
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
        if setId == 0
        {
            if let _stmt = try? _db.prepare(_recentSQL, userId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                    
                    var _score = 0
                    if let _s = _row[1] as? Int64
                    {
                        _score = Int(_s)
                    }
                    else if let _s = _row[1] as? Int
                    {
                        _score = _s
                    }
                    
                    var _blocksPlaced = 0
                    if let _b = _row[2] as? Int64
                    {
                        _blocksPlaced = Int(_b)
                    }
                    else if let _b = _row[2] as? Int
                    {
                        _blocksPlaced = _b
                    }
                    
                    var _linesCleared = 0
                    if let _l = _row[3] as? Int64
                    {
                        _linesCleared = Int(_l)
                    }
                    else if let _l = _row[3] as? Int
                    {
                        _linesCleared = _l
                    }
                    
                    var _hintsUsed = 0
                    if let _h = _row[4] as? Int64
                    {
                        _hintsUsed = Int(_h)
                    }
                    else if let _h = _row[4] as? Int
                    {
                        _hintsUsed = _h
                    }
                    
                    var _questionsCorrect = 0
                    if let _q = _row[5] as? Int64
                    {
                        _questionsCorrect = Int(_q)
                    }
                    else if let _q = _row[5] as? Int
                    {
                        _questionsCorrect = _q
                    }
                    
                    var _questionsTotal = 0
                    if let _q = _row[6] as? Int64
                    {
                        _questionsTotal = Int(_q)
                    }
                    else if let _q = _row[6] as? Int
                    {
                        _questionsTotal = _q
                    }
                    
                    let _startedAtString = _row[7] as? String ?? ""
                    let _endedAtString = _row[8] as? String ?? ""
                    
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
            }
        }
        else
        {
            if let _stmt = try? _db.prepare(_recentSQL, userId, setId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                    
                    var _score = 0
                    if let _s = _row[1] as? Int64
                    {
                        _score = Int(_s)
                    }
                    else if let _s = _row[1] as? Int
                    {
                        _score = _s
                    }
                    
                    var _blocksPlaced = 0
                    if let _b = _row[2] as? Int64
                    {
                        _blocksPlaced = Int(_b)
                    }
                    else if let _b = _row[2] as? Int
                    {
                        _blocksPlaced = _b
                    }
                    
                    var _linesCleared = 0
                    if let _l = _row[3] as? Int64
                    {
                        _linesCleared = Int(_l)
                    }
                    else if let _l = _row[3] as? Int
                    {
                        _linesCleared = _l
                    }
                    
                    var _hintsUsed = 0
                    if let _h = _row[4] as? Int64
                    {
                        _hintsUsed = Int(_h)
                    }
                    else if let _h = _row[4] as? Int
                    {
                        _hintsUsed = _h
                    }
                    
                    var _questionsCorrect = 0
                    if let _q = _row[5] as? Int64
                    {
                        _questionsCorrect = Int(_q)
                    }
                    else if let _q = _row[5] as? Int
                    {
                        _questionsCorrect = _q
                    }
                    
                    var _questionsTotal = 0
                    if let _q = _row[6] as? Int64
                    {
                        _questionsTotal = Int(_q)
                    }
                    else if let _q = _row[6] as? Int
                    {
                        _questionsTotal = _q
                    }
                    
                    let _startedAtString = _row[7] as? String ?? ""
                    let _endedAtString = _row[8] as? String ?? ""
                    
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
            }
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return []
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        if setId == 0
        {
            if let _stmt = try? _db.prepare(_sessionsSQL, userId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                    
                    var _score = 0
                    if let _s = _row[1] as? Int64
                    {
                        _score = Int(_s)
                    }
                    else if let _s = _row[1] as? Int
                    {
                        _score = _s
                    }
                    
                    var _blocksPlaced = 0
                    if let _b = _row[2] as? Int64
                    {
                        _blocksPlaced = Int(_b)
                    }
                    else if let _b = _row[2] as? Int
                    {
                        _blocksPlaced = _b
                    }
                    
                    var _linesCleared = 0
                    if let _l = _row[3] as? Int64
                    {
                        _linesCleared = Int(_l)
                    }
                    else if let _l = _row[3] as? Int
                    {
                        _linesCleared = _l
                    }
                    
                    var _hintsUsed = 0
                    if let _h = _row[4] as? Int64
                    {
                        _hintsUsed = Int(_h)
                    }
                    else if let _h = _row[4] as? Int
                    {
                        _hintsUsed = _h
                    }
                    
                    var _questionsCorrect = 0
                    if let _q = _row[5] as? Int64
                    {
                        _questionsCorrect = Int(_q)
                    }
                    else if let _q = _row[5] as? Int
                    {
                        _questionsCorrect = _q
                    }
                    
                    var _questionsTotal = 0
                    if let _q = _row[6] as? Int64
                    {
                        _questionsTotal = Int(_q)
                    }
                    else if let _q = _row[6] as? Int
                    {
                        _questionsTotal = _q
                    }
                    
                    var _startDate = Date()
                    if let _startString = _row[7] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }
                    
                    var _duration: TimeInterval?
                    if let _endString = _row[8] as? String
                    {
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
            }
        }
        else
        {
            if let _stmt = try? _db.prepare(_sessionsSQL, userId, setId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                    
                    var _score = 0
                    if let _s = _row[1] as? Int64
                    {
                        _score = Int(_s)
                    }
                    else if let _s = _row[1] as? Int
                    {
                        _score = _s
                    }
                    
                    var _blocksPlaced = 0
                    if let _b = _row[2] as? Int64
                    {
                        _blocksPlaced = Int(_b)
                    }
                    else if let _b = _row[2] as? Int
                    {
                        _blocksPlaced = _b
                    }
                    
                    var _linesCleared = 0
                    if let _l = _row[3] as? Int64
                    {
                        _linesCleared = Int(_l)
                    }
                    else if let _l = _row[3] as? Int
                    {
                        _linesCleared = _l
                    }
                    
                    var _hintsUsed = 0
                    if let _h = _row[4] as? Int64
                    {
                        _hintsUsed = Int(_h)
                    }
                    else if let _h = _row[4] as? Int
                    {
                        _hintsUsed = _h
                    }
                    
                    var _questionsCorrect = 0
                    if let _q = _row[5] as? Int64
                    {
                        _questionsCorrect = Int(_q)
                    }
                    else if let _q = _row[5] as? Int
                    {
                        _questionsCorrect = _q
                    }
                    
                    var _questionsTotal = 0
                    if let _q = _row[6] as? Int64
                    {
                        _questionsTotal = Int(_q)
                    }
                    else if let _q = _row[6] as? Int
                    {
                        _questionsTotal = _q
                    }
                    
                    var _startDate = Date()
                    if let _startString = _row[7] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }
                    
                    var _duration: TimeInterval?
                    if let _endString = _row[8] as? String
                    {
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
            }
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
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
            WHERE id=?
            """
        
        let _stmt = try? _db.prepare(_detailSQL, sessionId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
            var _score = 0
            if let _s = _row[0] as? Int64
            {
                _score = Int(_s)
            }
            else if let _s = _row[0] as? Int
            {
                _score = _s
            }
            
            var _blocksPlaced = 0
            if let _b = _row[1] as? Int64
            {
                _blocksPlaced = Int(_b)
            }
            else if let _b = _row[1] as? Int
            {
                _blocksPlaced = _b
            }
            
            var _linesCleared = 0
            if let _l = _row[2] as? Int64
            {
                _linesCleared = Int(_l)
            }
            else if let _l = _row[2] as? Int
            {
                _linesCleared = _l
            }
            
            var _hintsUsed = 0
            if let _h = _row[3] as? Int64
            {
                _hintsUsed = Int(_h)
            }
            else if let _h = _row[3] as? Int
            {
                _hintsUsed = _h
            }
            
            var _questionsCorrect = 0
            if let _q = _row[4] as? Int64
            {
                _questionsCorrect = Int(_q)
            }
            else if let _q = _row[4] as? Int
            {
                _questionsCorrect = _q
            }
            
            var _questionsTotal = 0
            if let _q = _row[5] as? Int64
            {
                _questionsTotal = Int(_q)
            }
            else if let _q = _row[5] as? Int
            {
                _questionsTotal = _q
            }
            
            var _startDate = Date()
            if let _startString = _row[6] as? String
            {
                if let _date = ISO8601DateFormatter().date(from: _startString)
                {
                    _startDate = _date
                }
            }
            
            var _endDate: Date?
            var _duration: TimeInterval?
            if let _endString = _row[7] as? String
            {
                if let _date = ISO8601DateFormatter().date(from: _endString)
                {
                    _endDate = _date
                    _duration = _date.timeIntervalSince(_startDate)
                }
            }
            
            let _placementData = _row[8] as? String
            
            let _accuracy = _questionsTotal > 0 ? Double(_questionsCorrect) / Double(_questionsTotal) : 0.0
            let _hintsEfficiency = _blocksPlaced > 0 ? Double(_hintsUsed) / Double(_blocksPlaced) : 0.0
            
            let _result = BlocksSessionDetail(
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
            
            return _result
        }
        
        return nil
    }
}
