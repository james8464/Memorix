import Foundation
import SQLite

public final class GameSessionTracker
{
    public static let shared = GameSessionTracker()

    // constructor
    private init() {}


    private var _activeSessions: [String: Date] = [:]
    private let _lock = NSLock()

    // processes key
    private func key(userId: Int, setId: Int, mode: GameMode) -> String
    {
        return "\(userId)-\(setId)-\(mode.rawValue)"
    }

    // processes start session
    public func startSession(userId: Int, setId: Int, mode: GameMode) //OBJECTIVE ST-1.1
    {
        let _k = key(userId: userId, setId: setId, mode: mode)
        _lock.lock()
        defer { _lock.unlock() }
        _activeSessions[_k] = Date()
    }


    // processes end session
    public func endSession(userId: Int, setId: Int, mode: GameMode)
    {
        let _k = key(userId: userId, setId: setId, mode: mode)
        _lock.lock()
        let _start = _activeSessions.removeValue(forKey: _k)
        _lock.unlock()

        guard let _start = _start else
        {
            return
        }

        let _duration = Date().timeIntervalSince(_start)
        updateAverageResponseTime(userId: userId, setId: setId, mode: mode, duration: _duration)
    }


    // processes end session with connection
    public func endSessionWithConnection(database: Connection?, userId: Int, setId: Int, mode: GameMode) //OBJECTIVE ST-1.2
    {
        let _k = key(userId: userId, setId: setId, mode: mode)
        _lock.lock()
        let _start = _activeSessions.removeValue(forKey: _k)
        _lock.unlock()

        guard let _start = _start else
        {
            return
        }


        let _duration = Date().timeIntervalSince(_start)
        updateAverageResponseTimeWithConnection(database: database, userId: userId, setId: setId, mode: mode, duration: _duration)
    }

    // updates average response time
    private func updateAverageResponseTime(userId: Int, setId: Int, mode: GameMode, duration: TimeInterval)
    {
        // make sure database exists first
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return
        }
        do
        {
            let database = try Connection(DatabaseManager.databaseURL.path)
            database.busyTimeout = 5.0
            try database.run("PRAGMA foreign_keys = ON;")

            // figure out which columns to update based on game mode
            let _averageColumn: String
            let _countColumn: String
            switch mode
            {
            case .flashcard:
                _averageColumn = "avg_time_taken_flashcardReview"
                _countColumn = "sessions_count_flashcardReview"

            case .quiz:
                _averageColumn = "avg_time_taken_quiz"
                _countColumn = "sessions_count_quiz"

            case .blocks:
                _averageColumn = "avg_time_taken_blocks"
                _countColumn = "sessions_count_blocks"

            case .memoryLadder:
                _averageColumn = "avg_time_taken_ML"
                _countColumn = "sessions_count_ML"

            case .ticTacToe:
                _averageColumn = "avg_time_taken_TicTacToe"
                _countColumn = "sessions_count_TicTacToe"
            }

            // fetch current values (and row id if present)
            var _rowId: Int64 = 0
            var _oldAvg: Double = 0.0
            var _count: Int64 = 0

            let _selectSql =
                """
                SELECT id, \(_averageColumn), \(_countColumn)
                FROM set_progress
                WHERE user_id=? AND set_id=?
                LIMIT 1;
                """

            let _selectStatement = try database.prepare(_selectSql, userId, setId)
            if let _row = _selectStatement.makeIterator().next()
            {
                if let v = _row[0] as? Int64 { _rowId = v }
                else if let v = _row[0] as? Int { _rowId = Int64(v) }

                if let v = _row[1] as? Double { _oldAvg = v }
                else if let v = _row[1] as? Int64 { _oldAvg = Double(v) }
                else if let v = _row[1] as? Int { _oldAvg = Double(v) }

                if let v = _row[2] as? Int64 { _count = v }
                else if let v = _row[2] as? Int { _count = Int64(v) }
            }

            // create a new record if this is the first time
            if _rowId == 0
            {
                let _nextIdOption = DatabaseManager.nextAvailableId(database: database, table: "set_progress")
                let _nextId: Int64
                if let _value = _nextIdOption
                {
                    _nextId = _value
                }
                else
                {
                    _nextId = 1
                }
                let _insertSql =
                    """
                    INSERT INTO set_progress (id, user_id, set_id, last_reviewed_at, avg_time_taken_flashcardReview, sessions_count_flashcardReview, avg_time_taken_quiz, sessions_count_quiz,
                    avg_time_taken_blocks, sessions_count_blocks, avg_time_taken_ML, sessions_count_ML, avg_time_taken_TicTacToe, sessions_count_TicTacToe)
                    VALUES (?,?,?,strftime('%Y-%m-%dT%H:%M:%fZ','now'),0.0,0,0.0,0,0.0,0,0.0,0,0.0,0);
                    """

                do {
                    _ = try database.run(_insertSql, _nextId, userId, setId)
                }
                catch {
                    _ = error
                }
                // re-fetch after insert
                let _refetchStatement = try database.prepare(_selectSql, userId, setId)
                if let _row = _refetchStatement.makeIterator().next()
                {
                    if let v = _row[0] as? Int64 { _rowId = v }
                    else if let v = _row[0] as? Int { _rowId = Int64(v) }

                    if let v = _row[1] as? Double { _oldAvg = v }
                    else if let v = _row[1] as? Int64 { _oldAvg = Double(v) }
                    else if let v = _row[1] as? Int { _oldAvg = Double(v) }

                    if let v = _row[2] as? Int64 { _count = v }
                    else if let v = _row[2] as? Int { _count = Int64(v) }
                }
            }

            // for memory ladder, only update average time (session counting is handled elsewhere)
            if mode == .memoryLadder
            {
                let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_count + 1)
                let _updateSql =
                    """
                    UPDATE set_progress
                    SET \(_averageColumn)=?, last_reviewed_at=?
                    WHERE id=?;
                    """

                do {
                    _ = try database.run(_updateSql, _newAvg, isoNow(), _rowId)
                }
                catch {
                    _ = error
                }
            }
            else
            {
                // for other game modes, update both average time and session count
                let _newCount = _count + 1
                let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_newCount)

                let _updateSql =
                    """
                    UPDATE set_progress
                    SET \(_averageColumn)=?, \(_countColumn)=?, last_reviewed_at=?
                    WHERE id=?;
                    """

                do {
                    _ = try database.run(_updateSql, _newAvg, _newCount, isoNow(), _rowId)
                }
                catch {
                    _ = error
                }
            }

            // check achievements after session tracking is persisted
            AchievementsService.shared.checkAndUnlock(database: database, userId: userId, setId: setId, mode: mode.rawValue) //OBJECTIVE AC-5.1
        }
        catch
        {
            return
        }
    }

    // updates average response time using existing database connection
    private func updateAverageResponseTimeWithConnection(database: Connection?, userId: Int, setId: Int, mode: GameMode, duration: TimeInterval)
    {
        guard let _database = database
        else
        {
            return
        }

        _database.busyTimeout = 5.0

        let _averageColumn: String
        let _countColumn: String
        switch mode
        {
        case .flashcard:
            _averageColumn = "avg_time_taken_flashcardReview"
            _countColumn = "sessions_count_flashcardReview"
        case .quiz:
            _averageColumn = "avg_time_taken_quiz"
            _countColumn = "sessions_count_quiz"
        case .blocks:
            _averageColumn = "avg_time_taken_blocks"
            _countColumn = "sessions_count_blocks"
        case .memoryLadder:
            _averageColumn = "avg_time_taken_ML"
            _countColumn = "sessions_count_ML"
        case .ticTacToe:
            _averageColumn = "avg_time_taken_TicTacToe"
            _countColumn = "sessions_count_TicTacToe"
        }

        var _oldAvg: Double = 0.0
        var _count: Int64 = 0
        let _selectSql =
            """
            SELECT \(_averageColumn), \(_countColumn)
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """

        let _selectStatement = {
            do {
                return Optional(try _database.prepare(_selectSql, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _selectStatement?.makeIterator().next()
        {
            if let _average = _row[0] as? Double
            {
                _oldAvg = _average
            }
            else if let _average = _row[0] as? Int64
            {
                _oldAvg = Double(_average)
            }
            else if let _average = _row[0] as? Int
            {
                _oldAvg = Double(_average)
            }

            if let _c = _row[1] as? Int64
            {
                _count = _c
            }
            else if let _c = _row[1] as? Int
            {
                _count = Int64(_c)
            }
        }

        // calculate new average
        let _newAvg: Double
        if _count == 0
        {
            _newAvg = duration
        }
        else
        {
            _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_count + 1)
        }
        let _newCount = _count + 1

        let _updateSql =
            """
            UPDATE set_progress
            SET \(_averageColumn)=?, \(_countColumn)=?, last_reviewed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now')
            WHERE user_id=? AND set_id=?;
            """

        do {
            _ = try _database.run(_updateSql, _newAvg, _newCount, userId, setId)
        }
        catch {
            _ = error
        }
        // check achievements after session tracking is persisted
        AchievementsService.shared.checkAndUnlock(database: _database, userId: userId, setId: setId, mode: mode.rawValue)
    }

    // returns an iso8601 formatted timestamp in utc
    private func isoNow() -> String
    {
        let _fmt = DateFormatter()
        _fmt.locale = Locale(identifier: "en_US_POSIX")
        _fmt.timeZone = TimeZone(secondsFromGMT: 0)
        _fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return _fmt.string(from: Date())
    }
}
