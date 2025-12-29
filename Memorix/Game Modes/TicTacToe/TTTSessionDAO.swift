// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

enum TTTPersistenceError: Error
{
    case databaseError(String)
    
    var message: String
    {
        switch self
        {
        case .databaseError(let _msg):
            return _msg
        }
    }
}

final class TTTSessionDAO
{
    static let shared = TTTSessionDAO()
    
    private init() {}
    
    func startSession(userId: Int, setId: Int) -> Int64? {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[TTT][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[TTT][DAO ERROR] Failed to open database")
            return nil
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        
        // Check for existing open session
        let selectSQL = "SELECT id FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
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
            return existingId
        }
        
        // Create new session
        let nextId = DatabaseManager.nextAvailableId(db: db, table: "ttt_sessions") ?? 1
        let insertSQL = "INSERT INTO ttt_sessions (id, user_id, set_id, started_at, total_games) VALUES (?, ?, ?, ?, 0);"
        
        if sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK {
            let now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(stmt, 1, nextId)
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(setId))
            sqlite3_bind_text(stmt, 4, (now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(stmt) == SQLITE_DONE {
                sqlite3_finalize(stmt)
                #if DEBUG_TTT
                print("[TTT][DAO] Created new session: \(nextId)")
                #endif
                return nextId
            }
            sqlite3_finalize(stmt)
        }
        
        print("[TTT][DAO ERROR] Failed to create session")
        return nil
    }
    
    func endSession(userId: Int, setId: Int) {
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                print("[TTT][DAO ERROR] Database ensure failed: \(error)")
                return
            }
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
            else
            {
                print("[TTT][DAO ERROR] Failed to open database")
                return
            }
            defer { if let _db { sqlite3_close(_db) } }
            
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            _ = self.endActiveSessionWithConnection(db: _db, userId: userId, setId: setId)
        }
    }
    
    // ends active session using an existing database connection (for use with GameSessionTracker)
    func endActiveSessionWithConnection(db: OpaquePointer?, userId: Int, setId: Int) -> Int64?
    {
        guard let _db = db else { return nil }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var _stmt: OpaquePointer?
        let _sqlSelect = "SELECT id FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _rowId: Int64 = 0
        
        if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _rowId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _error = String(cString: sqlite3_errmsg(_db))
            print("[TTT][DAO ERROR] Failed to prepare select: \(_error)")
            return nil
        }
        
        if _rowId == 0
        {
            return nil
        }
        
        let _sqlUpdate = "UPDATE ttt_sessions SET ended_at=? WHERE id=?;"
        if sqlite3_prepare_v2(_db, _sqlUpdate, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_text(_stmt, 1, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 2, _rowId)
            let _result = sqlite3_step(_stmt)
            if _result == SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                return _rowId
            }
            else
            {
                let _error = String(cString: sqlite3_errmsg(_db))
                print("[TTT][DAO ERROR] Failed to update session: \(_error)")
                sqlite3_finalize(_stmt)
                return nil
            }
        }
        else
        {
            let _error = String(cString: sqlite3_errmsg(_db))
            print("[TTT][DAO ERROR] Failed to prepare update: \(_error)")
            return nil
        }
    }
    
    // MARK: - Transactional Game Persistence
    
    // persist a complete game with all moves in a single ACID transaction
    func persistGame(
        userId: Int,
        setId: Int,
        gameStats: TTTGameStats,
        moves: [TTTMove],
        result: String,
        aiDepth: Int,
        aiTau: Double
    ) -> Result<(sessionId: Int64, gameId: Int64), TTTPersistenceError>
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
        defer { if let _db { sqlite3_close(_db) } }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // BEGIN TRANSACTION
        if sqlite3_exec(_db, "BEGIN TRANSACTION;", nil, nil, nil) != SQLITE_OK
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            return .failure(.databaseError("Failed to begin transaction: \(_msg)"))
        }
        
        func rollback(_ _msg: String) -> Result<(sessionId: Int64, gameId: Int64), TTTPersistenceError>
        {
            _ = sqlite3_exec(_db!, "ROLLBACK;", nil, nil, nil)
            print("[TTT][DAO ERROR] \(_msg)")
            return .failure(.databaseError(_msg))
        }
        
        var _stmt: OpaquePointer?
        
        // 1. get or create session
        var _sessionId: Int64 = 0
        let _selectSessionSQL = "SELECT id FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        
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
        
        // create session if not found
        if _sessionId == 0
        {
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ttt_sessions") ?? 1
            let _insertSessionSQL = "INSERT INTO ttt_sessions (id, user_id, set_id, started_at, total_games) VALUES (?, ?, ?, ?, 0);"
            
            if sqlite3_prepare_v2(_db, _insertSessionSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                let _now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_int64(_stmt, 1, _nextId)
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
                sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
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
        
        // 2. update session stats
        let _updateSessionSQL = """
            UPDATE ttt_sessions 
            SET total_games = total_games + 1, last_ai_depth = ?, last_ai_tau = ? 
            WHERE id = ?;
        """
        
        if sqlite3_prepare_v2(_db, _updateSessionSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(aiDepth))
            sqlite3_bind_double(_stmt, 2, aiTau)
            sqlite3_bind_int64(_stmt, 3, _sessionId)
            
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
        
        // 3. insert game record
        let _nextGameId = DatabaseManager.nextAvailableId(db: _db, table: "ttt_games") ?? 1
        let _insertGameSQL = """
            INSERT INTO ttt_games 
            (id, session_id, started_at, ended_at, result, ai_depth, ai_tau, human_accuracy, avg_q_time, moves_total, remediation_count)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        
        var _gameId: Int64 = 0
        if sqlite3_prepare_v2(_db, _insertGameSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(_stmt, 1, _nextGameId)
            sqlite3_bind_int64(_stmt, 2, _sessionId)
            sqlite3_bind_text(_stmt, 3, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 5, (result as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 6, sqlite3_int64(aiDepth))
            sqlite3_bind_double(_stmt, 7, aiTau)
            sqlite3_bind_double(_stmt, 8, gameStats.humanAccuracy)
            sqlite3_bind_double(_stmt, 9, gameStats.avgQuestionTime)
            sqlite3_bind_int64(_stmt, 10, sqlite3_int64(gameStats.totalMoves))
            sqlite3_bind_int64(_stmt, 11, sqlite3_int64(gameStats.remediationRequiredCount))
            
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                _gameId = _nextGameId
            }
            else
            {
                sqlite3_finalize(_stmt)
                return rollback("Failed to insert game")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            return rollback("Failed to prepare game insert")
        }
        
        // 4. update flashcard progress using SM2Scheduler for each answered question
        let _scheduler = SM2Scheduler()
        var _flashcardsUpdated = 0
        
        for _move in moves
        {
            guard let _flashcardId = _move.flashcardId,
                  let _isCorrect = _move.isCorrect
            else
            {
                continue
            }
            
            // map correctness to SM2 evaluation
            let _evaluation: Evaluation
            if _isCorrect
            {
                _evaluation = Evaluation(score: .good)
            }
            else
            {
                _evaluation = Evaluation(score: .blackout)
            }
            
            // update progress using existing connection (skip set_progress update, we'll do it in bulk)
            _scheduler.updateProgressWithConnection(
                db: _db,
                for: _flashcardId,
                userId: userId,
                evaluation: _evaluation,
                skipSetProgressUpdate: true
            )
            
            _flashcardsUpdated += 1
        }
        
        // 5. update set_progress aggregates
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        var _dueToday: Int64 = 0
        
        let _aggSQL = """
            SELECT 
                IFNULL(SUM(total_attempts),0),
                IFNULL(SUM(correct_attempts),0),
                IFNULL(AVG(NULLIF(avg_difficulty,0.0)),0.0)
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
        """
        
        if sqlite3_prepare_v2(_db, _aggSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setTotalAttempts = sqlite3_column_int64(_stmt, 0)
                _setCorrectAttempts = sqlite3_column_int64(_stmt, 1)
                _setAvgDifficulty = sqlite3_column_double(_stmt, 2)
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            return rollback("Failed to aggregate flashcard progress")
        }
        
        let _dueSQL = """
            SELECT 
                SUM(CASE WHEN p.next_due_at IS NULL OR date(p.next_due_at) = date('now') THEN 1 ELSE 0 END) AS due_today
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
        """
        
        if sqlite3_prepare_v2(_db, _dueSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _dueToday = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            return rollback("Failed to compute due counts")
        }
        
        let _upsertSQL = """
            INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
            VALUES (?,?,?,?,?,?,?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                last_reviewed_at=excluded.last_reviewed_at,
                total_attempts=excluded.total_attempts,
                correct_attempts=excluded.correct_attempts,
                avg_difficulty=excluded.avg_difficulty,
                cards_due_today=excluded.cards_due_today;
        """
        
        if sqlite3_prepare_v2(_db, _upsertSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_text(_stmt, 3, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 4, _setTotalAttempts)
            sqlite3_bind_int64(_stmt, 5, _setCorrectAttempts)
            sqlite3_bind_double(_stmt, 6, _setAvgDifficulty)
            sqlite3_bind_int64(_stmt, 7, _dueToday)
            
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
        
        // 6. update user theta based on game performance (optional calibration)
        if !moves.isEmpty
        {
            let _ = updateUserThetaFromGame(db: _db!, userId: userId, setId: setId, moves: moves)
        }
        
        // 7. COMMIT
        if sqlite3_exec(_db, "COMMIT;", nil, nil, nil) != SQLITE_OK
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            return rollback("Failed to commit: \(_msg)")
        }
        
        #if DEBUG_TTT
        print("[TTT][COMMIT OK] session=\(_sessionId) game=\(_gameId) result=\(result) acc=\(String(format: "%.2f", gameStats.humanAccuracy)) avgT=\(String(format: "%.2f", gameStats.avgQuestionTime)) moves=\(gameStats.totalMoves)")
        #endif
        
        return .success((sessionId: _sessionId, gameId: _gameId))
    }
    
    // MARK: - User Theta Calibration
    
    // update user theta based on game performance using Rasch model errors
    // similar to Memory Ladder's approach: exponential moving average on signed errors
    private func updateUserThetaFromGame(db: OpaquePointer, userId: Int, setId: Int, moves: [TTTMove]) -> Bool
    {
        // get current theta
        var _currentTheta: Double = 0.0
        var _stmt: OpaquePointer?
        let _selectSQL = "SELECT user_theta FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        
        if sqlite3_prepare_v2(db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _currentTheta = sqlite3_column_double(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        
        // calculate signed errors for each move
        var _signedErrors: [Double] = []
        
        for _move in moves
        {
            // get flashcard difficulty
            var _difficulty: Double = 2.5 // default for new cards
            var _diffStmt: OpaquePointer?
            let _diffSQL = "SELECT avg_difficulty FROM flashcard_progress WHERE flashcard_id=? LIMIT 1;"
            
            if sqlite3_prepare_v2(db, _diffSQL, -1, &_diffStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_diffStmt, 1, sqlite3_int64(_move.flashcardId ?? 0))
                
                if sqlite3_step(_diffStmt) == SQLITE_ROW
                {
                    _difficulty = sqlite3_column_double(_diffStmt, 0)
                }
                sqlite3_finalize(_diffStmt)
            }
            
            // calculate predicted probability using Rasch model
            let _predictedP = 1.0 / (1.0 + exp(-(_currentTheta - _difficulty)))
            
            // calculate signed error: actual - predicted
            let _actual = (_move.isCorrect ?? false) ? 1.0 : 0.0
            let _signedError = _actual - _predictedP
            _signedErrors.append(_signedError)
        }
        
        guard !_signedErrors.isEmpty
        else
        {
            return true
        }
        
        // calculate mean signed error
        let _meanError = _signedErrors.reduce(0, +) / Double(_signedErrors.count)
        
        // update theta using exponential moving average (λ=0.5)
        let _lambda = 0.5
        var _newTheta = _currentTheta * (1 - _lambda) + _meanError * _lambda
        _newTheta = max(-3.0, min(3.0, _newTheta)) // clamp to reasonable range
        
        // update in database
        var _updateStmt: OpaquePointer?
        let _updateSQL = "UPDATE set_progress SET user_theta=? WHERE user_id=? AND set_id=?;"
        
        if sqlite3_prepare_v2(db, _updateSQL, -1, &_updateStmt, nil) == SQLITE_OK
        {
            sqlite3_bind_double(_updateStmt, 1, _newTheta)
            sqlite3_bind_int64(_updateStmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(_updateStmt, 3, sqlite3_int64(setId))
            
            if sqlite3_step(_updateStmt) == SQLITE_DONE
            {
                sqlite3_finalize(_updateStmt)
                #if DEBUG_TTT
                print("[TTT][THETA] Updated user_theta: \(String(format: "%.3f", _currentTheta)) → \(String(format: "%.3f", _newTheta)) (Δ=\(String(format: "%.3f", _newTheta - _currentTheta)))")
                #endif
                return true
            }
            sqlite3_finalize(_updateStmt)
        }
        
        return false
    }
    
    // MARK: - Analytics Queries
    
    // get comprehensive analytics data for TicTacToe sessions
    func getAnalyticsData(userId: Int, setId: Int) -> TTTAnalyticsData?
    {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[TTT][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[TTT][DAO ERROR] Failed to open database")
            return nil
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        
        // Get aggregated stats from sessions
        let statsSQL = """
            SELECT 
                COUNT(*) as total_sessions,
                SUM(total_games) as total_games
            FROM ttt_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        
        var totalSessions: Int = 0
        var totalGames: Int = 0
        
        if sqlite3_prepare_v2(db, statsSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(stmt) == SQLITE_ROW {
                totalSessions = Int(sqlite3_column_int64(stmt, 0))
                totalGames = Int(sqlite3_column_int64(stmt, 1))
            }
            sqlite3_finalize(stmt)
        }
        
        guard totalSessions > 0 else { return nil }
        
        // Get game statistics
        let gamesSQL = """
            SELECT 
                COUNT(*) as total_games,
                SUM(CASE WHEN result='win' THEN 1 ELSE 0 END) as wins,
                SUM(CASE WHEN result='loss' THEN 1 ELSE 0 END) as losses,
                SUM(CASE WHEN result='draw' THEN 1 ELSE 0 END) as draws,
                AVG(human_accuracy) as avg_accuracy,
                AVG(avg_q_time) as avg_question_time,
                AVG(moves_total) as avg_moves,
                AVG(ai_depth) as avg_ai_depth,
                AVG(remediation_count) as avg_remediation
            FROM ttt_games 
            WHERE session_id IN (
                SELECT id FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            );
        """
        
        var wins: Int = 0
        var losses: Int = 0
        var draws: Int = 0
        var avgAccuracy: Double = 0.0
        var avgQuestionTime: Double = 0.0
        var avgMoves: Double = 0.0
        var avgAIDepth: Double = 0.0
        var avgRemediation: Double = 0.0
        
        if sqlite3_prepare_v2(db, gamesSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(stmt) == SQLITE_ROW {
                wins = Int(sqlite3_column_int64(stmt, 1))
                losses = Int(sqlite3_column_int64(stmt, 2))
                draws = Int(sqlite3_column_int64(stmt, 3))
                avgAccuracy = sqlite3_column_double(stmt, 4)
                avgQuestionTime = sqlite3_column_double(stmt, 5)
                avgMoves = sqlite3_column_double(stmt, 6)
                avgAIDepth = sqlite3_column_double(stmt, 7)
                avgRemediation = sqlite3_column_double(stmt, 8)
            }
            sqlite3_finalize(stmt)
        }
        
        // Get recent sessions
        let recentSessionsSQL = """
            SELECT 
                s.id,
                s.total_games,
                s.started_at,
                s.ended_at,
                s.last_ai_depth,
                s.last_ai_tau
            FROM ttt_sessions s
            WHERE s.user_id=? AND s.set_id=? AND s.ended_at IS NOT NULL
            ORDER BY s.started_at DESC
            LIMIT 10;
        """
        
        var recentSessions: [TTTSessionSummary] = []
        
        if sqlite3_prepare_v2(db, recentSessionsSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            
            while sqlite3_step(stmt) == SQLITE_ROW {
                let sessionId = sqlite3_column_int64(stmt, 0)
                let games = Int(sqlite3_column_int64(stmt, 1))
                
                var startDate = Date()
                if let startStr = sqlite3_column_text(stmt, 2) {
                    let startString = String(cString: startStr)
                    if let date = ISO8601DateFormatter().date(from: startString) {
                        startDate = date
                    }
                }
                
                var endDate: Date?
                if let endStr = sqlite3_column_text(stmt, 3) {
                    let endString = String(cString: endStr)
                    endDate = ISO8601DateFormatter().date(from: endString)
                }
                
                var duration: TimeInterval?
                if let end = endDate {
                    duration = end.timeIntervalSince(startDate)
                }
                
                let aiDepth = sqlite3_column_int64(stmt, 4) > 0 ? Int(sqlite3_column_int64(stmt, 4)) : nil
                let aiTau = sqlite3_column_double(stmt, 5)
                
                recentSessions.append(TTTSessionSummary(
                    sessionId: sessionId,
                    totalGames: games,
                    sessionDate: startDate,
                    duration: duration,
                    aiDepth: aiDepth,
                    aiTau: aiTau > 0 ? aiTau : nil
                ))
            }
            sqlite3_finalize(stmt)
        }
        
        return TTTAnalyticsData(
            totalSessions: totalSessions,
            totalGames: totalGames,
            wins: wins,
            losses: losses,
            draws: draws,
            averageAccuracy: avgAccuracy,
            averageQuestionTime: avgQuestionTime,
            averageMoves: avgMoves,
            averageAIDepth: avgAIDepth,
            averageRemediation: avgRemediation,
            recentSessions: recentSessions
        )
    }
    
    // get all sessions for a user and set
    func getAllSessions(userId: Int, setId: Int) -> [TTTSessionSummary]
    {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[TTT][DAO ERROR] Database ensure failed: \(error)")
            return []
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[TTT][DAO ERROR] Failed to open database")
            return []
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        var sessions: [TTTSessionSummary] = []
        
        let sessionsSQL = """
            SELECT 
                id,
                total_games,
                started_at,
                ended_at,
                last_ai_depth,
                last_ai_tau
            FROM ttt_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """
        
        if sqlite3_prepare_v2(db, sessionsSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            
            while sqlite3_step(stmt) == SQLITE_ROW {
                let sessionId = sqlite3_column_int64(stmt, 0)
                let totalGames = Int(sqlite3_column_int64(stmt, 1))
                
                var startDate = Date()
                if let startStr = sqlite3_column_text(stmt, 2) {
                    let startString = String(cString: startStr)
                    if let date = ISO8601DateFormatter().date(from: startString) {
                        startDate = date
                    }
                }
                
                var duration: TimeInterval?
                if let endStr = sqlite3_column_text(stmt, 3) {
                    let endString = String(cString: endStr)
                    if let date = ISO8601DateFormatter().date(from: endString) {
                        duration = date.timeIntervalSince(startDate)
                    }
                }
                
                let aiDepth = sqlite3_column_int64(stmt, 4) > 0 ? Int(sqlite3_column_int64(stmt, 4)) : nil
                let aiTau = sqlite3_column_double(stmt, 5)
                
                sessions.append(TTTSessionSummary(
                    sessionId: sessionId,
                    totalGames: totalGames,
                    sessionDate: startDate,
                    duration: duration,
                    aiDepth: aiDepth,
                    aiTau: aiTau > 0 ? aiTau : nil
                ))
            }
            sqlite3_finalize(stmt)
        }
        
        return sessions
    }
    
    // get detailed information for a specific session
    func getSessionDetail(sessionId: Int64) -> TTTSessionDetail?
    {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[TTT][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[TTT][DAO ERROR] Failed to open database")
            return nil
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var stmt: OpaquePointer?
        
        // Get session info
        let sessionSQL = """
            SELECT 
                total_games,
                started_at,
                ended_at,
                last_ai_depth,
                last_ai_tau
            FROM ttt_sessions 
            WHERE id=?;
        """
        
        var totalGames: Int = 0
        var startDate = Date()
        var endDate: Date?
        var duration: TimeInterval?
        var aiDepth: Int?
        var aiTau: Double?
        
        if sqlite3_prepare_v2(db, sessionSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sessionId)
            
            if sqlite3_step(stmt) == SQLITE_ROW {
                totalGames = Int(sqlite3_column_int64(stmt, 0))
                
                if let startStr = sqlite3_column_text(stmt, 1) {
                    let startString = String(cString: startStr)
                    if let date = ISO8601DateFormatter().date(from: startString) {
                        startDate = date
                    }
                }
                
                if let endStr = sqlite3_column_text(stmt, 2) {
                    let endString = String(cString: endStr)
                    if let date = ISO8601DateFormatter().date(from: endString) {
                        endDate = date
                        duration = date.timeIntervalSince(startDate)
                    }
                }
                
                let depth = sqlite3_column_int64(stmt, 3)
                aiDepth = depth > 0 ? Int(depth) : nil
                let tau = sqlite3_column_double(stmt, 4)
                aiTau = tau > 0 ? tau : nil
            }
            sqlite3_finalize(stmt)
        }
        
        // Get games for this session
        let gamesSQL = """
            SELECT 
                id,
                result,
                ai_depth,
                ai_tau,
                human_accuracy,
                avg_q_time,
                moves_total,
                remediation_count,
                started_at,
                ended_at
            FROM ttt_games 
            WHERE session_id=?
            ORDER BY started_at ASC;
        """
        
        var games: [TTTGameSummary] = []
        
        if sqlite3_prepare_v2(db, gamesSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sessionId)
            
            while sqlite3_step(stmt) == SQLITE_ROW {
                let gameId = sqlite3_column_int64(stmt, 0)
                let result = String(cString: sqlite3_column_text(stmt, 1))
                let gameAiDepth = Int(sqlite3_column_int64(stmt, 2))
                let gameAiTau = sqlite3_column_double(stmt, 3)
                let humanAccuracy = sqlite3_column_double(stmt, 4)
                let avgQuestionTime = sqlite3_column_double(stmt, 5)
                let movesTotal = Int(sqlite3_column_int64(stmt, 6))
                let remediationCount = Int(sqlite3_column_int64(stmt, 7))
                
                var gameStartDate = Date()
                if let startStr = sqlite3_column_text(stmt, 8) {
                    let startString = String(cString: startStr)
                    if let date = ISO8601DateFormatter().date(from: startString) {
                        gameStartDate = date
                    }
                }
                
                var gameEndDate: Date?
                var gameDuration: TimeInterval?
                if let endStr = sqlite3_column_text(stmt, 9) {
                    let endString = String(cString: endStr)
                    if let date = ISO8601DateFormatter().date(from: endString) {
                        gameEndDate = date
                        gameDuration = date.timeIntervalSince(gameStartDate)
                    }
                }
                
                games.append(TTTGameSummary(
                    gameId: gameId,
                    result: result,
                    aiDepth: gameAiDepth,
                    aiTau: gameAiTau,
                    humanAccuracy: humanAccuracy,
                    avgQuestionTime: avgQuestionTime,
                    movesTotal: movesTotal,
                    remediationCount: remediationCount,
                    startDate: gameStartDate,
                    endDate: gameEndDate,
                    duration: gameDuration
                ))
            }
            sqlite3_finalize(stmt)
        }
        
        return TTTSessionDetail(
            sessionId: sessionId,
            totalGames: totalGames,
            startDate: startDate,
            endDate: endDate,
            duration: duration,
            aiDepth: aiDepth,
            aiTau: aiTau,
            games: games
        )
    }
}

