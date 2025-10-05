import Foundation
import SQLite3

public enum GameMode: String {
    case flashcard
    case quiz
    case blocks
    case memoryMaze
}

public final class GameSessionTracker {
    public static let shared = GameSessionTracker()
    private init() {}

    // Keyed by "userId-setId-mode"
    private var activeSessions: [String: Date] = [:]
    private let lock = NSLock()

    private func key(userId: Int, setId: Int, mode: GameMode) -> String {
        return "\(userId)-\(setId)-\(mode.rawValue)"
    }

    public func startSession(userId: Int, setId: Int, mode: GameMode) {
        let k = key(userId: userId, setId: setId, mode: mode)
        lock.lock(); defer { lock.unlock() }
        activeSessions[k] = Date()
        #if DEBUG
        print("[GameSessionTracker] Start session user=\(userId) set=\(setId) mode=\(mode.rawValue) at \(isoNow())")
        #endif
    }

    public func endSession(userId: Int, setId: Int, mode: GameMode) {
        let k = key(userId: userId, setId: setId, mode: mode)
        lock.lock()
        let start = activeSessions.removeValue(forKey: k)
        lock.unlock()
        guard let start = start else {
            #if DEBUG
            print("[GameSessionTracker] No active session to end for user=\(userId) set=\(setId) mode=\(mode.rawValue)")
            #endif
            return
        }
        let duration = Date().timeIntervalSince(start)
        updateAverageResponseTime(userId: userId, setId: setId, mode: mode, duration: duration)
    }

    private func updateAverageResponseTime(userId: Int, setId: Int, mode: GameMode, duration: TimeInterval) {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // Ensure a row exists in user_set_progress
        upsertUserSetProgressRow(db: db, userId: userId, setId: setId)

        // Determine column names for this mode
        let avgColumn: String
        let countColumn: String
        switch mode {
        case .flashcard:
            avgColumn = "avg_time_taken_flashcardReview"; countColumn = "sessions_count_flashcardReview"
        case .quiz:
            avgColumn = "avg_time_taken_quiz"; countColumn = "sessions_count_quiz"
        case .blocks:
            avgColumn = "avg_time_taken_blocks"; countColumn = "sessions_count_blocks"
        case .memoryMaze:
            avgColumn = "avg_time_taken_memoryMaze"; countColumn = "sessions_count_memory_maze"
        }

        // Read current avg and count
        var stmt: OpaquePointer?
        var oldAvg: Double = 0.0
        var count: Int64 = 0
        let selectSQL = "SELECT IFNULL(\(avgColumn),0.0), IFNULL(\(countColumn),0) FROM user_set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(stmt) == SQLITE_ROW {
                oldAvg = sqlite3_column_double(stmt, 0)
                count = sqlite3_column_int64(stmt, 1)
            }
            sqlite3_finalize(stmt)
        }

        // Running average: newAvg = (oldAvg * count + duration) / (count + 1)
        let newCount = count + 1
        let newAvg = ((oldAvg * Double(count)) + duration) / Double(newCount)

        let updateSQL = "UPDATE user_set_progress SET \(avgColumn)=?, \(countColumn)=?, last_reviewed_at=? WHERE user_id=? AND set_id=?;"
        if sqlite3_prepare_v2(db, updateSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_double(stmt, 1, newAvg)
            sqlite3_bind_int64(stmt, 2, newCount)
            sqlite3_bind_text(stmt, 3, (isoNow() as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            sqlite3_bind_int64(stmt, 4, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 5, sqlite3_int64(setId))
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        #if DEBUG
        print("[GameSessionTracker] End session user=\(userId) set=\(setId) mode=\(mode.rawValue) duration=\(String(format: "%.2f", duration))s → avg=\(String(format: "%.2f", newAvg))s over \(newCount) session(s)")
        #endif
    }

    private func upsertUserSetProgressRow(db: OpaquePointer?, userId: Int, setId: Int) {
        let nextId = DatabaseManager.nextAvailableId(db: db, table: "user_set_progress") ?? 1
        var stmt: OpaquePointer?
        let insertSQL = """
        INSERT INTO user_set_progress (id, user_id, set_id, last_reviewed_at)
        VALUES (?,?,?,?)
        ON CONFLICT(user_id, set_id) DO UPDATE SET last_reviewed_at=excluded.last_reviewed_at;
        """
        if sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(nextId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(setId))
            sqlite3_bind_text(stmt, 4, (isoNow() as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
    }

    private func isoNow() -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return fmt.string(from: Date())
    }
}
