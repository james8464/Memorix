import Foundation
import SQLite3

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

    // ends a tracked session using an existing database connection to avoid locking conflicts
    public func endSessionWithConnection(db: OpaquePointer?, userId: Int, setId: Int, mode: GameMode)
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
        updateAverageResponseTimeWithConnection(
            db: db,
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

        // Check if set_progress record exists and get current values
        print("[GameSessionTracker] Starting session tracking update - user_id=\(userId), set_id=\(setId), mode=\(mode.rawValue), duration=\(String(format: "%.2f", duration))s")
        print("[GameSessionTracker] Looking for existing set_progress record...")
        print("[GameSessionTracker] Using columns: \(_avgColumn), \(_countColumn)")
        
        var _stmt: OpaquePointer?
        var _rowId: Int64 = 0
        var _oldAvg: Double = 0.0
        var _count: Int64 = 0
        let _selectSql = "SELECT id, IFNULL(\(_avgColumn),0.0), IFNULL(\(_countColumn),0) FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        print("[GameSessionTracker] SELECT SQL: \(_selectSql)")
        
        if sqlite3_prepare_v2(_db, _selectSql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            let stepResult = sqlite3_step(_stmt)
            print("[GameSessionTracker] SELECT step result: \(stepResult) (SQLITE_ROW=\(SQLITE_ROW))")
            
            if stepResult == SQLITE_ROW
            {
                _rowId = sqlite3_column_int64(_stmt, 0)
                _oldAvg = sqlite3_column_double(_stmt, 1)
                _count = sqlite3_column_int64(_stmt, 2)
                print("[GameSessionTracker] Found existing record - rowId=\(_rowId), oldAvg=\(String(format: "%.2f", _oldAvg)), count=\(_count)")
            } else {
                print("[GameSessionTracker] No existing record found - will create new one")
            }
            sqlite3_finalize(_stmt)
        } else {
            let error = String(cString: sqlite3_errmsg(_db))
            print("[GameSessionTracker ERROR] Failed to prepare SELECT: \(error)")
        }

        // Create new record if it doesn't exist (following flashcard_progress pattern)
        if _rowId == 0
        {
            print("[GameSessionTracker] Creating new set_progress record...")
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "set_progress") ?? 1
            print("[GameSessionTracker] Using nextId=\(_nextId) for new record")
            let _insertSql = """
            INSERT INTO set_progress (id, user_id, set_id, last_reviewed_at, avg_time_taken_flashcardReview, sessions_count_flashcardReview, avg_time_taken_quiz, sessions_count_quiz, avg_time_taken_blocks, sessions_count_blocks, avg_time_taken_ML, sessions_count_ML, avg_time_taken_TicTacToe, sessions_count_TicTacToe)
            VALUES (?,?,?,strftime('%Y-%m-%dT%H:%M:%fZ','now'),0.0,0,0.0,0,0.0,0,0.0,0,0.0,0);
            """
            print("[GameSessionTracker] INSERT SQL: \(_insertSql)")
            if sqlite3_prepare_v2(_db, _insertSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _nextId)
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
                let result = sqlite3_step(_stmt)
                print("[GameSessionTracker] INSERT result=\(result) (SQLITE_DONE=\(SQLITE_DONE), SQLITE_CONSTRAINT=\(SQLITE_CONSTRAINT))")
                if result != SQLITE_DONE {
                    let error = String(cString: sqlite3_errmsg(_db))
                    print("[GameSessionTracker ERROR] INSERT failed with error: \(error)")
                }
                sqlite3_finalize(_stmt)
            } else {
                let error = String(cString: sqlite3_errmsg(_db))
                print("[GameSessionTracker ERROR] Failed to prepare INSERT: \(error)")
            }
            // Re-fetch the record to get the ID and current values
            print("[GameSessionTracker] Re-fetching record after creation...")
            if sqlite3_prepare_v2(_db, _selectSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _rowId = sqlite3_column_int64(_stmt, 0)
                    _oldAvg = sqlite3_column_double(_stmt, 1)
                    _count = sqlite3_column_int64(_stmt, 2)
                    print("[GameSessionTracker] Re-fetch successful - rowId=\(_rowId), oldAvg=\(String(format: "%.2f", _oldAvg)), count=\(_count)")
                } else {
                    print("[GameSessionTracker ERROR] Re-fetch failed - no row found")
                }
                sqlite3_finalize(_stmt)
            } else {
                let error = String(cString: sqlite3_errmsg(_db))
                print("[GameSessionTracker ERROR] Failed to prepare re-fetch SELECT: \(error)")
            }
        }
        guard _rowId != 0 else { 
            print("[GameSessionTracker ERROR] No valid rowId, aborting update")
            return 
        }

        // For Memory Ladder, only update average time - session counting is handled by LadderSessionDAO
        if mode == .memoryLadder
        {
            let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_count + 1)
            print("[GameSessionTracker] Memory Ladder mode - updating avg_time only: oldAvg=\(String(format: "%.2f", _oldAvg)), count=\(_count), duration=\(String(format: "%.2f", duration)), newAvg=\(String(format: "%.2f", _newAvg))")
            let _updateSql = "UPDATE set_progress SET \(_avgColumn)=?, last_reviewed_at=? WHERE id=?;"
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
                sqlite3_bind_int64(_stmt, 3, _rowId)
                let result = sqlite3_step(_stmt)
                print("[GameSessionTracker] Memory Ladder UPDATE result=\(result) (SQLITE_DONE=\(SQLITE_DONE))")
                sqlite3_finalize(_stmt)
            } else {
                let error = String(cString: sqlite3_errmsg(_db))
                print("[GameSessionTracker ERROR] Failed to prepare Memory Ladder UPDATE: \(error)")
            }
        }
        else
        {
            // For other game modes, update both average time and session count
            let _newCount = _count + 1
            let _newAvg = ((_oldAvg * Double(_count)) + duration) / Double(_newCount)
            print("[GameSessionTracker] \(mode.rawValue) mode - updating avg_time and session_count: oldAvg=\(String(format: "%.2f", _oldAvg)), oldCount=\(_count), duration=\(String(format: "%.2f", duration)), newAvg=\(String(format: "%.2f", _newAvg)), newCount=\(_newCount)")

            let _updateSql = "UPDATE set_progress SET \(_avgColumn)=?, \(_countColumn)=?, last_reviewed_at=? WHERE id=?;"
            print("[GameSessionTracker] UPDATE SQL: \(_updateSql)")
            print("[GameSessionTracker] UPDATE parameters: newAvg=\(String(format: "%.2f", _newAvg)), newCount=\(_newCount), rowId=\(_rowId)")
            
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
                sqlite3_bind_int64(_stmt, 4, _rowId)
                let result = sqlite3_step(_stmt)
                print("[GameSessionTracker] \(mode.rawValue) UPDATE result=\(result) (SQLITE_DONE=\(SQLITE_DONE))")
                if result != SQLITE_DONE {
                    let error = String(cString: sqlite3_errmsg(_db))
                    print("[GameSessionTracker ERROR] UPDATE failed with error: \(error)")
                }
                sqlite3_finalize(_stmt)
            } else {
                let error = String(cString: sqlite3_errmsg(_db))
                print("[GameSessionTracker ERROR] Failed to prepare \(mode.rawValue) UPDATE: \(error)")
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

        // evaluate achievements after session tracking is persisted
        AchievementsService.shared.checkAndUnlock(
            db: _db,
            userId: userId,
            setId: setId,
            mode: mode.rawValue
        )
    }

    // updates the running average response time using an existing database connection
    private func updateAverageResponseTimeWithConnection(
        db: OpaquePointer?,
        userId: Int,
        setId: Int,
        mode: GameMode,
        duration: TimeInterval
    )
    {
        guard let _db = db else {
            print("[GameSessionTracker ERROR] No database connection provided")
            return
        }

        // Set busy timeout to handle locking gracefully
        sqlite3_busy_timeout(_db, 5000) // 5 second timeout
        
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

        print("[GameSessionTracker] ROBUST UPDATE - user_id=\(userId), set_id=\(setId), mode=\(mode.rawValue), duration=\(String(format: "%.2f", duration))s")

        // Use UPSERT pattern to handle both INSERT and UPDATE cases
        let _upsertSql = """
        INSERT INTO set_progress (
            user_id, set_id, last_reviewed_at,
            \(_avgColumn), \(_countColumn),
            avg_time_taken_flashcardReview, sessions_count_flashcardReview,
            avg_time_taken_quiz, sessions_count_quiz,
            avg_time_taken_blocks, sessions_count_blocks,
            avg_time_taken_ML, sessions_count_ML,
            avg_time_taken_TicTacToe, sessions_count_TicTacToe
        ) VALUES (?,?,strftime('%Y-%m-%dT%H:%M:%fZ','now'),?,1,0.0,0,0.0,0,0.0,0,0.0,0,0.0,0)
        ON CONFLICT(user_id, set_id) DO UPDATE SET
            \(_avgColumn) = CASE 
                WHEN \(_countColumn) = 0 THEN excluded.\(_avgColumn)
                ELSE ((\(_avgColumn) * \(_countColumn)) + excluded.\(_avgColumn)) / (\(_countColumn) + 1)
            END,
            \(_countColumn) = \(_countColumn) + 1,
            last_reviewed_at = excluded.last_reviewed_at;
        """
        
        print("[GameSessionTracker] ROBUST UPSERT SQL: \(_upsertSql)")
        
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _upsertSql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_double(_stmt, 3, duration)
            
            let result = sqlite3_step(_stmt)
            print("[GameSessionTracker] ROBUST UPSERT result=\(result) (SQLITE_DONE=\(SQLITE_DONE))")
            
            if result != SQLITE_DONE {
                let error = String(cString: sqlite3_errmsg(_db))
                print("[GameSessionTracker ERROR] ROBUST UPSERT failed: \(error)")
            } else {
                print("[GameSessionTracker] SUCCESS! Session tracking updated")
            }
            
            sqlite3_finalize(_stmt)
        } else {
            let error = String(cString: sqlite3_errmsg(_db))
            print("[GameSessionTracker ERROR] Failed to prepare ROBUST UPSERT: \(error)")
        }

        #if DEBUG
        print(
            "[GameSessionTracker] End session user=\(userId) set=\(setId) " +
            "mode=\(mode.rawValue) duration=\(String(format: "%.2f", duration))s"
        )
        #endif

        // Check achievements after session tracking is persisted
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
