import Foundation
import SQLite

// stores database persistence errors for tic tac toe
enum TTTPersistenceError: Error
{
    case databaseError(String)

    var message: String
    {
        switch self
        {
        case .databaseError(let _message):
            return _message
        }
    }
}

final class TTTSessionDAO //OBJECTIVE GM-5.8, ST-2.3
{
    static let shared = TTTSessionDAO()

    // constructor
    init()
    {
    }

    // keeps date formatting consistent across all queries
    let _isoFormatter: ISO8601DateFormatter = ISO8601DateFormatter()

    // processes now iso
    func nowISO() -> String
    {
        // uses a single formatter instance for consistency
        return _isoFormatter.string(from: Date())
    }


    // reads an integer id from a sqlite binding
    func int64Value(_ binding: Binding?) -> Int64
    {
        if let _value = binding as? Int64
        {
            return _value
        }
        if let _value = binding as? Int
        {
            return Int64(_value)
        }
        return 0
    }


    // reads a normal int from a sqlite binding
    func intValue(_ binding: Binding?) -> Int
    {
        if let _value = binding as? Int
        {
            return _value
        }
        if let _value = binding as? Int64
        {
            return Int(_value)
        }
        return 0
    }

    // reads a double from a sqlite binding
    func doubleValue(_ binding: Binding?) -> Double
    {
        if let _value = binding as? Double
        {
            return _value
        }
        if let _value = binding as? Int64
        {
            return Double(_value)
        }
        if let _value = binding as? Int
        {
            return Double(_value)
        }
        return 0
    }


    // opens the database and enables foreign keys
    func openDatabase() -> Connection?
    {
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            print("[TTT] database ensure failed")
            return nil
        }

        let _database: Connection
        do
        {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch
        {
            print("[TTT] failed to open database")
            return nil
        }

        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            let _ = error
        }
        return _database
    }

}

// session helpers


extension TTTSessionDAO
{
    // processes start session
    func startSession(userId: Int, setId: Int) -> Int64?
    {
        guard let _database = openDatabase()
        else
        {
            return nil
        }

        // checks for an existing open session first
        let _selectSQL =
            """
            SELECT id
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        var _existingId: Int64? = nil
        do
        {
            let _statement = try _database.prepare(_selectSQL, userId, setId)
            if let _row = _statement.makeIterator().next()
            {
                _existingId = int64Value(_row[0])
            }
        }
        catch
        {
            _existingId = nil
        }


        if let _value = _existingId
        {
            return _value
        }

        // creates a new session row if needed
        var _nextId: Int64 = 1
        if let _availableId = DatabaseManager.nextAvailableId(database: _database, table: "ttt_sessions")
        {
            _nextId = _availableId
        }

        let _insertSQL =
            """
            INSERT INTO ttt_sessions (id, user_id, set_id, started_at, total_games)
            VALUES (?, ?, ?, ?, 0);
            """

        let _now = nowISO()
        do
        {
            try _database.run(_insertSQL, _nextId, userId, setId, _now)
            return _nextId
        }
        catch
        {
            print("[TTT][DAO ERROR] Failed to create session")
            return nil
        }
    }

    // processes end session
    func endSession(userId: Int, setId: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            guard let _database = self.openDatabase()
            else
            {
                return
            }
            _ = self.endActiveSessionWithConnection(database: _database, userId: userId, setId: setId)
        }
    }

}


// session cleanup helpers

extension TTTSessionDAO
{
    // deletes empty session with connection
    func deleteEmptySessionWithConnection(database: Connection?, userId: Int, setId: Int) -> Bool
    {
        guard let _database = database
        else
        {
            return false
        }
        let _sqlSelect =
            """
            SELECT id, total_games
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        var _sessionId: Int64 = 0
        var _totalGames: Int64 = 0
        do
        {
            let _statement = try _database.prepare(_sqlSelect, userId, setId)
            if let _row = _statement.makeIterator().next()
            {
                _sessionId = int64Value(_row[0])
                _totalGames = int64Value(_row[1])
            }
        }
        catch
        {
            _sessionId = 0
            _totalGames = 0
        }
        if _sessionId != 0 && _totalGames == 0
        {
            let _sqlDelete =
                """
                DELETE FROM ttt_sessions
                WHERE id=?;
                """

            do
            {
                try _database.run(_sqlDelete, _sessionId)
                return true
            }
            catch
            {
                return false
            }
        }
        return false
    }


    // checks whether has session with games
    func hasSessionWithGames(database: Connection?, userId: Int, setId: Int) -> Bool
    {
        guard let _database = database
        else
        {
            return false
        }
        let _sqlSelect =
            """
            SELECT total_games
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        var _totalGames: Int64 = 0
        do
        {
            let _statement = try _database.prepare(_sqlSelect, userId, setId)
            if let _row = _statement.makeIterator().next()
            {
                _totalGames = int64Value(_row[0])
            }
        }
        catch
        {
            _totalGames = 0
        }
        return _totalGames > 0
    }

    // processes end active session with connection
    func endActiveSessionWithConnection(database: Connection?, userId: Int, setId: Int) -> Int64?
    {
        guard let _database = database
        else
        {
            return nil
        }
        let _sqlSelect =
            """
            SELECT id
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        var _rowId: Int64 = 0
        do
        {
            let _statement = try _database.prepare(_sqlSelect, userId, setId)
            if let _row = _statement.makeIterator().next()
            {
                _rowId = int64Value(_row[0])
            }
        }
        catch
        {
            _rowId = 0
        }
        if _rowId == 0
        {
            return nil
        }
        let _sqlUpdate =
            """
            UPDATE ttt_sessions
            SET ended_at=?
            WHERE id=?;
            """

        let _now = nowISO()
        do
        {
            try _database.run(_sqlUpdate, _now, _rowId)
            return _rowId
        }
        catch
        {
            print("[TTT][DAO ERROR] Failed to update session")
            return nil
        }
    }


    // saves a game and its moves in one database transaction
}

// game persistence helpers


extension TTTSessionDAO
{
    // saves one finished game and linked progress updates
    func persistGame(userId: Int, setId: Int, gameStats: TTTGameStats, moves: [TTTMove], result: String, aiDepth: Int, aiTau: Double) -> Swift.Result<(sessionId: Int64, gameId: Int64), TTTPersistenceError>
    {
        // open the database connection
        guard let _database = openDatabase()
        else
        {
            return .failure(.databaseError("Database unavailable"))
        }
        // capture the current time for this game
        let _nowIso = nowISO()
        var _sessionId: Int64 = 0
        var _gameId: Int64 = 0
        do
        {
            try _database.transaction
            {
                // get or create an open session
                let _selectSessionSQL =
                    """
                    SELECT id
                    FROM ttt_sessions
                    WHERE user_id=? AND set_id=? AND ended_at IS NULL
                    LIMIT 1;
                    """

                do
                {
                    let _statement = try _database.prepare(_selectSessionSQL, userId, setId)
                    if let _row = _statement.makeIterator().next()
                    {
                        _sessionId = int64Value(_row[0])
                    }
                }
                catch
                {
                    _sessionId = 0
                }

                if _sessionId == 0
                {
                    // creates a new session row when none exists
                    var _nextId: Int64 = 1
                    if let _availableId = DatabaseManager.nextAvailableId(database: _database, table: "ttt_sessions")
                    {
                        _nextId = _availableId
                    }
                    let _insertSessionSQL =
                        """
                        INSERT INTO ttt_sessions (id, user_id, set_id, started_at, total_games)
                        VALUES (?, ?, ?, ?, 0);
                        """

                    try _database.run(_insertSessionSQL, _nextId, userId, setId, _nowIso)
                    _sessionId = _nextId
                }

                // updates the session stats for this game
                let _updateSessionSQL =
                    """
                    UPDATE ttt_sessions
                    SET total_games = total_games + 1, last_ai_depth = ?, last_ai_tau = ?
                    WHERE id = ?;
                    """

                try _database.run(_updateSessionSQL, aiDepth, aiTau, _sessionId)

                // inserts a new game record
                var _nextGameId: Int64 = 1
                if let _availableGameId = DatabaseManager.nextAvailableId(database: _database, table: "ttt_games")
                {
                    _nextGameId = _availableGameId
                }
                let _insertGameSQL =
                    """
                    INSERT INTO ttt_games (id, session_id, started_at, ended_at, result, ai_depth, ai_tau, human_accuracy, avg_q_time, moves_total, remediation_count)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                    """

                try _database.run(_insertGameSQL, _nextGameId, _sessionId, _nowIso, _nowIso, result, aiDepth, aiTau, gameStats.humanAccuracy, gameStats.avgQuestionTime, gameStats.totalMoves, gameStats.remediationRequiredCount)
                _gameId = _nextGameId

                // updates flashcard progress for each answered question
                let _scheduler = SM2Scheduler()
                for _move in moves
                {
                    var _flashcardId: Int = 0
                    if let _id = _move.flashcardId
                    {
                        _flashcardId = _id
                    }
                    else
                    {
                        continue
                    }

                    var _isCorrect: Bool = false
                    if let _value = _move.isCorrect
                    {
                        _isCorrect = _value
                    }
                    else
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

                    _scheduler.updateProgress(database: _database, for: _flashcardId, userId: userId, evaluation: _evaluation, skipSetProgressUpdate: true)
                }

                // updates the statistics for set progress table
                var _setAverageDifficulty: Double = 0.0
                var _dueToday: Int64 = 0
                var _flashcardIds: [Int64] = []
                let _getFlashcardIdsSQL =
                    """
                    SELECT id
                    FROM flashcards
                    WHERE set_id=?;
                    """

                do
                {
                    let _statement = try _database.prepare(_getFlashcardIdsSQL, setId)
                    for _row in _statement
                    {
                        _flashcardIds.append(int64Value(_row[0]))
                    }
                }
                catch
                {
                    throw TTTPersistenceError.databaseError("Failed to get flashcard IDs")
                }
                var _totalSum: Int64 = 0
                var _correctSum: Int64 = 0
                var _difficultySum: Double = 0.0
                var _difficultyCount: Int64 = 0
                for _flashcardId in _flashcardIds
                {
                    let _getProgressSQL =
                        """
                        SELECT total_attempts, correct_attempts, avg_difficulty
                        FROM flashcard_progress
                        WHERE user_id=? AND flashcard_id=?
                        LIMIT 1;
                        """

                    do
                    {
                        let _statement = try _database.prepare(_getProgressSQL, userId, _flashcardId)
                        if let _row = _statement.makeIterator().next()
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
                    catch
                    {
                        let _ = error
                    }
                }
                if _difficultyCount > 0
                {
                    _setAverageDifficulty = _difficultySum / Double(_difficultyCount)
                }
                else
                {
                    _setAverageDifficulty = 0.0
                }
                for _flashcardId in _flashcardIds
                {
                    let _getDueSQL =
                        """
                        SELECT next_due_at
                        FROM flashcard_progress
                        WHERE user_id=? AND flashcard_id=?
                        LIMIT 1;
                        """

                    var _hasProgressRow = false
                    do
                    {
                        let _statement = try _database.prepare(_getDueSQL, userId, _flashcardId)
                        if let _row = _statement.makeIterator().next()
                        {
                            _hasProgressRow = true
                            if let _dueAt = _row[0] as? String
                            {
                                if _dueAt <= _nowIso
                                {
                                    _dueToday += 1
                                }
                            }
                            else
                            {
                                _dueToday += 1
                            }
                        }
                    }
                    catch
                    {
                        _hasProgressRow = false
                    }

                    if !_hasProgressRow
                    {
                        _dueToday += 1
                    }
                }
                let _checkExistsSQL =
                    """
                    SELECT id
                    FROM set_progress
                    WHERE user_id=? AND set_id=?
                    LIMIT 1;
                    """

                var _setProgressExists = false
                do
                {
                    let _statement = try _database.prepare(_checkExistsSQL, userId, setId)
                    if _statement.makeIterator().next() != nil
                    {
                        _setProgressExists = true
                    }
                }
                catch
                {
                    _setProgressExists = false
                }
                if _setProgressExists
                {
                    let _updateSQL =
                        """
                        UPDATE set_progress
                        SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                        WHERE user_id=? AND set_id=?;
                        """

                    try _database.run(_updateSQL, _nowIso, _totalSum, _correctSum, _setAverageDifficulty, _dueToday, userId, setId)
                }
                else
                {
                    let _insertSQL =
                        """
                        INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                        VALUES (?,?,?,?,?,?,?);
                        """

                    try _database.run(_insertSQL, userId, setId, _nowIso, _totalSum, _correctSum, _setAverageDifficulty, _dueToday)
                }

                // updates user theta based on the game performance
                if !moves.isEmpty
                {
                    let _ = updateUserThetaFromGame(database: _database, userId: userId, setId: setId, moves: moves)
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

    // adjusts the user theta value using a simple calibration step
    private func updateUserThetaFromGame(database: Connection, userId: Int, setId: Int, moves: [TTTMove]) -> Bool
    {
        // loads the current theta value from set progress
        var _currentTheta: Double = 0.0
        let _selectSQL: String =
            """
            SELECT user_theta
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """

        do
        {
            let _statement = try database.prepare(_selectSQL, userId, setId)
            if let _row = _statement.makeIterator().next()
            {
                _currentTheta = doubleValue(_row[0])
            }
        }
        catch
        {
            _currentTheta = 0.0
        }

        // stores signed errors from each move
        var _signedErrors: [Double] = []
        for _move in moves
        {
            // uses a default difficulty for missing progress rows
            var _difficulty: Double = 2.5
            let _diffSQL: String =
                """
                SELECT avg_difficulty
                FROM flashcard_progress
                WHERE flashcard_id=?
                LIMIT 1;
                """

            var _flashcardId: Int = 0
            if let _value = _move.flashcardId
            {
                _flashcardId = _value
            }
            do
            {
                let _statement = try database.prepare(_diffSQL, _flashcardId)
                if let _row = _statement.makeIterator().next()
                {
                    _difficulty = doubleValue(_row[0])
                }
            }
            catch
            {
                let _ = error
            }

            // calculates the predicted probability
            let _difference: Double = _currentTheta - _difficulty
            let _denominator: Double = 1.0 + exp(-_difference)
            let _predictedProbability: Double = 1.0 / _denominator

            // converts the move result into a num
            var _actual: Double = 0.0
            if let _value = _move.isCorrect
            {
                if _value == true
                {
                    _actual = 1.0
                }
            }

            // stores the signed error for averaging
            let _signedError: Double = _actual - _predictedProbability
            _signedErrors.append(_signedError)
        }

        if _signedErrors.isEmpty
        {
            return true
        }


        //  the mean signed error
        var _sum: Double = 0.0
        for _errorValue in _signedErrors
        {
            _sum += _errorValue
        }
        let _meanError: Double = _sum / Double(_signedErrors.count)

        // blends the current theta with the error signal
        let _learningRate: Double = 0.5
        var _newTheta: Double = (_currentTheta * (1.0 - _learningRate)) + (_meanError * _learningRate)

        // clamps theta to a sensible range
        if _newTheta < -3.0
        {
            _newTheta = -3.0
        }
        else if _newTheta > 3.0
        {
            _newTheta = 3.0
        }

        // updates the stored theta value
        let _updateSQL: String =
            """
            UPDATE set_progress
            SET user_theta=?
            WHERE user_id=? AND set_id=?;
            """

        do
        {
            try database.run(_updateSQL, _newTheta, userId, setId)
            return true
        }
        catch
        {
            return false
        }
    }


    // loads aggregated analytics for a set
}

// history helpers

extension TTTSessionDAO
{
    // gets all sessions
    func getAllSessions(userId: Int, setId: Int) -> [TTTSessionSummary]
    {
        guard let _database = openDatabase()
        else
        {
            return []
        }

        // loads all session summaries for the set
        let _sessionsSQL: String =
            """
            SELECT s.id, s.total_games, s.started_at, s.ended_at, s.last_ai_depth, s.last_ai_tau, AVG(g.human_accuracy)
            FROM ttt_sessions s
            LEFT JOIN ttt_games g ON g.session_id = s.id
            WHERE s.user_id=? AND s.set_id=? AND s.ended_at IS NOT NULL
            GROUP BY s.id
            ORDER BY s.started_at DESC;
            """

        var _sessions: [TTTSessionSummary] = []
        do
        {
            let _statement = try _database.prepare(_sessionsSQL, userId, setId)
            for _row in _statement
            {
                let _sessionId: Int64 = int64Value(_row[0])
                let _totalGames: Int = intValue(_row[1])

                // parses the date fields
                var _startDate: Date = Date()
                if let _startStr = _row[2] as? String
                {
                    if let _date = _isoFormatter.date(from: _startStr)
                    {
                        _startDate = _date
                    }
                }
                var _endDate: Date? = nil
                if let _endStr = _row[3] as? String
                {
                    if let _date = _isoFormatter.date(from: _endStr)
                    {
                        _endDate = _date
                    }
                }
                var _duration: TimeInterval? = nil
                if let _endDate = _endDate
                {
                    _duration = _endDate.timeIntervalSince(_startDate)
                }

                // reads optional ai settings
                var _aiDepth: Int? = nil
                let _depthValue: Int = intValue(_row[4])
                if _depthValue > 0
                {
                    _aiDepth = _depthValue
                }
                var _aiTau: Double? = nil
                let _tauValue: Double = doubleValue(_row[5])
                if _tauValue > 0.0
                {
                    _aiTau = _tauValue
                }

                // reads the average accuracy
                let _averageAccuracy: Double = doubleValue(_row[6])

                let _summary: TTTSessionSummary = TTTSessionSummary(sessionId: _sessionId, totalGames: _totalGames, sessionDate: _startDate, duration: _duration, aiDepth: _aiDepth, aiTau: _aiTau, averageAccuracy: _averageAccuracy)
                _sessions.append(_summary)
            }
        }
        catch
        {
            return []
        }

        return _sessions
    }


    // gets session detail
    func getSessionDetail(sessionId: Int64) -> TTTSessionDetail?
    {
        guard let _database = openDatabase()
        else
        {
            return nil
        }

        // loads the session row
        let _sessionSQL: String =
            """
            SELECT total_games, started_at, ended_at, last_ai_depth, last_ai_tau
            FROM ttt_sessions
            WHERE id=?;
            """

        var _totalGames: Int = 0
        var _startDate: Date = Date()
        var _endDate: Date? = nil
        var _duration: TimeInterval? = nil
        var _aiDepth: Int? = nil
        var _aiTau: Double? = nil

        do
        {
            let _statement = try _database.prepare(_sessionSQL, sessionId)
            if let _row = _statement.makeIterator().next()
            {
                _totalGames = intValue(_row[0])

                if let _startStr = _row[1] as? String
                {
                    if let _date = _isoFormatter.date(from: _startStr)
                    {
                        _startDate = _date
                    }
                }

                if let _endStr = _row[2] as? String
                {
                    if let _date = _isoFormatter.date(from: _endStr)
                    {
                        _endDate = _date
                        _duration = _date.timeIntervalSince(_startDate)
                    }
                }

                let _depthValue: Int = intValue(_row[3])
                if _depthValue > 0
                {
                    _aiDepth = _depthValue
                }

                let _tauValue: Double = doubleValue(_row[4])
                if _tauValue > 0.0
                {
                    _aiTau = _tauValue
                }
            }
        }
        catch
        {
            return nil
        }

        // loads the games for the session
        let _gamesSQL: String =
            """
            SELECT id, result, ai_depth, ai_tau, human_accuracy, avg_q_time, moves_total, remediation_count, started_at, ended_at
            FROM ttt_games
            WHERE session_id=?
            ORDER BY started_at ASC;
            """

        var _games: [TTTGameSummary] = []
        do
        {
            let _statement = try _database.prepare(_gamesSQL, sessionId)
            for _row in _statement
            {
                let _gameId: Int64 = int64Value(_row[0])

                var _result: String = ""
                if let _value = _row[1] as? String
                {
                    _result = _value
                }

                let _gameAiDepth: Int = intValue(_row[2])
                let _gameAiTau: Double = doubleValue(_row[3])
                let _humanAccuracy: Double = doubleValue(_row[4])
                let _averageQuestionTime: Double = doubleValue(_row[5])
                let _movesTotal: Int = intValue(_row[6])
                let _remediationCount: Int = intValue(_row[7])

                var _gameStartDate: Date = Date()
                if let _startStr = _row[8] as? String
                {
                    if let _date = _isoFormatter.date(from: _startStr)
                    {
                        _gameStartDate = _date
                    }
                }

                var _gameEndDate: Date? = nil
                var _gameDuration: TimeInterval? = nil
                if let _endStr = _row[9] as? String
                {
                    if let _date = _isoFormatter.date(from: _endStr)
                    {
                        _gameEndDate = _date
                        _gameDuration = _date.timeIntervalSince(_gameStartDate)
                    }
                }


                let _game: TTTGameSummary = TTTGameSummary(gameId: _gameId, result: _result, aiDepth: _gameAiDepth, aiTau: _gameAiTau, humanAccuracy: _humanAccuracy, avgQuestionTime: _averageQuestionTime, movesTotal: _movesTotal, remediationCount: _remediationCount, startDate: _gameStartDate, endDate: _gameEndDate, duration: _gameDuration)
                _games.append(_game)
            }
        }
        catch
        {
            _games = []
        }

        // builds the session detail object
        return TTTSessionDetail(sessionId: sessionId, totalGames: _totalGames, startDate: _startDate, endDate: _endDate, duration: _duration, aiDepth: _aiDepth, aiTau: _aiTau, games: _games)
    }
}

// analytics helpers


extension TTTSessionDAO
{
    // gets analytics data
    func getAnalyticsData(userId: Int, setId: Int) -> TTTAnalyticsData?
    {
        guard let _database = openDatabase()
        else
        {
            return nil
        }

        // loads total sessions and games
        let _statsSQL: String =
            """
            SELECT COUNT(*) as total_sessions, SUM(total_games) as total_games
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
            """

        var _totalSessions: Int = 0
        var _totalGames: Int = 0
        do
        {
            let _statement = try _database.prepare(_statsSQL, userId, setId)
            if let _row = _statement.makeIterator().next()
            {
                _totalSessions = intValue(_row[0])
                _totalGames = intValue(_row[1])
            }
        }
        catch
        {
            return nil
        }
        if _totalSessions <= 0
        {
            return nil
        }

        // loads session ids for game aggregation
        let _sessionsSQL: String =
            """
            SELECT id
            FROM ttt_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
            """

        var _sessionIds: [Int64] = []
        do
        {
            let _statement = try _database.prepare(_sessionsSQL, userId, setId)
            for _row in _statement
            {
                _sessionIds.append(int64Value(_row[0]))
            }
        }
        catch
        {
            _sessionIds = []
        }

        // aggregates all games under the sessions
        var _wins: Int = 0
        var _losses: Int = 0
        var _draws: Int = 0
        var _accuracySum: Double = 0.0
        var _questionTimeSum: Double = 0.0
        var _movesSum: Double = 0.0
        var _aiDepthSum: Double = 0.0
        var _remediationSum: Double = 0.0
        var _gameCount: Int = 0

        let _gamesSQL: String =
            """
            SELECT result, human_accuracy, avg_q_time, moves_total, ai_depth, remediation_count
            FROM ttt_games
            WHERE session_id=?;
            """

        for _sessionId in _sessionIds
        {
            do
            {
                let _statement = try _database.prepare(_gamesSQL, _sessionId)
                for _row in _statement
                {
                    if let _result = _row[0] as? String
                    {
                        if _result == "win"
                        {
                            _wins += 1
                        }
                        else if _result == "loss"
                        {
                            _losses += 1
                        }
                        else if _result == "draw"
                        {
                            _draws += 1
                        }
                    }

                    _accuracySum += doubleValue(_row[1])
                    _questionTimeSum += doubleValue(_row[2])
                    _movesSum += doubleValue(_row[3])
                    _aiDepthSum += doubleValue(_row[4])
                    _remediationSum += doubleValue(_row[5])
                    _gameCount += 1
                }
            }
            catch
            {
                let _ = error
            }
        }

        // calculates averages from sums
        var _averageAccuracy: Double = 0.0
        var _averageQuestionTime: Double = 0.0
        var _averageMoves: Double = 0.0
        var _averageAIDepth: Double = 0.0
        var _averageRemediation: Double = 0.0
        if _gameCount > 0
        {
            let _count: Double = Double(_gameCount)
            _averageAccuracy = _accuracySum / _count
            _averageQuestionTime = _questionTimeSum / _count
            _averageMoves = _movesSum / _count
            _averageAIDepth = _aiDepthSum / _count
            _averageRemediation = _remediationSum / _count
        }

        // loads the most recent sessions for the list view
        let _recentSQL: String =
            """
            SELECT s.id, s.total_games, s.started_at, s.ended_at, s.last_ai_depth, s.last_ai_tau, AVG(g.human_accuracy)
            FROM ttt_sessions s
            LEFT JOIN ttt_games g ON g.session_id = s.id
            WHERE s.user_id=? AND s.set_id=? AND s.ended_at IS NOT NULL
            GROUP BY s.id
            ORDER BY s.started_at DESC
            LIMIT 10;
            """

        var _recentSessions: [TTTSessionSummary] = []
        do
        {
            let _statement = try _database.prepare(_recentSQL, userId, setId)
            for _row in _statement
            {
                let _sessionId: Int64 = int64Value(_row[0])
                let _games: Int = intValue(_row[1])

                // parses the date fields
                var _startDate: Date = Date()
                if let _startStr = _row[2] as? String
                {
                    if let _date = _isoFormatter.date(from: _startStr)
                    {
                        _startDate = _date
                    }
                }
                var _endDate: Date? = nil
                if let _endStr = _row[3] as? String
                {
                    if let _date = _isoFormatter.date(from: _endStr)
                    {
                        _endDate = _date
                    }
                }
                var _duration: TimeInterval? = nil
                if let _endDate = _endDate
                {
                    _duration = _endDate.timeIntervalSince(_startDate)
                }

                // reads optional ai settings
                var _aiDepth: Int? = nil
                let _depthValue: Int = intValue(_row[4])
                if _depthValue > 0
                {
                    _aiDepth = _depthValue
                }
                var _aiTau: Double? = nil
                let _tauValue: Double = doubleValue(_row[5])
                if _tauValue > 0.0
                {
                    _aiTau = _tauValue
                }

                // reads the average accuracy
                let _averageAccuracy: Double = doubleValue(_row[6])

                let _summary: TTTSessionSummary = TTTSessionSummary(sessionId: _sessionId, totalGames: _games, sessionDate: _startDate, duration: _duration, aiDepth: _aiDepth, aiTau: _aiTau, averageAccuracy: _averageAccuracy)
                _recentSessions.append(_summary)
            }
        }
        catch
        {
            _recentSessions = []
        }

        return TTTAnalyticsData(totalSessions: _totalSessions, totalGames: _totalGames, wins: _wins, losses: _losses, draws: _draws, averageAccuracy: _averageAccuracy, averageQuestionTime: _averageQuestionTime, averageMoves: _averageMoves, averageAIDepth: _averageAIDepth, averageRemediation: _averageRemediation, recentSessions: _recentSessions)
    }

}
