// humanised

import Foundation
import SQLite

public enum GameMode: String
{
    case flashcard
    case quiz
    case blocks
    case memoryLadder
    case ticTacToe
}

public final class GameSessionTracker
{
    public static let shared = GameSessionTracker()

    private init() {}

    private var _activeSessions: [String: Date] = [:]
    private let _lock = NSLock()

    private func key(userId: Int, setId: Int, mode: GameMode) -> String
    {
        return "\(userId)-\(setId)-\(mode.rawValue)"
    }

    public func startSession(userId: Int, setId: Int, mode: GameMode)
    {
        let _k = key(userId: userId, setId: setId, mode: mode)
        _lock.lock()
        defer { _lock.unlock() }
        _activeSessions[_k] = Date()
    }

    public func endSession(userId: Int, setId: Int, mode: GameMode)
    {
        let _k = key(userId: userId, setId: setId, mode: mode)
        _lock.lock()
        let _start = _activeSessions.removeValue(forKey: _k)
        _lock.unlock()
        
        guard let _start else
        {
            #if DEBUG
            print(
                "[GameSessionTracker] No active session to end for user=\(userId) " +
                "set=\(setId) mode=\(mode.rawValue)"
            )
            #endif
            return
        }
        
        let _duration = Date().timeIntervalSince(_start)
        updateAverageResponseTime(
            userId: userId,
            setId: setId,
            mode: mode,
            duration: _duration
        )
    }

    // SQLite.swift: Converted to use Connection? instead of OpaquePointer?
    // use this when you already have a db connection open
    public func endSessionWithConnection(db: Connection?, userId: Int, setId: Int, mode: GameMode)
    {
        let _k = key(userId: userId, setId: setId, mode: mode)
        _lock.lock()
        let _start = _activeSessions.removeValue(forKey: _k)
        _lock.unlock()
        
        guard let _start else
        {
            return
        }
        
        let _duration = Date().timeIntervalSince(_start)
        updateAverageResponseTimeWithConnection(
            db: db,
            userId: userId,
            setId: setId,
            mode: mode,
            duration: _duration
        )
    }

    private func updateAverageResponseTime(
        userId: Int,
        setId: Int,
        mode: GameMode,
        duration: TimeInterval
    )
    {
        // make sure db exists first
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            db.busyTimeout = 5.0
            try db.run("PRAGMA foreign_keys = ON;")

            // figure out which columns to update based on game mode
            let _avgColumn: String
            let _countColumn: String
            switch mode
            {
            case .flashcard:
                _avgColumn = "avg_time_taken_flashcardReview"
                _countColumn = "sessions_count_flashcardReview"

            case .quiz:
                _avgColumn = "avg_time_taken_quiz"
                _countColumn = "sessions_count_quiz"

            case .blocks:
                _avgColumn = "avg_time_taken_blocks"
                _countColumn = "sessions_count_blocks"

            case .memoryLadder:
                _avgColumn = "avg_time_taken_ML"
                _countColumn = "sessions_count_ML"

            case .ticTacToe:
                _avgColumn = "avg_time_taken_TicTacToe"
                _countColumn = "sessions_count_TicTacToe"
            }

            // fetch current values (and row id if present)
            var _rowId: Int64 = 0
            var _oldAvg: Double = 0.0
            var _count: Int64 = 0

            let _selectSql = "SELECT id, \(_avgColumn), \(_countColumn) FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
            let _selectStmt = try db.prepare(_selectSql, userId, setId)
            if let _row = _selectStmt.makeIterator().next()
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
                let _nextId = DatabaseManager.nextAvailableId(db: db, table: "set_progress") ?? 1
                let _insertSql = """
                INSERT INTO set_progress (id, user_id, set_id, last_reviewed_at, avg_time_taken_flashcardReview, sessions_count_flashcardReview, avg_time_taken_quiz, sessions_count_quiz, avg_time_taken_blocks, sessions_count_blocks, avg_time_taken_ML, sessions_count_ML, avg_time_taken_TicTacToe, sessions_count_TicTacToe)
                VALUES (?,?,?,strftime('%Y-%m-%dT%H:%M:%fZ','now'),0.0,0,0.0,0,0.0,0,0.0,0,0.0,0);
                """
                _ = try? db.run(_insertSql, _nextId, userId, setId)

                // re-fetch after insert
                let _refetchStmt = try db.prepare(_selectSql, userId, setId)
                if let _row = _refetchStmt.makeIterator().next()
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

            guard _rowId != 0 else
            {
                return
            }

            // for memory ladder, only update average time (session counting is handled elsewhere)
            if mode == .memoryLadder
            {
                let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_count + 1)
                let _updateSql = "UPDATE set_progress SET \(_avgColumn)=?, last_reviewed_at=? WHERE id=?;"
                _ = try? db.run(_updateSql, _newAvg, isoNow(), _rowId)
            }
            else
            {
                // for other game modes, update both average time and session count
                let _newCount = _count + 1
                let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_newCount)

                let _updateSql = "UPDATE set_progress SET \(_avgColumn)=?, \(_countColumn)=?, last_reviewed_at=? WHERE id=?;"
                _ = try? db.run(_updateSql, _newAvg, _newCount, isoNow(), _rowId)
            }

            // check achievements after session tracking is persisted
            AchievementsService.shared.checkAndUnlock(
                db: db,
                userId: userId,
                setId: setId,
                mode: mode.rawValue
            )
        }
        catch
        {
            return
        }
    }

    // updates the running average response time using an existing database connection
    // SQLite.swift: Converted to use Connection? and db.prepare()/db.run()
    private func updateAverageResponseTimeWithConnection(
        db: Connection?,
        userId: Int,
        setId: Int,
        mode: GameMode,
        duration: TimeInterval
    )
    {
        guard let _db = db
        else
        {
            return
        }

        // SQLite.swift: Set busy timeout (replaces sqlite3_busy_timeout)
        _db.busyTimeout = 5.0
        
        let _avgColumn: String
        let _countColumn: String
        switch mode
        {
        case .flashcard:
            _avgColumn = "avg_time_taken_flashcardReview"
            _countColumn = "sessions_count_flashcardReview"
        case .quiz:
            _avgColumn = "avg_time_taken_quiz"
            _countColumn = "sessions_count_quiz"
        case .blocks:
            _avgColumn = "avg_time_taken_blocks"
            _countColumn = "sessions_count_blocks"
        case .memoryLadder:
            _avgColumn = "avg_time_taken_ML"
            _countColumn = "sessions_count_ML"
        case .ticTacToe:
            _avgColumn = "avg_time_taken_TicTacToe"
            _countColumn = "sessions_count_TicTacToe"
        }

        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // fetch current values
        var _oldAvg: Double = 0.0
        var _count: Int64 = 0
        let _selectSql = "SELECT \(_avgColumn), \(_countColumn) FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _selectStmt = try? _db.prepare(_selectSql, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_double/sqlite3_column_int64)
            if let _avg = _row[0] as? Double
            {
                _oldAvg = _avg
            }
            else if let _avg = _row[0] as? Int64
            {
                _oldAvg = Double(_avg)
            }
            else if let _avg = _row[0] as? Int
            {
                _oldAvg = Double(_avg)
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
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // update existing record
        let _updateSql = "UPDATE set_progress SET \(_avgColumn)=?, \(_countColumn)=?, last_reviewed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE user_id=? AND set_id=?;"
        _ = try? _db.run(_updateSql, _newAvg, _newCount, userId, setId)

        // check achievements after session tracking is persisted
        AchievementsService.shared.checkAndUnlock(
            db: _db,
            userId: userId,
            setId: setId,
            mode: mode.rawValue
        )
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
