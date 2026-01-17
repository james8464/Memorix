

import Foundation
import SQLite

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

    // Helper to open the database, enable foreign keys, and ensure schema exists
    private func openDB() -> Connection? {
        // Ensure the database + schema exist
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch {
            print("[TTT][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else {
            print("[TTT][DAO ERROR] Failed to open database")
            return nil
        }
        // Enable foreign keys for this connection
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        return db
    }

    func startSession(userId: Int, setId: Int) -> Int64? {
        guard let db = openDB() else { return nil }
        let selectSQL = "SELECT id FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var existingId: Int64? = nil
        let stmt = try? db.prepare(selectSQL, userId, setId)
        if let row = stmt?.makeIterator().next() {
            if let id = row[0] as? Int64 {
                existingId = id
            } else if let id = row[0] as? Int {
                existingId = Int64(id)
            }
        }
        if let existingId { return existingId }
        let nextId = DatabaseManager.nextAvailableId(db: db, table: "ttt_sessions") ?? 1
        let insertSQL = "INSERT INTO ttt_sessions (id, user_id, set_id, started_at, total_games) VALUES (?, ?, ?, ?, 0);"
        let now = ISO8601DateFormatter().string(from: Date())
        do {
            try db.run(insertSQL, nextId, userId, setId, now)
            #if DEBUG_TTT
            print("[TTT][DAO] Created new session: \(nextId)")
            #endif
            return nextId
        } catch {
            print("[TTT][DAO ERROR] Failed to create session: \(error.localizedDescription)")
            return nil
        }
    }
    
    func endSession(userId: Int, setId: Int) {
        DatabaseManager.databaseQueue.async
        {
            guard let _db = self.openDB() else { return }
            _ = self.endActiveSessionWithConnection(db: _db, userId: userId, setId: setId)
        }
    }
    
    // SQLite.swift: Converted to use Connection? and db.prepare()/db.run()
    // checks if session exists and has no games, then deletes it if so
    // returns true if session was deleted, false if session doesn't exist or has games
    func deleteEmptySessionWithConnection(db: Connection?, userId: Int, setId: Int) -> Bool
    {
        guard let _db = db else { return false }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _sqlSelect = "SELECT id, total_games FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _sessionId: Int64 = 0
        var _totalGames: Int64 = 0
        
        let _stmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _sessionId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _sessionId = Int64(_id)
            }
            
            if let _games = _row[1] as? Int64
            {
                _totalGames = _games
            }
            else if let _games = _row[1] as? Int
            {
                _totalGames = Int64(_games)
            }
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // only delete if session exists and has no games
        if _sessionId != 0 && _totalGames == 0
        {
            let _sqlDelete = "DELETE FROM ttt_sessions WHERE id=?;"
            do
            {
                try _db.run(_sqlDelete, _sessionId)
                return true
            }
            catch
            {
                return false
            }
        }
        
        return false
    }
    
    // SQLite.swift: Converted to use Connection? and db.prepare()
    // checks if session exists and has games finished
    func hasSessionWithGames(db: Connection?, userId: Int, setId: Int) -> Bool
    {
        guard let _db = db else { return false }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _sqlSelect = "SELECT total_games FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _totalGames: Int64 = 0
        
        let _stmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _games = _row[0] as? Int64
            {
                _totalGames = _games
            }
            else if let _games = _row[0] as? Int
            {
                _totalGames = Int64(_games)
            }
        }
        
        return _totalGames > 0
    }
    
    func endActiveSessionWithConnection(db: Connection?, userId: Int, setId: Int) -> Int64?
    {
        guard let _db = db else { return nil }
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        let _sqlSelect = "SELECT id FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _rowId: Int64 = 0
        if let _row = (try? _db.prepare(_sqlSelect, userId, setId))?.makeIterator().next() {
            if let _id = _row[0] as? Int64 {
                _rowId = _id
            } else if let _id = _row[0] as? Int {
                _rowId = Int64(_id)
            }
        }
        if _rowId == 0 {
            return nil
        }
        let _sqlUpdate = "UPDATE ttt_sessions SET ended_at=? WHERE id=?;"
        let _now = ISO8601DateFormatter().string(from: Date())
        do {
            try _db.run(_sqlUpdate, _now, _rowId)
            return _rowId
        }
        catch {
            let _error = error.localizedDescription
            print("[TTT][DAO ERROR] Failed to update session: \(_error)")
            return nil
        }
    }
    
    // MARK: - Transactional Game Persistence
    
    func persistGame(
        userId: Int,
        setId: Int,
        gameStats: TTTGameStats,
        moves: [TTTMove],
        result: String,
        aiDepth: Int,
        aiTau: Double
    ) -> Swift.Result<(sessionId: Int64, gameId: Int64), TTTPersistenceError>
    {
        guard let _db = openDB() else {
            return .failure(.databaseError("Failed to open database"))
        }
        let nowISO = ISO8601DateFormatter().string(from: Date())
        var _sessionId: Int64 = 0
        var _gameId: Int64 = 0
        do {
            try _db.transaction {
                // 1. get or create session
                let _selectSessionSQL = "SELECT id FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
                let _selectStmt = try? _db.prepare(_selectSessionSQL, userId, setId)
                if let _row = _selectStmt?.makeIterator().next() {
                    if let _id = _row[0] as? Int64 {
                        _sessionId = _id
                    } else if let _id = _row[0] as? Int {
                        _sessionId = Int64(_id)
                    }
                } else {
                    if _selectStmt == nil {
                        throw TTTPersistenceError.databaseError("Failed to query session")
                    }
                }
                if _sessionId == 0 {
                    let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ttt_sessions") ?? 1
                    let _insertSessionSQL = "INSERT INTO ttt_sessions (id, user_id, set_id, started_at, total_games) VALUES (?, ?, ?, ?, 0);"
                    try _db.run(_insertSessionSQL, _nextId, userId, setId, nowISO)
                    _sessionId = _nextId
                }
                // 2. update session stats
                let _updateSessionSQL = """
                    UPDATE ttt_sessions
                    SET total_games = total_games + 1, last_ai_depth = ?, last_ai_tau = ?
                    WHERE id = ?;
                """
                try _db.run(_updateSessionSQL, aiDepth, aiTau, _sessionId)
                // 3. insert game record
                let _nextGameId = DatabaseManager.nextAvailableId(db: _db, table: "ttt_games") ?? 1
                let _insertGameSQL = """
                    INSERT INTO ttt_games
                    (id, session_id, started_at, ended_at, result, ai_depth, ai_tau, human_accuracy, avg_q_time, moves_total, remediation_count)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """
                try _db.run(_insertGameSQL, _nextGameId, _sessionId, nowISO, nowISO, result, aiDepth, aiTau, gameStats.humanAccuracy, gameStats.avgQuestionTime, gameStats.totalMoves, gameStats.remediationRequiredCount)
                _gameId = _nextGameId
                // 4. update flashcard progress using SM2Scheduler for each answered question
                let _scheduler = SM2Scheduler()
                for _move in moves {
                    guard let _flashcardId = _move.flashcardId,
                          let _isCorrect = _move.isCorrect else {
                        continue
                    }
                    let _evaluation: Evaluation
                    if _isCorrect {
                        _evaluation = Evaluation(score: .good)
                    } else {
                        _evaluation = Evaluation(score: .blackout)
                    }
                    _scheduler.updateProgressWithConnection(
                        db: _db,
                        for: _flashcardId,
                        userId: userId,
                        evaluation: _evaluation,
                        skipSetProgressUpdate: true
                    )
                }
                // 5. update set_progress aggregates
                var _setAvgDifficulty: Double = 0.0
                var _dueToday: Int64 = 0
                var _flashcardIds: [Int64] = []
                let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
                if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId) {
                    for _row in _stmt {
                        if let _id = _row[0] as? Int64 {
                            _flashcardIds.append(_id)
                        } else if let _id = _row[0] as? Int {
                            _flashcardIds.append(Int64(_id))
                        }
                    }
                } else {
                    throw TTTPersistenceError.databaseError("Failed to get flashcard IDs")
                }
                var _totalSum: Int64 = 0
                var _correctSum: Int64 = 0
                var _difficultySum: Double = 0.0
                var _difficultyCount: Int64 = 0
                for _flashcardId in _flashcardIds {
                    let _getProgressSQL = "SELECT total_attempts, correct_attempts, avg_difficulty FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
                    let _progressStmt = try? _db.prepare(_getProgressSQL, userId, _flashcardId)
                    if let _row = _progressStmt?.makeIterator().next() {
                        var _attempts: Int64 = 0
                        if let _a = _row[0] as? Int64 {
                            _attempts = _a
                        } else if let _a = _row[0] as? Int {
                            _attempts = Int64(_a)
                        }
                        var _correct: Int64 = 0
                        if let _c = _row[1] as? Int64 {
                            _correct = _c
                        } else if let _c = _row[1] as? Int {
                            _correct = Int64(_c)
                        }
                        var _difficulty: Double = 0.0
                        if let _d = _row[2] as? Double {
                            _difficulty = _d
                        } else if let _d = _row[2] as? Int64 {
                            _difficulty = Double(_d)
                        } else if let _d = _row[2] as? Int {
                            _difficulty = Double(_d)
                        }
                        _totalSum += _attempts
                        _correctSum += _correct
                        if _difficulty > 0.0 {
                            _difficultySum += _difficulty
                            _difficultyCount += 1
                        }
                    }
                }
                if _difficultyCount > 0 {
                    _setAvgDifficulty = _difficultySum / Double(_difficultyCount)
                } else {
                    _setAvgDifficulty = 0.0
                }
                for _flashcardId in _flashcardIds {
                    let _getDueSQL = "SELECT next_due_at FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
                    let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
                    if let _row = _dueStmt?.makeIterator().next() {
                        if let _dueAt = _row[0] as? String {
                            if _dueAt <= nowISO {
                                _dueToday += 1
                            }
                        } else {
                            _dueToday += 1
                        }
                    } else {
                        _dueToday += 1
                    }
                }
                var _setProgressExists = false
                let _checkExistsSQL = "SELECT id FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
                let _checkStmt = try? _db.prepare(_checkExistsSQL, userId, setId)
                if let _row = _checkStmt?.makeIterator().next() {
                    _setProgressExists = true
                }
                if _setProgressExists {
                    let _updateSQL = "UPDATE set_progress SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=? WHERE user_id=? AND set_id=?;"
                    try _db.run(_updateSQL, nowISO, _totalSum, _correctSum, _setAvgDifficulty, _dueToday, userId, setId)
                } else {
                    let _insertSQL = "INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today) VALUES (?,?,?,?,?,?,?);"
                    try _db.run(_insertSQL, userId, setId, nowISO, _totalSum, _correctSum, _setAvgDifficulty, _dueToday)
                }
                // 6. update user theta based on game performance (optional calibration)
                if !moves.isEmpty {
                    let _ = updateUserThetaFromGame(db: _db, userId: userId, setId: setId, moves: moves)
                }
            }
            #if DEBUG_TTT
            print("[TTT][COMMIT OK] session=\(_sessionId) game=\(_gameId) result=\(result) acc=\(String(format: "%.2f", gameStats.humanAccuracy)) avgT=\(String(format: "%.2f", gameStats.avgQuestionTime)) moves=\(gameStats.totalMoves)")
            #endif
            return .success((sessionId: _sessionId, gameId: _gameId))
        } catch let error as TTTPersistenceError {
            return .failure(error)
        } catch {
            return .failure(.databaseError("Failed to save TicTacToe game: \(error.localizedDescription)"))
        }
    }
    
    // MARK: - User Theta Calibration
    
    // SQLite.swift: Converted to use Connection and db.prepare()/db.run()
    // update user theta based on game performance using Rasch model errors
    // similar to Memory Ladder's approach: exponential moving average on signed errors
    private func updateUserThetaFromGame(db: Connection, userId: Int, setId: Int, moves: [TTTMove]) -> Bool
    {
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get current theta
        var _currentTheta: Double = 0.0
        let _selectSQL = "SELECT user_theta FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        
        let _stmt = try? db.prepare(_selectSQL, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_double)
            if let _theta = _row[0] as? Double
            {
                _currentTheta = _theta
            }
            else if let _theta = _row[0] as? Int64
            {
                _currentTheta = Double(_theta)
            }
            else if let _theta = _row[0] as? Int
            {
                _currentTheta = Double(_theta)
            }
        }
        
        // calculate signed errors for each move
        var _signedErrors: [Double] = []
        
        for _move in moves
        {
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            // get flashcard difficulty
            var _difficulty: Double = 2.5 // default for new cards
            let _diffSQL = "SELECT avg_difficulty FROM flashcard_progress WHERE flashcard_id=? LIMIT 1;"
            
            let _diffStmt = try? db.prepare(_diffSQL, _move.flashcardId ?? 0)
            if let _row = _diffStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_double)
                if let _diff = _row[0] as? Double
                {
                    _difficulty = _diff
                }
                else if let _diff = _row[0] as? Int64
                {
                    _difficulty = Double(_diff)
                }
                else if let _diff = _row[0] as? Int
                {
                    _difficulty = Double(_diff)
                }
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
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // update in database
        let _updateSQL = "UPDATE set_progress SET user_theta=? WHERE user_id=? AND set_id=?;"
        
        do
        {
            try db.run(_updateSQL, _newTheta, userId, setId)
            #if DEBUG_TTT
            print("[TTT][THETA] Updated user_theta: \(String(format: "%.3f", _currentTheta)) → \(String(format: "%.3f", _newTheta)) (Δ=\(String(format: "%.3f", _newTheta - _currentTheta)))")
            #endif
            return true
        }
        catch
        {
            return false
        }
    }
    
    // MARK: - Analytics Queries
    
    func getAnalyticsData(userId: Int, setId: Int) -> TTTAnalyticsData?
    {
        guard let db = openDB() else { return nil }
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        let statsStmt = try? db.prepare(statsSQL, userId, setId)
        if let row = statsStmt?.makeIterator().next() {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
            if let sessions = row[0] as? Int64 {
                totalSessions = Int(sessions)
            } else if let sessions = row[0] as? Int {
                totalSessions = sessions
            }
            
            if let games = row[1] as? Int64 {
                totalGames = Int(games)
            } else if let games = row[1] as? Int {
                totalGames = games
            }
        }
        
        guard totalSessions > 0 else { return nil }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // Get session IDs first
        var sessionIds: [Int64] = []
        let getSessionsSQL = "SELECT id FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;"
        if let stmt = try? db.prepare(getSessionsSQL, userId, setId) {
            for row in stmt {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let id = row[0] as? Int64 {
                    sessionIds.append(id)
                } else if let id = row[0] as? Int {
                    sessionIds.append(Int64(id))
                }
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // Get game statistics - get all games and calculate in Swift
        var wins: Int = 0
        var losses: Int = 0
        var draws: Int = 0
        var accuracySum: Double = 0.0
        var questionTimeSum: Double = 0.0
        var movesSum: Double = 0.0
        var aiDepthSum: Double = 0.0
        var remediationSum: Double = 0.0
        var gameCount: Int = 0
        
        for sessionId in sessionIds {
            let getGamesSQL = "SELECT result, human_accuracy, avg_q_time, moves_total, ai_depth, remediation_count FROM ttt_games WHERE session_id=?;"
            if let stmt = try? db.prepare(getGamesSQL, sessionId) {
                for row in stmt {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_text/sqlite3_column_double/sqlite3_column_int64)
                    if let result = row[0] as? String {
                        if result == "win" {
                            wins += 1
                        } else if result == "loss" {
                            losses += 1
                        } else if result == "draw" {
                            draws += 1
                        }
                    }
                    
                    var accuracy: Double = 0.0
                    if let acc = row[1] as? Double {
                        accuracy = acc
                    } else if let acc = row[1] as? Int64 {
                        accuracy = Double(acc)
                    } else if let acc = row[1] as? Int {
                        accuracy = Double(acc)
                    }
                    accuracySum += accuracy
                    
                    var qTime: Double = 0.0
                    if let qt = row[2] as? Double {
                        qTime = qt
                    } else if let qt = row[2] as? Int64 {
                        qTime = Double(qt)
                    } else if let qt = row[2] as? Int {
                        qTime = Double(qt)
                    }
                    questionTimeSum += qTime
                    
                    var moves: Double = 0.0
                    if let m = row[3] as? Int64 {
                        moves = Double(m)
                    } else if let m = row[3] as? Int {
                        moves = Double(m)
                    } else if let m = row[3] as? Double {
                        moves = m
                    }
                    movesSum += moves
                    
                    var aiDepth: Double = 0.0
                    if let d = row[4] as? Int64 {
                        aiDepth = Double(d)
                    } else if let d = row[4] as? Int {
                        aiDepth = Double(d)
                    } else if let d = row[4] as? Double {
                        aiDepth = d
                    }
                    aiDepthSum += aiDepth
                    
                    var remediation: Double = 0.0
                    if let r = row[5] as? Int64 {
                        remediation = Double(r)
                    } else if let r = row[5] as? Int {
                        remediation = Double(r)
                    } else if let r = row[5] as? Double {
                        remediation = r
                    }
                    remediationSum += remediation
                    
                    gameCount += 1
                }
            }
        }
        
        let avgAccuracy = gameCount > 0 ? accuracySum / Double(gameCount) : 0.0
        let avgQuestionTime = gameCount > 0 ? questionTimeSum / Double(gameCount) : 0.0
        let avgMoves = gameCount > 0 ? movesSum / Double(gameCount) : 0.0
        let avgAIDepth = gameCount > 0 ? aiDepthSum / Double(gameCount) : 0.0
        let avgRemediation = gameCount > 0 ? remediationSum / Double(gameCount) : 0.0
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        if let stmt = try? db.prepare(recentSessionsSQL, userId, setId) {
            for row in stmt {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text/sqlite3_column_double)
                var sessionId: Int64 = 0
                if let id = row[0] as? Int64 {
                    sessionId = id
                } else if let id = row[0] as? Int {
                    sessionId = Int64(id)
                }
                
                var games = 0
                if let g = row[1] as? Int64 {
                    games = Int(g)
                } else if let g = row[1] as? Int {
                    games = g
                }
                
                var startDate = Date()
                if let startStr = row[2] as? String {
                    if let date = ISO8601DateFormatter().date(from: startStr) {
                        startDate = date
                    }
                }
                
                var endDate: Date?
                if let endStr = row[3] as? String {
                    endDate = ISO8601DateFormatter().date(from: endStr)
                }
                
                var duration: TimeInterval?
                if let end = endDate {
                    duration = end.timeIntervalSince(startDate)
                }
                
                var aiDepth: Int? = nil
                if let depth = row[4] as? Int64, depth > 0 {
                    aiDepth = Int(depth)
                } else if let depth = row[4] as? Int, depth > 0 {
                    aiDepth = depth
                }
                
                var aiTau: Double? = nil
                if let tau = row[5] as? Double, tau > 0 {
                    aiTau = tau
                } else if let tau = row[5] as? Int64, tau > 0 {
                    aiTau = Double(tau)
                } else if let tau = row[5] as? Int, tau > 0 {
                    aiTau = Double(tau)
                }
                
                recentSessions.append(TTTSessionSummary(
                    sessionId: sessionId,
                    totalGames: games,
                    sessionDate: startDate,
                    duration: duration,
                    aiDepth: aiDepth,
                    aiTau: aiTau
                ))
            }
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
    
    func getAllSessions(userId: Int, setId: Int) -> [TTTSessionSummary]
    {
        guard let db = openDB() else { return [] }
        var sessions: [TTTSessionSummary] = []
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        if let stmt = try? db.prepare(sessionsSQL, userId, setId) {
            for row in stmt {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text/sqlite3_column_double)
                var sessionId: Int64 = 0
                if let id = row[0] as? Int64 {
                    sessionId = id
                } else if let id = row[0] as? Int {
                    sessionId = Int64(id)
                }
                
                var totalGames = 0
                if let games = row[1] as? Int64 {
                    totalGames = Int(games)
                } else if let games = row[1] as? Int {
                    totalGames = games
                }
                
                var startDate = Date()
                if let startStr = row[2] as? String {
                    if let date = ISO8601DateFormatter().date(from: startStr) {
                        startDate = date
                    }
                }
                
                var duration: TimeInterval?
                if let endStr = row[3] as? String {
                    if let date = ISO8601DateFormatter().date(from: endStr) {
                        duration = date.timeIntervalSince(startDate)
                    }
                }
                
                var aiDepth: Int? = nil
                if let depth = row[4] as? Int64, depth > 0 {
                    aiDepth = Int(depth)
                } else if let depth = row[4] as? Int, depth > 0 {
                    aiDepth = depth
                }
                
                var aiTau: Double? = nil
                if let tau = row[5] as? Double, tau > 0 {
                    aiTau = tau
                } else if let tau = row[5] as? Int64, tau > 0 {
                    aiTau = Double(tau)
                } else if let tau = row[5] as? Int, tau > 0 {
                    aiTau = Double(tau)
                }
                
                sessions.append(TTTSessionSummary(
                    sessionId: sessionId,
                    totalGames: totalGames,
                    sessionDate: startDate,
                    duration: duration,
                    aiDepth: aiDepth,
                    aiTau: aiTau
                ))
            }
        }
        
        return sessions
    }
    
    func getSessionDetail(sessionId: Int64) -> TTTSessionDetail?
    {
        guard let db = openDB() else { return nil }
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        let sessionStmt = try? db.prepare(sessionSQL, sessionId)
        if let row = sessionStmt?.makeIterator().next() {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text/sqlite3_column_double)
            if let games = row[0] as? Int64 {
                totalGames = Int(games)
            } else if let games = row[0] as? Int {
                totalGames = games
            }
            
            if let startStr = row[1] as? String {
                if let date = ISO8601DateFormatter().date(from: startStr) {
                    startDate = date
                }
            }
            
            if let endStr = row[2] as? String {
                if let date = ISO8601DateFormatter().date(from: endStr) {
                    endDate = date
                    duration = date.timeIntervalSince(startDate)
                }
            }
            
            if let depth = row[3] as? Int64, depth > 0 {
                aiDepth = Int(depth)
            } else if let depth = row[3] as? Int, depth > 0 {
                aiDepth = depth
            }
            
            if let tau = row[4] as? Double, tau > 0 {
                aiTau = tau
            } else if let tau = row[4] as? Int64, tau > 0 {
                aiTau = Double(tau)
            } else if let tau = row[4] as? Int, tau > 0 {
                aiTau = Double(tau)
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        if let stmt = try? db.prepare(gamesSQL, sessionId) {
            for row in stmt {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text/sqlite3_column_double)
                var gameId: Int64 = 0
                if let id = row[0] as? Int64 {
                    gameId = id
                } else if let id = row[0] as? Int {
                    gameId = Int64(id)
                }
                
                var result = ""
                if let r = row[1] as? String {
                    result = r
                }
                
                var gameAiDepth = 0
                if let d = row[2] as? Int64 {
                    gameAiDepth = Int(d)
                } else if let d = row[2] as? Int {
                    gameAiDepth = d
                }
                
                var gameAiTau: Double = 0.0
                if let t = row[3] as? Double {
                    gameAiTau = t
                } else if let t = row[3] as? Int64 {
                    gameAiTau = Double(t)
                } else if let t = row[3] as? Int {
                    gameAiTau = Double(t)
                }
                
                var humanAccuracy: Double = 0.0
                if let acc = row[4] as? Double {
                    humanAccuracy = acc
                } else if let acc = row[4] as? Int64 {
                    humanAccuracy = Double(acc)
                } else if let acc = row[4] as? Int {
                    humanAccuracy = Double(acc)
                }
                
                var avgQuestionTime: Double = 0.0
                if let qt = row[5] as? Double {
                    avgQuestionTime = qt
                } else if let qt = row[5] as? Int64 {
                    avgQuestionTime = Double(qt)
                } else if let qt = row[5] as? Int {
                    avgQuestionTime = Double(qt)
                }
                
                var movesTotal = 0
                if let m = row[6] as? Int64 {
                    movesTotal = Int(m)
                } else if let m = row[6] as? Int {
                    movesTotal = m
                }
                
                var remediationCount = 0
                if let r = row[7] as? Int64 {
                    remediationCount = Int(r)
                } else if let r = row[7] as? Int {
                    remediationCount = r
                }
                
                var gameStartDate = Date()
                if let startStr = row[8] as? String {
                    if let date = ISO8601DateFormatter().date(from: startStr) {
                        gameStartDate = date
                    }
                }
                
                var gameEndDate: Date?
                var gameDuration: TimeInterval?
                if let endStr = row[9] as? String {
                    if let date = ISO8601DateFormatter().date(from: endStr) {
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

