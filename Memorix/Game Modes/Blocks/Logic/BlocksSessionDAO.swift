import Foundation
import SQLite

// handles database errors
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

// manages blocks session data
final class BlocksSessionDAO
{
    static let shared = BlocksSessionDAO()


    // constructor
    private init()
    {
    }

}


// session helpers


extension BlocksSessionDAO
{
    // processes start session
    func startSession(userId: Int, setId: Int) -> Int64?
    {
        // check database exists
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }

        // open database
        let _database: Connection
        do
        {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
        }


        // enable foreign keys
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            let _ = error
        }
        // check for open session
        let _selectSQL =
            """
            SELECT id
            FROM blocks_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1
            """

        var _existingId: Int64 = 0

        var _selectStatement: Statement?
        do {
            _selectStatement = try _database.prepare(_selectSQL, userId, setId)
        }
        catch {
            _selectStatement = nil
        }
        if let _selectStatement = _selectStatement, let _row = _selectStatement.makeIterator().next()
        {
            // read session id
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
            return _existingId
        }

        // create session if none open
        var _nextId: Int64? = DatabaseManager.nextAvailableId(database: _database, table: "blocks_sessions")
        if _nextId == nil
        {
            _nextId = 1
        }
        let _resolvedNextId: Int64
        if let _value = _nextId
        {
            _resolvedNextId = _value
        }
        else
        {
            _resolvedNextId = 1
        }
        let _insertSQL =
            """
            INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared)
            VALUES (?, ?, ?, ?, 0, 0, 0)
            """

        do
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            try _database.run(_insertSQL, _resolvedNextId, userId, setId, _now)
            return _resolvedNextId
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to create session")
            return nil
        }
    }

    // end the active session for user and set
    func endSession(userId: Int, setId: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            // check database exists
            do
            {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch
            {
                print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
                return
            }

            // open database
            let _database: Connection
            do
            {
                _database = try Connection(DatabaseManager.databaseURL.path)
            }
            catch
            {
                print("[Blocks][DAO ERROR] Failed to open database")
                return
            }

            // enable foreign keys
            do {
                try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                let _ = error
            }
            // find open session
            let _selectSQL =
                """
                SELECT id
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NULL
                LIMIT 1;
                """

            var _sessionId: Int64 = 0

            var _selectStatement: Statement?
            do {
                _selectStatement = try _database.prepare(_selectSQL, userId, setId)
            }
            catch {
                _selectStatement = nil
            }
            if let _selectStatement = _selectStatement, let _row = _selectStatement.makeIterator().next()
            {
                // read session id
                if let _id = _row[0] as? Int64
                {
                    _sessionId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _sessionId = Int64(_id)
                }
            }


            // update session end time
            let _updateSQL =
                """
                UPDATE blocks_sessions
                SET ended_at=?
                WHERE id=?
                """

            let _now = ISO8601DateFormatter().string(from: Date())
            do {
                try _database.run(_updateSQL, _now, _sessionId)
            }
            catch {
                let _ = error
            }
        }
    }

    // update session stats during gameplay
    func updateSessionStats(userId: Int, setId: Int, score: Int, blocksPlaced: Int, linesCleared: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            // check database exists
            do
            {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch
            {
                print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
                return
            }

            // open database
            let _database: Connection
            do
            {
                _database = try Connection(DatabaseManager.databaseURL.path)
            }
            catch
            {
                print("[Blocks][DAO ERROR] Failed to open database")
                return
            }

            // enable foreign keys
            do {
                try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                let _ = error
            }
            // find open session
            let _selectSQL =
                """
                SELECT id
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NULL
                LIMIT 1;
                """

            var _sessionId: Int64 = 0

            var _selectStatement: Statement?
            do {
                _selectStatement = try _database.prepare(_selectSQL, userId, setId)
            }
            catch {
                _selectStatement = nil
            }
            if let _selectStatement = _selectStatement, let _row = _selectStatement.makeIterator().next()
            {
                // read session id
                if let _id = _row[0] as? Int64
                {
                    _sessionId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _sessionId = Int64(_id)
                }
            }

            // update stats
            let _updateSQL =
                """
                UPDATE blocks_sessions
                SET score=?, blocks_placed=?, lines_cleared=?
                WHERE id=?
                """

            do {
                try _database.run(_updateSQL, score, blocksPlaced, linesCleared, _sessionId)
            }
            catch {
                let _ = error
            }
        }
    }
}

// history helpers


extension BlocksSessionDAO
{
    // get all sessions for a user and set
    func getAllSessions(userId: Int, setId: Int) -> [BlocksSessionSummary]
    {
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return []
        }

        // open database connection
        let _database: Connection
        do
        {
            let _databasePath: String = DatabaseManager.databaseURL.path
            _database = try Connection(_databasePath)
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to open database: \(error)")
            return []
        }


        // enable foreign keys
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            print("[Blocks][DAO ERROR] Failed to enable foreign keys: \(error)")
        }
        // build the SQL query
        var _sessionsSQL: String = ""
        if setId == 0
        {
            _sessionsSQL =
                """
                SELECT id, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, started_at, ended_at
                FROM blocks_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
                """

        }
        else
        {
            _sessionsSQL =
                """
                SELECT id, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, started_at, ended_at
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
                """

        }

        // read the sessions into a list
        var _sessions: [BlocksSessionSummary] = []

        do
        {
            let _statement: Statement
            if setId == 0
            {
                _statement = try _database.prepare(_sessionsSQL, userId)
            }
            else
            {
                _statement = try _database.prepare(_sessionsSQL, userId, setId)
            }

            let _formatter: ISO8601DateFormatter = ISO8601DateFormatter()
            for _row in _statement
            {
                // read session id
                var _sessionId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _sessionId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _sessionId = Int64(_id)
                }

                // read core score fields
                var _score: Int = 0
                if let _value = _row[1] as? Int64
                {
                    _score = Int(_value)
                }
                else if let _value = _row[1] as? Int
                {
                    _score = _value
                }

                // read how many blocks were placed
                var _blocksPlaced: Int = 0
                if let _value = _row[2] as? Int64
                {
                    _blocksPlaced = Int(_value)
                }
                else if let _value = _row[2] as? Int
                {
                    _blocksPlaced = _value
                }

                // read how many lines were cleared
                var _linesCleared: Int = 0
                if let _value = _row[3] as? Int64
                {
                    _linesCleared = Int(_value)
                }
                else if let _value = _row[3] as? Int
                {
                    _linesCleared = _value
                }


                // read how many hints were used
                var _hintsUsed: Int = 0
                if let _value = _row[4] as? Int64
                {
                    _hintsUsed = Int(_value)
                }
                else if let _value = _row[4] as? Int
                {
                    _hintsUsed = _value
                }

                // read how many questions were correct
                var _questionsCorrect: Int = 0
                if let _value = _row[5] as? Int64
                {
                    _questionsCorrect = Int(_value)
                }
                else if let _value = _row[5] as? Int
                {
                    _questionsCorrect = _value
                }

                // read how many questions were asked
                var _questionsTotal: Int = 0
                if let _value = _row[6] as? Int64
                {
                    _questionsTotal = Int(_value)
                }
                else if let _value = _row[6] as? Int
                {
                    _questionsTotal = _value
                }

                // parse the started timestamp
                var _startedAt: Date = Date()
                if let _startedAtString = _row[7] as? String
                {
                    if let _date = _formatter.date(from: _startedAtString)
                    {
                        _startedAt = _date
                    }
                }

                // parse the ended timestamp
                var _duration: TimeInterval? = nil
                if let _endedAtString = _row[8] as? String
                {
                    if let _endedAt = _formatter.date(from: _endedAtString)
                    {
                        _duration = _endedAt.timeIntervalSince(_startedAt)
                    }
                }

                // store the summary object
                let _session: BlocksSessionSummary = BlocksSessionSummary(sessionId: _sessionId, score: _score, blocksPlaced: _blocksPlaced, linesCleared: _linesCleared, hintsUsed: _hintsUsed, questionsCorrect: _questionsCorrect, questionsTotal: _questionsTotal, sessionDate: _startedAt, duration: _duration)

                _sessions.append(_session)
            }
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to load sessions: \(error)")
        }


        return _sessions
    }

    // get detailed information for a specific session
    func getSessionDetail(sessionId: Int64) -> BlocksSessionDetail?
    {
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }

        // open database connection
        let _database: Connection
        do
        {
            let _databasePath: String = DatabaseManager.databaseURL.path
            _database = try Connection(_databasePath)
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to open database: \(error)")
            return nil
        }

        // enable foreign keys
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            print("[Blocks][DAO ERROR] Failed to enable foreign keys: \(error)")
        }
        // select the session row from the table
        let _detailSQL: String =
            """
            SELECT score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, started_at, ended_at, placement_data
            FROM blocks_sessions
            WHERE id=?;
            """

        do
        {
            let _statement: Statement = try _database.prepare(_detailSQL, sessionId)
            var _firstRow: [Binding?]? = nil
            for _row in _statement
            {
                _firstRow = _row
                break
            }

            guard let _row = _firstRow
            else
            {
                return nil
            }

            // read the basic session stats
            var _score: Int = 0
            if let _value = _row[0] as? Int64
            {
                _score = Int(_value)
            }
            else if let _value = _row[0] as? Int
            {
                _score = _value
            }

            // read how many blocks were placed
            var _blocksPlaced: Int = 0
            if let _value = _row[1] as? Int64
            {
                _blocksPlaced = Int(_value)
            }
            else if let _value = _row[1] as? Int
            {
                _blocksPlaced = _value
            }

            // read how many lines were cleared
            var _linesCleared: Int = 0
            if let _value = _row[2] as? Int64
            {
                _linesCleared = Int(_value)
            }
            else if let _value = _row[2] as? Int
            {
                _linesCleared = _value
            }


            // read how many hints were used
            var _hintsUsed: Int = 0
            if let _value = _row[3] as? Int64
            {
                _hintsUsed = Int(_value)
            }
            else if let _value = _row[3] as? Int
            {
                _hintsUsed = _value
            }

            // read question performance
            var _questionsCorrect: Int = 0
            if let _value = _row[4] as? Int64
            {
                _questionsCorrect = Int(_value)
            }
            else if let _value = _row[4] as? Int
            {
                _questionsCorrect = _value
            }

            var _questionsTotal: Int = 0
            if let _value = _row[5] as? Int64
            {
                _questionsTotal = Int(_value)
            }
            else if let _value = _row[5] as? Int
            {
                _questionsTotal = _value
            }


            // parse the started and ended timestamps
            let _formatter: ISO8601DateFormatter = ISO8601DateFormatter()
            var _startDate: Date = Date()
            if let _startString = _row[6] as? String
            {
                if let _date = _formatter.date(from: _startString)
                {
                    _startDate = _date
                }
            }

            var _endDate: Date? = nil
            var _duration: TimeInterval? = nil
            if let _endString = _row[7] as? String
            {
                if let _date = _formatter.date(from: _endString)
                {
                    _endDate = _date
                    _duration = _date.timeIntervalSince(_startDate)
                }
            }

            // read placement json
            var _placementData: String? = nil
            if let _value = _row[8] as? String
            {
                _placementData = _value
            }

            // calculate accuracy from the question fields
            var _accuracy: Double = 0.0
            if _questionsTotal > 0
            {
                _accuracy = Double(_questionsCorrect) / Double(_questionsTotal)
            }

            // calculate how many hints were used per block
            var _hintsEfficiency: Double = 0.0
            if _blocksPlaced > 0
            {
                _hintsEfficiency = Double(_hintsUsed) / Double(_blocksPlaced)
            }

            // build the result object
            let _result: BlocksSessionDetail = BlocksSessionDetail(sessionId: sessionId, score: _score, blocksPlaced: _blocksPlaced, linesCleared: _linesCleared, hintsUsed: _hintsUsed, questionsCorrect: _questionsCorrect, questionsTotal: _questionsTotal, startDate: _startDate, endDate: _endDate, duration: _duration, placementData: _placementData, accuracy: _accuracy, hintsEfficiency: _hintsEfficiency)

            return _result
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to load session detail: \(error)")
            return nil
        }
    }
}


// stats helpers


extension BlocksSessionDAO
{
    // get the high score for a user and set
    func getHighScore(userId: Int, setId: Int) -> Int
    {
        // check database exists
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return 0
        }

        // open database
        let _database: Connection
        do
        {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return 0
        }

        // enable foreign keys
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            let _ = error
        }
        // run select query
        let _selectSQL =
            """
            SELECT MAX(score)
            FROM blocks_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            """

        var _highScore: Int = 0
        var _statement: Statement?
        do {
            _statement = try _database.prepare(_selectSQL, userId, setId)
        }
        catch {
            _statement = nil
        }
        if let _statement = _statement, let _row = _statement.makeIterator().next()
        {
            // read score value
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
        // check database exists
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return (0, 0.0, 0)
        }

        // open database
        let _database: Connection
        do
        {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return (0, 0.0, 0)
        }


        // enable foreign keys
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            let _ = error
        }
        // run select query
        var _totalSessions: Int = 0
        var _averageScore: Double = 0.0
        var _bestScore: Int = 0

        let _selectSQL =
            """
            SELECT COUNT(*) as total_sessions, AVG(score) as avgscore, MAX(score) as bestscore
            FROM blocks_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
            """

        var _statement: Statement?
        do {
            _statement = try _database.prepare(_selectSQL, userId, setId)
        }
        catch {
            _statement = nil
        }
        if let _statement = _statement, let _row = _statement.makeIterator().next()
        {
            // read row values
            if let _total = _row[0] as? Int64
            {
                _totalSessions = Int(_total)
            }
            else if let _total = _row[0] as? Int
            {
                _totalSessions = _total
            }

            if let _average = _row[1] as? Double
            {
                _averageScore = _average
            }
            else if let _average = _row[1] as? Int64
            {
                _averageScore = Double(_average)
            }
            else if let _average = _row[1] as? Int
            {
                _averageScore = Double(_average)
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

        return (_totalSessions, _averageScore, _bestScore)
    }

    // complete a session using an existing database connection (for use with GameSessionTracker)
}


// completion helpers

extension BlocksSessionDAO
{
    // processes complete session with connection
    func completeSessionWithConnection(database: Connection, userId: Int, setId: Int, finalScore: Int, blocksPlaced: Int, linesCleared: Int, hintsUsed: Int, questionsCorrect: Int, questionsTotal: Int, placementData: String) -> Swift.Result<Int64, BlocksPersistenceError>
    {
        // use the provided database connection
        let _database = database
        var _sessionId: Int64 = 0
        let _now = ISO8601DateFormatter().string(from: Date())

        do
        {
            // use transaction for atomic operations
            try _database.transaction
            {
                // find open session if exists
                let _selectSessionSQL =
                    """
                    SELECT id
                    FROM blocks_sessions
                    WHERE user_id=? AND set_id=? AND ended_at IS NULL
                    LIMIT 1
                    """

                let _selectStatement = try _database.prepare(_selectSessionSQL, userId, setId)
                if let _row = _selectStatement.makeIterator().next()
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

                // create session if none open with empty values
                if _sessionId == 0
                {
                    var _nextId: Int64? = DatabaseManager.nextAvailableId(database: _database, table: "blocks_sessions")
                    if _nextId == nil
                    {
                        _nextId = 1
                    }
                    let _resolvedNextId: Int64
                    if let _value = _nextId
                    {
                        _resolvedNextId = _value
                    }
                    else
                    {
                        _resolvedNextId = 1
                    }
                    let _insertSessionSQL =
                        """
                        INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, placement_data)
                        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """

                    let _insertArgs: [SQLite.Binding?] = [_resolvedNextId, userId, setId, _now, finalScore, blocksPlaced, linesCleared, hintsUsed, questionsCorrect, questionsTotal, placementData]
                    try _database.run(_insertSessionSQL, _insertArgs)
                    _sessionId = _resolvedNextId
                }

                // update session with final stats
                let _updateSessionSQL =
                    """
                    UPDATE blocks_sessions
                    SET score=?, blocks_placed=?, lines_cleared=?, hints_used=?, questions_correct=?, questions_total=?, placement_data=?, ended_at=?
                    WHERE id=?;
                    """

                let _updateArgs: [SQLite.Binding?] = [finalScore, blocksPlaced, linesCleared, hintsUsed, questionsCorrect, questionsTotal, placementData, _now, _sessionId]
                try _database.run(_updateSessionSQL, _updateArgs)

                // update set progress count
                let _checkExistsSQL =
                    """
                    SELECT id
                    FROM set_progress
                    WHERE user_id=? AND set_id=?
                    LIMIT 1
                    """

                var _exists = false
                let _checkStatement = try _database.prepare(_checkExistsSQL, userId, setId)
                if _checkStatement.makeIterator().next() != nil
                {
                    _exists = true
                }


                if _exists
                {
                    let _updateSQL =
                        """
                        UPDATE set_progress
                        SET sessions_count_blocks = sessions_count_blocks + 1, last_reviewed_at=?
                        WHERE user_id=? AND set_id=?
                        """

                    try _database.run(_updateSQL, _now, userId, setId)
                }
                else
                {
                    let _insertSQL =
                        """
                        INSERT INTO set_progress (user_id, set_id, last_reviewed_at, sessions_count_blocks)
                        VALUES (?,?,?,1)
                        """

                    try _database.run(_insertSQL, userId, setId, _now)
                }
            }

            return .success(_sessionId)
        }
        catch
        {
            return .failure(.databaseError("Failed to save Blocks session: \(error.localizedDescription)"))
        }
    }

    // complete a session with final stats in a single transaction (opens its own Database connection)
    func completeSession(userId: Int, setId: Int, finalScore: Int, blocksPlaced: Int, linesCleared: Int, hintsUsed: Int, questionsCorrect: Int, questionsTotal: Int, placementData: String) -> Swift.Result<Int64, BlocksPersistenceError>
    {
        // check database exists
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return .failure(.databaseError("Database initialization failed: \(error.localizedDescription)"))
        }
        // open database
        let _database: Connection
        do {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch {
            return .failure(.databaseError("Failed to open database"))
        }
        return completeSessionWithConnection(database: _database, userId: userId, setId: setId, finalScore: finalScore, blocksPlaced: blocksPlaced, linesCleared: linesCleared, hintsUsed: hintsUsed, questionsCorrect: questionsCorrect, questionsTotal: questionsTotal, placementData: placementData)
    }

    // get aggregated placement heat map data for a user and set
}


// analytics helpers

extension BlocksSessionDAO
{
    // gets placement heat map data
    func getPlacementHeatMapData(userId: Int, setId: Int) -> [[Int]]
    {
        // prepare a default empty heat map
        let _emptyHeatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)

        // check database exists
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return _emptyHeatMap
        }

        // open database
        let _database: Connection
        do
        {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return _emptyHeatMap
        }

        // enable foreign keys
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            let _ = error
        }
        // run select query and iterate results
        var _heatMap = _emptyHeatMap

        // build the placement query
        let _selectSQL: String
        if setId == 0
        {
            _selectSQL =
                """
                SELECT placement_data
                FROM blocks_sessions
                WHERE user_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL
                """

        }
        else
        {
            _selectSQL =
                """
                SELECT placement_data
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL
                """

        }

        // prepare statement
        var _statement: Statement?
        do
        {
            if setId == 0
            {
                _statement = try _database.prepare(_selectSQL, userId)
            }
            else
            {
                _statement = try _database.prepare(_selectSQL, userId, setId)
            }
        }
        catch
        {
            _statement = nil
        }

        // merge each session heat map into the total
        if let _statement = _statement
        {
            for _row in _statement
            {
                if let _jsonString = _row[0] as? String
                {
                    if let _tracker = RecordBlockPlacements.fromJSON(_jsonString)
                    {
                        let _sessionHeatMap = _tracker.getHeatMapData()
                        for _rowIndex in 0..<10
                        {
                            for _col in 0..<10
                            {
                                _heatMap[_rowIndex][_col] += _sessionHeatMap[_rowIndex][_col]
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
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }

        // open database connection
        let _database: Connection
        do
        {
            let _databasePath: String = DatabaseManager.databaseURL.path
            _database = try Connection(_databasePath)
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to open database: \(error)")
            return nil
        }

        // enable foreign keys
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            print("[Blocks][DAO ERROR] Failed to enable foreign keys: \(error)")
        }
        // get aggregated statistics for the sessions
        var _statsSQL: String = ""
        if setId == 0
        {
            _statsSQL =
                """
                SELECT COUNT(*) as total_sessions, AVG(score) as avgscore, MAX(score) as bestscore, SUM(blocks_placed) as total_blocks, SUM(lines_cleared) as total_lines, SUM(hints_used) as total_hints, SUM(questions_correct) as total_correct, SUM(questions_total) as total_questions
                FROM blocks_sessions
                WHERE user_id=? AND ended_at IS NOT NULL;
                """

        }
        else
        {
            _statsSQL =
                """
                SELECT COUNT(*) as total_sessions, AVG(score) as avgscore, MAX(score) as bestscore, SUM(blocks_placed) as total_blocks, SUM(lines_cleared) as total_lines, SUM(hints_used) as total_hints, SUM(questions_correct) as total_correct, SUM(questions_total) as total_questions
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """

        }

        var _totalSessions: Int = 0
        var _averageScore: Double = 0.0
        var _bestScore: Int = 0
        var _totalBlocksPlaced: Int = 0
        var _totalLinesCleared: Int = 0
        var _totalHintsUsed: Int = 0
        var _totalQuestionsCorrect: Int = 0
        var _totalQuestionsAsked: Int = 0

        do
        {
            // run the query and read the first row
            let _statement: Statement
            if setId == 0
            {
                _statement = try _database.prepare(_statsSQL, userId)
            }
            else
            {
                _statement = try _database.prepare(_statsSQL, userId, setId)
            }

            var _firstRow: [Binding?]? = nil
            for _row in _statement
            {
                _firstRow = _row
                break
            }

            if let _row = _firstRow
            {
                // count how many sessions exist
                if let _total = _row[0] as? Int64
                {
                    _totalSessions = Int(_total)
                }
                else if let _total = _row[0] as? Int
                {
                    _totalSessions = _total
                }

                // average score across sessions
                if let _average = _row[1] as? Double
                {
                    _averageScore = _average
                }
                else if let _average = _row[1] as? Int64
                {
                    _averageScore = Double(_average)
                }
                else if let _average = _row[1] as? Int
                {
                    _averageScore = Double(_average)
                }

                // best score across sessions
                if let _best = _row[2] as? Int64
                {
                    _bestScore = Int(_best)
                }
                else if let _best = _row[2] as? Int
                {
                    _bestScore = _best
                }

                // total blocks placed across sessions
                if let _blocks = _row[3] as? Int64
                {
                    _totalBlocksPlaced = Int(_blocks)
                }
                else if let _blocks = _row[3] as? Int
                {
                    _totalBlocksPlaced = _blocks
                }

                // total lines cleared across sessions
                if let _lines = _row[4] as? Int64
                {
                    _totalLinesCleared = Int(_lines)
                }
                else if let _lines = _row[4] as? Int
                {
                    _totalLinesCleared = _lines
                }

                // total hints used across sessions
                if let _hints = _row[5] as? Int64
                {
                    _totalHintsUsed = Int(_hints)
                }
                else if let _hints = _row[5] as? Int
                {
                    _totalHintsUsed = _hints
                }

                // total correct answers across sessions
                if let _correct = _row[6] as? Int64
                {
                    _totalQuestionsCorrect = Int(_correct)
                }
                else if let _correct = _row[6] as? Int
                {
                    _totalQuestionsCorrect = _correct
                }

                // total questions asked across sessions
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
        catch
        {
            print("[Blocks][DAO ERROR] Failed to load session stats: \(error)")
        }

        // get heat map data
        let _heatMapData: [[Int]] = getPlacementHeatMapData(userId: userId, setId: setId)

        // get the score values for the last sessions
        var _progressionSQL: String = ""
        if setId == 0
        {
            _progressionSQL =
                """
                SELECT score
                FROM blocks_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY ended_at DESC
                LIMIT 20;
                """

        }
        else
        {
            _progressionSQL =
                """
                SELECT score
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY ended_at DESC
                LIMIT 20;
                """

        }

        var _scoreProgression: [Int] = []
        do
        {
            let _statement: Statement
            if setId == 0
            {
                _statement = try _database.prepare(_progressionSQL, userId)
            }
            else
            {
                _statement = try _database.prepare(_progressionSQL, userId, setId)
            }

            for _row in _statement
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
        catch
        {
            print("[Blocks][DAO ERROR] Failed to load score progression: \(error)")
        }

        // get the most recent sessions
        var _recentSQL: String = ""
        if setId == 0
        {
            _recentSQL =
                """
                SELECT id, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, started_at, ended_at
                FROM blocks_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY ended_at DESC
                LIMIT 10;
                """

        }
        else
        {
            _recentSQL =
                """
                SELECT id, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, started_at, ended_at
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY ended_at DESC
                LIMIT 10;
                """

        }

        var _recentSessions: [BlocksSessionSummary] = []
        do
        {
            let _statement: Statement
            if setId == 0
            {
                _statement = try _database.prepare(_recentSQL, userId)
            }
            else
            {
                _statement = try _database.prepare(_recentSQL, userId, setId)
            }

            let _formatter: ISO8601DateFormatter = ISO8601DateFormatter()
            for _row in _statement
            {
                // read session id
                var _sessionId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _sessionId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _sessionId = Int64(_id)
                }

                // read basic score data
                var _score: Int = 0
                if let _value = _row[1] as? Int64
                {
                    _score = Int(_value)
                }
                else if let _value = _row[1] as? Int
                {
                    _score = _value
                }

                // read how many blocks were placed
                var _blocksPlaced: Int = 0
                if let _value = _row[2] as? Int64
                {
                    _blocksPlaced = Int(_value)
                }
                else if let _value = _row[2] as? Int
                {
                    _blocksPlaced = _value
                }

                // read how many lines were cleared
                var _linesCleared: Int = 0
                if let _value = _row[3] as? Int64
                {
                    _linesCleared = Int(_value)
                }
                else if let _value = _row[3] as? Int
                {
                    _linesCleared = _value
                }

                // read how many hints were used
                var _hintsUsed: Int = 0
                if let _value = _row[4] as? Int64
                {
                    _hintsUsed = Int(_value)
                }
                else if let _value = _row[4] as? Int
                {
                    _hintsUsed = _value
                }

                // read how many answers were correct
                var _questionsCorrect: Int = 0
                if let _value = _row[5] as? Int64
                {
                    _questionsCorrect = Int(_value)
                }
                else if let _value = _row[5] as? Int
                {
                    _questionsCorrect = _value
                }

                // read how many questions were asked
                var _questionsTotal: Int = 0
                if let _value = _row[6] as? Int64
                {
                    _questionsTotal = Int(_value)
                }
                else if let _value = _row[6] as? Int
                {
                    _questionsTotal = _value
                }

                // read the start and end dates
                var _startedAtString: String = ""
                if let _value = _row[7] as? String
                {
                    _startedAtString = _value
                }

                var _endedAtString: String = ""
                if let _value = _row[8] as? String
                {
                    _endedAtString = _value
                }

                var _startedAt: Date = Date()
                if !_startedAtString.isEmpty
                {
                    if let _date = _formatter.date(from: _startedAtString)
                    {
                        _startedAt = _date
                    }
                }

                var _endedAt: Date = Date()
                if !_endedAtString.isEmpty
                {
                    if let _date = _formatter.date(from: _endedAtString)
                    {
                        _endedAt = _date
                    }
                }

                // calculate how long the session lasted
                let _duration: TimeInterval = _endedAt.timeIntervalSince(_startedAt)

                // build summary object for list
                let _session: BlocksSessionSummary = BlocksSessionSummary(sessionId: _sessionId, score: _score, blocksPlaced: _blocksPlaced, linesCleared: _linesCleared, hintsUsed: _hintsUsed, questionsCorrect: _questionsCorrect, questionsTotal: _questionsTotal, sessionDate: _endedAt, duration: _duration)

                _recentSessions.append(_session)
            }
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to load recent sessions: \(error)")
        }

        return BlocksAnalyticsData(totalSessions: _totalSessions, averageScore: _averageScore, bestScore: _bestScore, totalBlocksPlaced: _totalBlocksPlaced, totalLinesCleared: _totalLinesCleared, totalHintsUsed: _totalHintsUsed, totalQuestionsCorrect: _totalQuestionsCorrect, totalQuestionsAsked: _totalQuestionsAsked, heatMapData: _heatMapData, scoreProgression: _scoreProgression.reversed(), recentSessions: _recentSessions)
    }
}
