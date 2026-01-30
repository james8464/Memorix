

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

    private let isoFormatter = ISO8601DateFormatter()

    private func nowISO() -> String
    {
        isoFormatter.string(from: Date())
    }

    private func int64Value(_ v: Binding?) -> Int64
    {
        if let v = v as? Int64 { return v }
        if let v = v as? Int { return Int64(v) }
        return 0
    }

    private func intValue(_ v: Binding?) -> Int
    {
        if let v = v as? Int { return v }
        if let v = v as? Int64 { return Int(v) }
        return 0
    }

    private func doubleValue(_ v: Binding?) -> Double
    {
        if let v = v as? Double { return v }
        if let v = v as? Int64 { return Double(v) }
        if let v = v as? Int { return Double(v) }
        return 0
    }

    // opens the database and turns on foreign keys
    private func openDB() -> Connection?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[TTT] database ensure failed")
            return nil
        }
        guard let db = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            print("[TTT] failed to open database")
            return nil
        }
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        return db
    }

    func startSession(userId: Int, setId: Int) -> Int64?
    {
        guard let db = openDB() else { return nil }
        let selectSQL = """
            SELECT id
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
        """
        var _existingId: Int64? = nil
        let stmt = try? db.prepare(selectSQL, userId, setId)
        if let row = stmt?.makeIterator().next()
        {
            _existingId = int64Value(row[0])
        }
        if let _existingId { return _existingId }
        let nextId = DatabaseManager.nextAvailableId(db: db, table: "ttt_sessions") ?? 1
        let insertSQL = """
            INSERT INTO ttt_sessions (id, user_id, set_id, started_at, total_games)
            VALUES (?, ?, ?, ?, 0);
        """
        let now = nowISO()
        do
        {
            try db.run(insertSQL, nextId, userId, setId, now)
            return nextId
        }
        catch
        {
            print("[TTT][DAO ERROR] Failed to create session")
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
    
    func deleteEmptySessionWithConnection(db: Connection?, userId: Int, setId: Int) -> Bool
    {
        guard let _db = db else { return false }
        let _sqlSelect = """
            SELECT id, total_games
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
        """
        var _sessionId: Int64 = 0
        var _totalGames: Int64 = 0
        let _stmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            _sessionId = int64Value(_row[0])
            _totalGames = int64Value(_row[1])
        }
        if _sessionId != 0 && _totalGames == 0
        {
            let _sqlDelete = """
                DELETE FROM ttt_sessions
                WHERE id=?;
            """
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
    
    func hasSessionWithGames(db: Connection?, userId: Int, setId: Int) -> Bool
    {
        guard let _db = db else { return false }
        let _sqlSelect = """
            SELECT total_games
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
        """
        var _totalGames: Int64 = 0
        let _stmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            _totalGames = int64Value(_row[0])
        }
        return _totalGames > 0
    }
    
    func endActiveSessionWithConnection(db: Connection?, userId: Int, setId: Int) -> Int64?
    {
        guard let _db = db else { return nil }
        let _sqlSelect = """
            SELECT id
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
        """
        var _rowId: Int64 = 0
        if let _row = (try? _db.prepare(_sqlSelect, userId, setId))?.makeIterator().next()
        {
            _rowId = int64Value(_row[0])
        }
        if _rowId == 0
        {
            return nil
        }
        let _sqlUpdate = """
            UPDATE ttt_sessions
            SET ended_at=?
            WHERE id=?;
        """
        let _now = nowISO()
        do
        {
            try _db.run(_sqlUpdate, _now, _rowId)
            return _rowId
        }
        catch
        {
            print("[TTT][DAO ERROR] Failed to update session")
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
        let nowISO = nowISO()
        var _sessionId: Int64 = 0
        var _gameId: Int64 = 0
        do
        {
            try _db.transaction
            {
                // get or create session
                let _selectSessionSQL = """
                    SELECT id
                    FROM ttt_sessions
                    WHERE user_id=? AND set_id=? AND ended_at IS NULL
                    LIMIT 1;
                """
                let _selectStmt = try? _db.prepare(_selectSessionSQL, userId, setId)
                if let _row = _selectStmt?.makeIterator().next()
                {
                    _sessionId = int64Value(_row[0])
                }
                if _sessionId == 0
                {
                    let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ttt_sessions") ?? 1
                    let _insertSessionSQL = """
                        INSERT INTO ttt_sessions (id, user_id, set_id, started_at, total_games)
                        VALUES (?, ?, ?, ?, 0);
                    """
                    try _db.run(_insertSessionSQL, _nextId, userId, setId, nowISO)
                    _sessionId = _nextId
                }
                // update session stats
                let _updateSessionSQL = """
                    UPDATE ttt_sessions
                    SET total_games = total_games + 1, last_ai_depth = ?, last_ai_tau = ?
                    WHERE id = ?;
                """
                try _db.run(_updateSessionSQL, aiDepth, aiTau, _sessionId)
                // insert game record
                let _nextGameId = DatabaseManager.nextAvailableId(db: _db, table: "ttt_games") ?? 1
                let _insertGameSQL = """
                    INSERT INTO ttt_games
                    (id, session_id, started_at, ended_at, result, ai_depth, ai_tau, human_accuracy, avg_q_time, moves_total, remediation_count)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """
                try _db.run(_insertGameSQL, _nextGameId, _sessionId, nowISO, nowISO, result, aiDepth, aiTau, gameStats.humanAccuracy, gameStats.avgQuestionTime, gameStats.totalMoves, gameStats.remediationRequiredCount)
                _gameId = _nextGameId
                // update flashcard progress for each answered question
                let _scheduler = SM2Scheduler()
                for _move in moves
                {
                    guard let _flashcardId = _move.flashcardId,
                          let _isCorrect = _move.isCorrect else
                    {
                        continue
                    }
                    let _evaluation: Evaluation
                    if _isCorrect
                    {
                        _evaluation = Evaluation(score: .good)
                    }
                    else
                    {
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
                // update set progress aggregates
                var _setAvgDifficulty: Double = 0.0
                var _dueToday: Int64 = 0
                var _flashcardIds: [Int64] = []
                let _getFlashcardIdsSQL = """
                    SELECT id
                    FROM flashcards
                    WHERE set_id=?;
                """
                if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId)
                {
                    for _row in _stmt
                    {
                        _flashcardIds.append(int64Value(_row[0]))
                    }
                }
                else
                {
                    throw TTTPersistenceError.databaseError("Failed to get flashcard IDs")
                }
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
                        LIMIT 1;
                    """
                    let _progressStmt = try? _db.prepare(_getProgressSQL, userId, _flashcardId)
                    if let _row = _progressStmt?.makeIterator().next()
                    {
                        let _attempts = int64Value(_row[0])
                        let _correct = int64Value(_row[1])
                        let _difficulty = doubleValue(_row[2])
                        _totalSum += _attempts
                        _correctSum += _correct
                        if _difficulty > 0.0
                        {
                            _difficultySum += _difficulty
                            _difficultyCount += 1
                        }
                    }
                }
                if _difficultyCount > 0
                {
                    _setAvgDifficulty = _difficultySum / Double(_difficultyCount)
                }
                else
                {
                    _setAvgDifficulty = 0.0
                }
                for _flashcardId in _flashcardIds
                {
                    let _getDueSQL = """
                        SELECT next_due_at
                        FROM flashcard_progress
                        WHERE user_id=? AND flashcard_id=?
                        LIMIT 1;
                    """
                    let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
                    if let _row = _dueStmt?.makeIterator().next()
                    {
                        if let _dueAt = _row[0] as? String
                        {
                            if _dueAt <= nowISO
                            {
                                _dueToday += 1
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
                let _checkExistsSQL = """
                    SELECT id
                    FROM set_progress
                    WHERE user_id=? AND set_id=?
                    LIMIT 1;
                """
                let _checkStmt = try? _db.prepare(_checkExistsSQL, userId, setId)
                let _setProgressExists = (_checkStmt?.makeIterator().next() != nil)
                if _setProgressExists
                {
                    let _updateSQL = """
                        UPDATE set_progress
                        SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                        WHERE user_id=? AND set_id=?;
                    """
                    try _db.run(_updateSQL, nowISO, _totalSum, _correctSum, _setAvgDifficulty, _dueToday, userId, setId)
                }
                else
                {
                    let _insertSQL = """
                        INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                        VALUES (?,?,?,?,?,?,?);
                    """
                    try _db.run(_insertSQL, userId, setId, nowISO, _totalSum, _correctSum, _setAvgDifficulty, _dueToday)
                }
                // update user theta based on game performance
                if !moves.isEmpty
                {
                    let _ = updateUserThetaFromGame(db: _db, userId: userId, setId: setId, moves: moves)
                }
            }
            return .success((sessionId: _sessionId, gameId: _gameId))
        }
        catch let error as TTTPersistenceError
        {
            return .failure(error)
        }
        catch
        {
            return .failure(.databaseError("Failed to save TicTacToe game"))
        }
    }
    
    // MARK: - User Theta Calibration
    
    private func updateUserThetaFromGame(db: Connection, userId: Int, setId: Int, moves: [TTTMove]) -> Bool
    {
        var _currentTheta: Double = 0.0
        let _selectSQL = "SELECT user_theta FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _stmt = try? db.prepare(_selectSQL, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            _currentTheta = doubleValue(_row[0])
        }
        var _signedErrors: [Double] = []
        for _move in moves
        {
            var _difficulty: Double = 2.5 // default for new cards
            let _diffSQL = "SELECT avg_difficulty FROM flashcard_progress WHERE flashcard_id=? LIMIT 1;"
            let _diffStmt = try? db.prepare(_diffSQL, _move.flashcardId ?? 0)
            if let _row = _diffStmt?.makeIterator().next()
            {
                _difficulty = doubleValue(_row[0])
            }
            let _predictedP = 1.0 / (1.0 + exp(-(_currentTheta - _difficulty)))
            let _actual = (_move.isCorrect ?? false) ? 1.0 : 0.0
            let _signedError = _actual - _predictedP
            _signedErrors.append(_signedError)
        }
        guard !_signedErrors.isEmpty
        else
        {
            return true
        }
        let _meanError = _signedErrors.reduce(0, +) / Double(_signedErrors.count)
        let _lambda = 0.5
        var _newTheta = _currentTheta * (1 - _lambda) + _meanError * _lambda
        _newTheta = max(-3.0, min(3.0, _newTheta)) // clamp to reasonable range
        let _updateSQL = "UPDATE set_progress SET user_theta=? WHERE user_id=? AND set_id=?;"
        do
        {
            try db.run(_updateSQL, _newTheta, userId, setId)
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
        let statsSQL = """
            SELECT
                COUNT(*) as total_sessions,
                SUM(total_games) as total_games
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        var _totalSessions: Int = 0
        var _totalGames: Int = 0
        let statsStmt = try? db.prepare(statsSQL, userId, setId)
        if let row = statsStmt?.makeIterator().next()
        {
            if let sessions = row[0] as? Int64
            {
                _totalSessions = Int(sessions)
            }
            else if let sessions = row[0] as? Int
            {
                _totalSessions = sessions
            }
            if let games = row[1] as? Int64
            {
                _totalGames = Int(games)
            }
            else if let games = row[1] as? Int
            {
                _totalGames = games
            }
        }
        guard _totalSessions > 0 else { return nil }
        var _sessionIds: [Int64] = []
        let getSessionsSQL = """
            SELECT id
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        if let stmt = try? db.prepare(getSessionsSQL, userId, setId)
        {
            for row in stmt
            {
                if let id = row[0] as? Int64
                {
                    _sessionIds.append(id)
                }
                else if let id = row[0] as? Int
                {
                    _sessionIds.append(Int64(id))
                }
            }
        }
        var _wins: Int = 0
        var _losses: Int = 0
        var _draws: Int = 0
        var _accuracySum: Double = 0.0
        var _questionTimeSum: Double = 0.0
        var _movesSum: Double = 0.0
        var _aiDepthSum: Double = 0.0
        var _remediationSum: Double = 0.0
        var _gameCount: Int = 0
        for sessionId in _sessionIds
        {
            let getGamesSQL = """
                SELECT result, human_accuracy, avg_q_time, moves_total, ai_depth, remediation_count
                FROM ttt_games
                WHERE session_id=?;
            """
            if let stmt = try? db.prepare(getGamesSQL, sessionId)
            {
                for row in stmt
                {
                    if let result = row[0] as? String
                    {
                        if result == "win"
                        {
                            _wins += 1
                        }
                        else if result == "loss"
                        {
                            _losses += 1
                        }
                        else if result == "draw"
                        {
                            _draws += 1
                        }
                    }
                    var _accuracy: Double = 0.0
                    if let acc = row[1] as? Double
                    {
                        _accuracy = acc
                    }
                    else if let acc = row[1] as? Int64
                    {
                        _accuracy = Double(acc)
                    }
                    else if let acc = row[1] as? Int
                    {
                        _accuracy = Double(acc)
                    }
                    _accuracySum += _accuracy
                    var _qTime: Double = 0.0
                    if let qt = row[2] as? Double
                    {
                        _qTime = qt
                    }
                    else if let qt = row[2] as? Int64
                    {
                        _qTime = Double(qt)
                    }
                    else if let qt = row[2] as? Int
                    {
                        _qTime = Double(qt)
                    }
                    _questionTimeSum += _qTime
                    var _moves: Double = 0.0
                    if let m = row[3] as? Int64
                    {
                        _moves = Double(m)
                    }
                    else if let m = row[3] as? Int
                    {
                        _moves = Double(m)
                    }
                    else if let m = row[3] as? Double
                    {
                        _moves = m
                    }
                    _movesSum += _moves
                    var _aiDepth: Double = 0.0
                    if let d = row[4] as? Int64
                    {
                        _aiDepth = Double(d)
                    }
                    else if let d = row[4] as? Int
                    {
                        _aiDepth = Double(d)
                    }
                    else if let d = row[4] as? Double
                    {
                        _aiDepth = d
                    }
                    _aiDepthSum += _aiDepth
                    var _remediation: Double = 0.0
                    if let r = row[5] as? Int64
                    {
                        _remediation = Double(r)
                    }
                    else if let r = row[5] as? Int
                    {
                        _remediation = Double(r)
                    }
                    else if let r = row[5] as? Double
                    {
                        _remediation = r
                    }
                    _remediationSum += _remediation
                    _gameCount += 1
                }
            }
        }
        let avgAccuracy = _gameCount > 0 ? _accuracySum / Double(_gameCount) : 0.0
        let avgQuestionTime = _gameCount > 0 ? _questionTimeSum / Double(_gameCount) : 0.0
        let avgMoves = _gameCount > 0 ? _movesSum / Double(_gameCount) : 0.0
        let avgAIDepth = _gameCount > 0 ? _aiDepthSum / Double(_gameCount) : 0.0
        let avgRemediation = _gameCount > 0 ? _remediationSum / Double(_gameCount) : 0.0
        let recentSessionsSQL = """
            SELECT
                s.id,
                s.total_games,
                s.started_at,
                s.ended_at,
                s.last_ai_depth,
                s.last_ai_tau,
                AVG(g.human_accuracy)
            FROM ttt_sessions s
            LEFT JOIN ttt_games g ON g.session_id = s.id
            WHERE s.user_id=? AND s.set_id=? AND s.ended_at IS NOT NULL
            GROUP BY s.id
            ORDER BY s.started_at DESC
            LIMIT 10;
        """
        var _recentSessions: [TTTSessionSummary] = []
        if let stmt = try? db.prepare(recentSessionsSQL, userId, setId)
        {
            for row in stmt
            {
                var _sessionId: Int64 = 0
                if let id = row[0] as? Int64
                {
                    _sessionId = id
                }
                else if let id = row[0] as? Int
                {
                    _sessionId = Int64(id)
                }
                var _games = 0
                if let g = row[1] as? Int64
                {
                    _games = Int(g)
                }
                else if let g = row[1] as? Int
                {
                    _games = g
                }
                var _startDate = Date()
                if let startStr = row[2] as? String
                {
                    if let date = ISO8601DateFormatter().date(from: startStr)
                    {
                        _startDate = date
                    }
                }
                var _endDate: Date?
                if let endStr = row[3] as? String
                {
                    _endDate = ISO8601DateFormatter().date(from: endStr)
                }
                var _duration: TimeInterval?
                if let end = _endDate
                {
                    _duration = end.timeIntervalSince(_startDate)
                }
                var _aiDepth: Int? = nil
                if let depth = row[4] as? Int64, depth > 0
                {
                    _aiDepth = Int(depth)
                }
                else if let depth = row[4] as? Int, depth > 0
                {
                    _aiDepth = depth
                }
                var _aiTau: Double? = nil
                if let tau = row[5] as? Double, tau > 0
                {
                    _aiTau = tau
                }
                else if let tau = row[5] as? Int64, tau > 0
                {
                    _aiTau = Double(tau)
                }
                else if let tau = row[5] as? Int, tau > 0
                {
                    _aiTau = Double(tau)
                }
                var _avgAccuracy: Double = 0.0
                if let acc = row[6] as? Double
                {
                    _avgAccuracy = acc
                }
                else if let acc = row[6] as? Int64
                {
                    _avgAccuracy = Double(acc)
                }
                else if let acc = row[6] as? Int
                {
                    _avgAccuracy = Double(acc)
                }
                _recentSessions.append(TTTSessionSummary(
                    sessionId: _sessionId,
                    totalGames: _games,
                    sessionDate: _startDate,
                    duration: _duration,
                    aiDepth: _aiDepth,
                    aiTau: _aiTau,
                    averageAccuracy: _avgAccuracy
                ))
            }
        }
        return TTTAnalyticsData(
            totalSessions: _totalSessions,
            totalGames: _totalGames,
            wins: _wins,
            losses: _losses,
            draws: _draws,
            averageAccuracy: avgAccuracy,
            averageQuestionTime: avgQuestionTime,
            averageMoves: avgMoves,
            averageAIDepth: avgAIDepth,
            averageRemediation: avgRemediation,
            recentSessions: _recentSessions
        )
    }
    
    func getAllSessions(userId: Int, setId: Int) -> [TTTSessionSummary]
    {
        guard let db = openDB() else { return [] }
        var _sessions: [TTTSessionSummary] = []
        
        let sessionsSQL = """
            SELECT 
                s.id,
                s.total_games,
                s.started_at,
                s.ended_at,
                s.last_ai_depth,
                s.last_ai_tau,
                AVG(g.human_accuracy)
            FROM ttt_sessions s
            LEFT JOIN ttt_games g ON g.session_id = s.id
            WHERE s.user_id=? AND s.set_id=? AND s.ended_at IS NOT NULL
            GROUP BY s.id
            ORDER BY s.started_at DESC;
        """
        
        if let stmt = try? db.prepare(sessionsSQL, userId, setId) {
            for row in stmt {
                var _sessionId: Int64 = 0
                if let id = row[0] as? Int64 {
                    _sessionId = id
                } else if let id = row[0] as? Int {
                    _sessionId = Int64(id)
                }
                
                var _totalGames = 0
                if let games = row[1] as? Int64 {
                    _totalGames = Int(games)
                } else if let games = row[1] as? Int {
                    _totalGames = games
                }
                
                var _startDate = Date()
                if let startStr = row[2] as? String {
                    if let date = ISO8601DateFormatter().date(from: startStr) {
                        _startDate = date
                    }
                }
                
                var _duration: TimeInterval?
                if let endStr = row[3] as? String {
                    if let date = ISO8601DateFormatter().date(from: endStr) {
                        _duration = date.timeIntervalSince(_startDate)
                    }
                }
                
                var _aiDepth: Int? = nil
                if let depth = row[4] as? Int64, depth > 0 {
                    _aiDepth = Int(depth)
                } else if let depth = row[4] as? Int, depth > 0 {
                    _aiDepth = depth
                }
                
                var _aiTau: Double? = nil
                if let tau = row[5] as? Double, tau > 0 {
                    _aiTau = tau
                } else if let tau = row[5] as? Int64, tau > 0 {
                    _aiTau = Double(tau)
                } else if let tau = row[5] as? Int, tau > 0 {
                    _aiTau = Double(tau)
                }
                
                var _avgAccuracy: Double = 0.0
                if let acc = row[6] as? Double
                {
                    _avgAccuracy = acc
                }
                else if let acc = row[6] as? Int64
                {
                    _avgAccuracy = Double(acc)
                }
                else if let acc = row[6] as? Int
                {
                    _avgAccuracy = Double(acc)
                }

                _sessions.append(TTTSessionSummary(
                    sessionId: _sessionId,
                    totalGames: _totalGames,
                    sessionDate: _startDate,
                    duration: _duration,
                    aiDepth: _aiDepth,
                    aiTau: _aiTau,
                    averageAccuracy: _avgAccuracy
                ))
            }
        }
        
        return _sessions
    }
    
    func getSessionDetail(sessionId: Int64) -> TTTSessionDetail?
    {
        guard let db = openDB() else { return nil }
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
        
        var _totalGames: Int = 0
        var _startDate = Date()
        var _endDate: Date?
        var _duration: TimeInterval?
        var _aiDepth: Int?
        var _aiTau: Double?
        
        let sessionStmt = try? db.prepare(sessionSQL, sessionId)
        if let row = sessionStmt?.makeIterator().next() {
            if let games = row[0] as? Int64 {
                _totalGames = Int(games)
            } else if let games = row[0] as? Int {
                _totalGames = games
            }
            
            if let startStr = row[1] as? String {
                if let date = ISO8601DateFormatter().date(from: startStr) {
                    _startDate = date
                }
            }
            
            if let endStr = row[2] as? String {
                if let date = ISO8601DateFormatter().date(from: endStr) {
                    _endDate = date
                    _duration = date.timeIntervalSince(_startDate)
                }
            }
            
            if let depth = row[3] as? Int64, depth > 0 {
                _aiDepth = Int(depth)
            } else if let depth = row[3] as? Int, depth > 0 {
                _aiDepth = depth
            }
            
            if let tau = row[4] as? Double, tau > 0 {
                _aiTau = tau
            } else if let tau = row[4] as? Int64, tau > 0 {
                _aiTau = Double(tau)
            } else if let tau = row[4] as? Int, tau > 0 {
                _aiTau = Double(tau)
            }
        }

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
        
        var _games: [TTTGameSummary] = []
        
        if let stmt = try? db.prepare(gamesSQL, sessionId) {
            for row in stmt {
                var _gameId: Int64 = 0
                if let id = row[0] as? Int64 {
                    _gameId = id
                } else if let id = row[0] as? Int {
                    _gameId = Int64(id)
                }
                
                var _result = ""
                if let r = row[1] as? String {
                    _result = r
                }
                
                var _gameAiDepth = 0
                if let d = row[2] as? Int64 {
                    _gameAiDepth = Int(d)
                } else if let d = row[2] as? Int {
                    _gameAiDepth = d
                }
                
                var _gameAiTau: Double = 0.0
                if let t = row[3] as? Double {
                    _gameAiTau = t
                } else if let t = row[3] as? Int64 {
                    _gameAiTau = Double(t)
                } else if let t = row[3] as? Int {
                    _gameAiTau = Double(t)
                }
                
                var _humanAccuracy: Double = 0.0
                if let acc = row[4] as? Double {
                    _humanAccuracy = acc
                } else if let acc = row[4] as? Int64 {
                    _humanAccuracy = Double(acc)
                } else if let acc = row[4] as? Int {
                    _humanAccuracy = Double(acc)
                }
                
                var _avgQuestionTime: Double = 0.0
                if let qt = row[5] as? Double {
                    _avgQuestionTime = qt
                } else if let qt = row[5] as? Int64 {
                    _avgQuestionTime = Double(qt)
                } else if let qt = row[5] as? Int {
                    _avgQuestionTime = Double(qt)
                }
                
                var _movesTotal = 0
                if let m = row[6] as? Int64 {
                    _movesTotal = Int(m)
                } else if let m = row[6] as? Int {
                    _movesTotal = m
                }
                
                var _remediationCount = 0
                if let r = row[7] as? Int64 {
                    _remediationCount = Int(r)
                } else if let r = row[7] as? Int {
                    _remediationCount = r
                }
                
                var _gameStartDate = Date()
                if let startStr = row[8] as? String {
                    if let date = ISO8601DateFormatter().date(from: startStr) {
                        _gameStartDate = date
                    }
                }
                
                var _gameEndDate: Date?
                var _gameDuration: TimeInterval?
                if let endStr = row[9] as? String {
                    if let date = ISO8601DateFormatter().date(from: endStr) {
                        _gameEndDate = date
                        _gameDuration = date.timeIntervalSince(_gameStartDate)
                    }
                }
                
                _games.append(TTTGameSummary(
                    gameId: _gameId,
                    result: _result,
                    aiDepth: _gameAiDepth,
                    aiTau: _gameAiTau,
                    humanAccuracy: _humanAccuracy,
                    avgQuestionTime: _avgQuestionTime,
                    movesTotal: _movesTotal,
                    remediationCount: _remediationCount,
                    startDate: _gameStartDate,
                    endDate: _gameEndDate,
                    duration: _gameDuration
                ))
            }
        }
        
        return TTTSessionDetail(
            sessionId: sessionId,
            totalGames: _totalGames,
            startDate: _startDate,
            endDate: _endDate,
            duration: _duration,
            aiDepth: _aiDepth,
            aiTau: _aiTau,
            games: _games
        )
    }
}
