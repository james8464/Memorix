import Foundation
import SQLite3

public enum GameMode: String
{
    case flashcard
    case quiz
    case blocks
    case memoryLadder
    case ticTacToe
    case testing
}

public final class GameSessionTracker
{
    public static let shared = GameSessionTracker()

    private init() {}

    // Keyed by "userId-setId-mode"
    private var _activeSessions: [String: Date] = [:]
    private let _lock = NSLock()

    // builds a unique key for a user, set, and mode
    private func key(userId: Int, setId: Int, mode: GameMode) -> String
    {
        "\(userId)-\(setId)-\(mode.rawValue)"
    }

    // starts tracking a session for a user and set in a given mode
    public func startSession(userId: Int, setId: Int, mode: GameMode)
    {
        let _k = key(userId: userId, setId: setId, mode: mode)
        _lock.lock()
        defer { _lock.unlock() }
        _activeSessions[_k] = Date()
        #if DEBUG
        print(
            "[GameSessionTracker] Start session user=\(userId) set=\(setId) " +
            "mode=\(mode.rawValue) at \(isoNow())"
        )
        #endif
    }

    // ends a tracked session and updates average response time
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

    // updates the running average response time for a user and set
    private func updateAverageResponseTime(
        userId: Int,
        setId: Int,
        mode: GameMode,
        duration: TimeInterval
    )
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        _ = sqlite3_exec(
            _db,
            "PRAGMA foreign_keys = ON;",
            nil,
            nil,
            nil
        )

        upsertUserSetProgressRow(db: _db, userId: userId, setId: setId)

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
            _avgColumn = "avg_time_taken_TTT"
            _countColumn = "sessions_count_TTT"
        case .testing:
            _avgColumn = "avg_time_taken_testing"
            _countColumn = "sessions_count_testing"
        }

        var _stmt: OpaquePointer?
        var _oldAvg: Double = 0.0
        var _count: Int64 = 0
        let _selectSql = "SELECT IFNULL(\(_avgColumn),0.0), IFNULL(\(_countColumn),0) FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, _selectSql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _oldAvg = sqlite3_column_double(_stmt, 0)
                _count = sqlite3_column_int64(_stmt, 1)
            }
            sqlite3_finalize(_stmt)
        }

        // For Memory Ladder, only update average time - session counting is handled by LadderSessionDAO
        if mode == .memoryLadder
        {
            let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_count + 1)
            let _updateSql = "UPDATE set_progress SET \(_avgColumn)=?, last_reviewed_at=? WHERE user_id=? AND set_id=?;"
            if sqlite3_prepare_v2(_db, _updateSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_double(_stmt, 1, _newAvg)
                sqlite3_bind_text(
                    _stmt,
                    2,
                    (isoNow() as NSString).utf8String,
                    -1,
                    unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                )
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 4, sqlite3_int64(setId))
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }
        else
        {
            // For other game modes, update both average time and session count
            let _newCount = _count + 1
            let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_newCount)

            let _updateSql = "UPDATE set_progress SET \(_avgColumn)=?, \(_countColumn)=?, last_reviewed_at=? WHERE user_id=? AND set_id=?;"
            if sqlite3_prepare_v2(_db, _updateSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_double(_stmt, 1, _newAvg)
                sqlite3_bind_int64(_stmt, 2, _newCount)
                sqlite3_bind_text(
                    _stmt,
                    3,
                    (isoNow() as NSString).utf8String,
                    -1,
                    unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                )
                sqlite3_bind_int64(_stmt, 4, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 5, sqlite3_int64(setId))
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }

        #if DEBUG
        if mode == .memoryLadder
        {
            let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_count + 1)
            print(
                "[GameSessionTracker] End session user=\(userId) set=\(setId) " +
                "mode=\(mode.rawValue) duration=\(String(format: "%.2f", duration))s → " +
                "avg=\(String(format: "%.2f", _newAvg))s (session count handled by LadderSessionDAO)"
            )
        }
        else
        {
            let _newCount = _count + 1
            let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_newCount)
            print(
                "[GameSessionTracker] End session user=\(userId) set=\(setId) " +
                "mode=\(mode.rawValue) duration=\(String(format: "%.2f", duration))s → " +
                "avg=\(String(format: "%.2f", _newAvg))s over \(_newCount) session(s)"
            )
        }
        #endif
    }

    // ensures a set_progress row exists for this user and set
    private func upsertUserSetProgressRow(db: OpaquePointer?, userId: Int, setId: Int)
    {
        let _nextId = DatabaseManager.nextAvailableId(
            db: db,
            table: "set_progress"
        ) ?? 1
        var _stmt: OpaquePointer?
        let _insertSql = """
        INSERT INTO set_progress (id, user_id, set_id, last_reviewed_at)
        VALUES (?,?,?,?)
        ON CONFLICT(user_id, set_id) DO UPDATE SET last_reviewed_at=excluded.last_reviewed_at;
        """
        if sqlite3_prepare_v2(db, _insertSql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
            sqlite3_bind_text(
                _stmt,
                4,
                (isoNow() as NSString).utf8String,
                -1,
                unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            )
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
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
