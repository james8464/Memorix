import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct FRSessionSummary {
    let sessionId: Int64
    let cardsReviewed: Int
    let correct: Int
    let sessionDate: Date
    let duration: TimeInterval?
}

struct FRAnalyticsData {
    let totalSessions: Int
    let totalReviewed: Int
    let totalCorrect: Int
    let averageAccuracy: Double
}

struct FRSessionDetail {
    let sessionId: Int64
    let startedAt: Date
    let endedAt: Date?
    let duration: TimeInterval?
    let cardsReviewed: Int
    let correct: Int
    let incorrect: Int
    let avgDifficulty: Double
    let scheduledTomorrow: Int
}

final class FRSessionDAO {
    static let shared = FRSessionDAO()
    private init() {}

    // Insert using an existing open DB connection (same transaction/connection as caller)
    @discardableResult
    func insertSessionWithConnection(
        db: OpaquePointer?,
        userId: Int,
        setId: Int,
        startedAtISO: String,
        endedAtISO: String?,
        durationSec: Int?,
        cardsReviewed: Int,
        correct: Int,
        incorrect: Int,
        avgDifficulty: Double,
        scheduledTomorrow: Int
    ) -> Bool {
        guard let db = db else { return false }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var stmt: OpaquePointer?
        let sql = """
            INSERT INTO flashcard_review_sessions
                (user_id, set_id, started_at, ended_at, duration_sec, cards_reviewed, correct, incorrect, avg_difficulty, scheduled_tomorrow)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_text(stmt, 3, (startedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if let endedAtISO { sqlite3_bind_text(stmt, 4, (endedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT) } else { sqlite3_bind_null(stmt, 4) }
            if let durationSec { sqlite3_bind_int64(stmt, 5, sqlite3_int64(durationSec)) } else { sqlite3_bind_null(stmt, 5) }
            sqlite3_bind_int64(stmt, 6, sqlite3_int64(cardsReviewed))
            sqlite3_bind_int64(stmt, 7, sqlite3_int64(correct))
            sqlite3_bind_int64(stmt, 8, sqlite3_int64(incorrect))
            sqlite3_bind_double(stmt, 9, avgDifficulty)
            sqlite3_bind_int64(stmt, 10, sqlite3_int64(scheduledTomorrow))
            let rc = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
            return rc == SQLITE_DONE
        }
        return false
    }
    
    func insertSession(
        userId: Int,
        setId: Int,
        startedAtISO: String,
        endedAtISO: String?,
        durationSec: Int?,
        cardsReviewed: Int,
        correct: Int,
        incorrect: Int,
        avgDifficulty: Double,
        scheduledTomorrow: Int
    ) {
        DatabaseManager.databaseQueue.async {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
            defer { sqlite3_close(db) }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            _ = self.insertSessionWithConnection(
                db: db,
                userId: userId,
                setId: setId,
                startedAtISO: startedAtISO,
                endedAtISO: endedAtISO,
                durationSec: durationSec,
                cardsReviewed: cardsReviewed,
                correct: correct,
                incorrect: incorrect,
                avgDifficulty: avgDifficulty,
                scheduledTomorrow: scheduledTomorrow
            )
        }
    }

    func getAnalyticsData(userId: Int, setId: Int) -> FRAnalyticsData? {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return nil }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return nil }
        defer { sqlite3_close(db) }
        let sql = setId == 0 ? """
            SELECT COUNT(1), COALESCE(SUM(cards_reviewed),0), COALESCE(SUM(correct),0)
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT COUNT(1), COALESCE(SUM(cards_reviewed),0), COALESCE(SUM(correct),0)
            FROM flashcard_review_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        var stmt: OpaquePointer?
        var totalSessions = 0
        var totalReviewed = 0
        var totalCorrect = 0
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            if sqlite3_step(stmt) == SQLITE_ROW {
                totalSessions = Int(sqlite3_column_int64(stmt, 0))
                totalReviewed = Int(sqlite3_column_int64(stmt, 1))
                totalCorrect = Int(sqlite3_column_int64(stmt, 2))
            }
            sqlite3_finalize(stmt)
        }
        let avgAcc = totalReviewed > 0 ? Double(totalCorrect) / Double(totalReviewed) : 0.0
        return FRAnalyticsData(totalSessions: totalSessions, totalReviewed: totalReviewed, totalCorrect: totalCorrect, averageAccuracy: avgAcc)
    }

    func getAllSessions(userId: Int, setId: Int) -> [FRSessionSummary] {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return [] }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return [] }
        defer { sqlite3_close(db) }
        let sql = setId == 0 ? """
            SELECT id, cards_reviewed, correct, started_at, ended_at
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """ : """
            SELECT id, cards_reviewed, correct, started_at, ended_at
            FROM flashcard_review_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """
        var stmt: OpaquePointer?
        var sessions: [FRSessionSummary] = []
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            while sqlite3_step(stmt) == SQLITE_ROW {
                let id = sqlite3_column_int64(stmt, 0)
                let reviewed = Int(sqlite3_column_int64(stmt, 1))
                let correct = Int(sqlite3_column_int64(stmt, 2))
                var startDate = Date()
                if let cstr = sqlite3_column_text(stmt, 3) {
                    let s = String(cString: cstr)
                    if let d = ISO8601DateFormatter().date(from: s) { startDate = d }
                }
                var endDate: Date?
                if let cstr = sqlite3_column_text(stmt, 4) {
                    let s = String(cString: cstr)
                    endDate = ISO8601DateFormatter().date(from: s)
                }
                var duration: TimeInterval?
                if let end = endDate { duration = end.timeIntervalSince(startDate) }
                sessions.append(FRSessionSummary(sessionId: id, cardsReviewed: reviewed, correct: correct, sessionDate: startDate, duration: duration))
            }
            sqlite3_finalize(stmt)
        }
        return sessions
    }

    func getSessionDetail(sessionId: Int64) -> FRSessionDetail? {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return nil }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return nil }
        defer { sqlite3_close(db) }
        let sql = """
            SELECT started_at, ended_at, duration_sec, cards_reviewed, correct, incorrect, avg_difficulty, scheduled_tomorrow
            FROM flashcard_review_sessions WHERE id=?;
        """
        var stmt: OpaquePointer?
        var detail: FRSessionDetail?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sessionId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                var startDate = Date()
                if let cstr = sqlite3_column_text(stmt, 0) {
                    let s = String(cString: cstr)
                    if let d = ISO8601DateFormatter().date(from: s) { startDate = d }
                }
                var endDate: Date?
                if let cstr = sqlite3_column_text(stmt, 1) {
                    let s = String(cString: cstr)
                    endDate = ISO8601DateFormatter().date(from: s)
                }
                var duration: TimeInterval?
                if let end = endDate { duration = end.timeIntervalSince(startDate) }
                let reviewed = Int(sqlite3_column_int64(stmt, 3))
                let correct = Int(sqlite3_column_int64(stmt, 4))
                let incorrect = Int(sqlite3_column_int64(stmt, 5))
                let avgDiff = sqlite3_column_double(stmt, 6)
                let tomorrow = Int(sqlite3_column_int64(stmt, 7))
                detail = FRSessionDetail(sessionId: sessionId, startedAt: startDate, endedAt: endDate, duration: duration, cardsReviewed: reviewed, correct: correct, incorrect: incorrect, avgDifficulty: avgDiff, scheduledTomorrow: tomorrow)
            }
            sqlite3_finalize(stmt)
        }
        return detail
    }
}


