import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct QuizSessionSummary {
    let sessionId: Int64
    let questionsTotal: Int
    let questionsCorrect: Int
    let sessionDate: Date
    let duration: TimeInterval?
    let mode: String
}

struct QuizAnalyticsData {
    let totalSessions: Int
    let totalQuestions: Int
    let totalCorrect: Int
    let averageAccuracy: Double
}

struct QuizSessionDetail {
    let sessionId: Int64
    let startedAt: Date
    let endedAt: Date?
    let duration: TimeInterval?
    let questionsTotal: Int
    let questionsCorrect: Int
    let mode: String
    let almostAccepted: Int
    let typedAnswers: Int
}

final class QuizSessionDAO {
    static let shared = QuizSessionDAO()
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
        questionsTotal: Int,
        questionsCorrect: Int,
        mode: String,
        almostAccepted: Int,
        typedAnswers: Int
    ) -> Bool {
        guard let db = db else { return false }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        #if DEBUG
        print("[QuizDAO][INSERT][WITH-DB] user=\(userId) set=\(setId) total=\(questionsTotal) correct=\(questionsCorrect) mode=\(mode) typed=\(typedAnswers)")
        #endif

        let insertSQL = """
            INSERT INTO quiz_sessions 
                (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_text(stmt, 3, (startedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if let endedAtISO { sqlite3_bind_text(stmt, 4, (endedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT) } else { sqlite3_bind_null(stmt, 4) }
            if let durationSec { sqlite3_bind_int64(stmt, 5, sqlite3_int64(durationSec)) } else { sqlite3_bind_null(stmt, 5) }
            sqlite3_bind_int64(stmt, 6, sqlite3_int64(questionsTotal))
            sqlite3_bind_int64(stmt, 7, sqlite3_int64(questionsCorrect))
            sqlite3_bind_text(stmt, 8, (mode as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 9, sqlite3_int64(almostAccepted))
            sqlite3_bind_int64(stmt, 10, sqlite3_int64(typedAnswers))
            let rc = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
            if rc == SQLITE_DONE {
                return true
            } else {
                let err = String(cString: sqlite3_errmsg(db))
                print("[QuizDAO][INSERT][WITH-DB][ERROR] rc=\(rc) err=\(err)")
                return false
            }
        } else {
            let err = String(cString: sqlite3_errmsg(db))
            print("[QuizDAO][PREPARE][WITH-DB][ERROR] err=\(err)")
            return false
        }
    }

    func insertSession(
        userId: Int,
        setId: Int,
        startedAtISO: String,
        endedAtISO: String?,
        durationSec: Int?,
        questionsTotal: Int,
        questionsCorrect: Int,
        mode: String,
        almostAccepted: Int,
        typedAnswers: Int
    ) {
        DatabaseManager.databaseQueue.async {
            do {
                _ = try DatabaseManager.ensureDatabaseExists()
            } catch { return }
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
            defer { sqlite3_close(db) }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            #if DEBUG
            print("[QuizDAO][INSERT][ASYNC] user=\(userId) set=\(setId) total=\(questionsTotal) correct=\(questionsCorrect) mode=\(mode) typed=\(typedAnswers)")
            #endif

            var stmt: OpaquePointer?
            let insertSQL = """
                INSERT INTO quiz_sessions 
                    (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            if sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
                sqlite3_bind_text(stmt, 3, (startedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if let endedAtISO { sqlite3_bind_text(stmt, 4, (endedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT) } else { sqlite3_bind_null(stmt, 4) }
                if let durationSec { sqlite3_bind_int64(stmt, 5, sqlite3_int64(durationSec)) } else { sqlite3_bind_null(stmt, 5) }
                sqlite3_bind_int64(stmt, 6, sqlite3_int64(questionsTotal))
                sqlite3_bind_int64(stmt, 7, sqlite3_int64(questionsCorrect))
                sqlite3_bind_text(stmt, 8, (mode as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(stmt, 9, sqlite3_int64(almostAccepted))
                sqlite3_bind_int64(stmt, 10, sqlite3_int64(typedAnswers))
                let rc = sqlite3_step(stmt)
                if rc != SQLITE_DONE {
                    let err = String(cString: sqlite3_errmsg(db))
                    print("[QuizDAO][INSERT][ASYNC][ERROR] rc=\(rc) err=\(err)")
                }
                sqlite3_finalize(stmt)
            } else {
                let err = String(cString: sqlite3_errmsg(db))
                print("[QuizDAO][PREPARE][ASYNC][ERROR] err=\(err)")
            }
        }
    }

    func getAnalyticsData(userId: Int, setId: Int) -> QuizAnalyticsData? {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return nil }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return nil }
        defer { sqlite3_close(db) }

        let sql = setId == 0 ? """
            SELECT COUNT(1), COALESCE(SUM(questions_total),0), COALESCE(SUM(questions_correct),0)
            FROM quiz_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT COUNT(1), COALESCE(SUM(questions_total),0), COALESCE(SUM(questions_correct),0)
            FROM quiz_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        var stmt: OpaquePointer?
        var totalSessions = 0
        var totalQuestions = 0
        var totalCorrect = 0
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            if sqlite3_step(stmt) == SQLITE_ROW {
                totalSessions = Int(sqlite3_column_int64(stmt, 0))
                totalQuestions = Int(sqlite3_column_int64(stmt, 1))
                totalCorrect = Int(sqlite3_column_int64(stmt, 2))
            }
            sqlite3_finalize(stmt)
        }
        let avgAcc = totalQuestions > 0 ? Double(totalCorrect) / Double(totalQuestions) : 0.0
        return QuizAnalyticsData(totalSessions: totalSessions, totalQuestions: totalQuestions, totalCorrect: totalCorrect, averageAccuracy: avgAcc)
    }

    func getAllSessions(userId: Int, setId: Int) -> [QuizSessionSummary] {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return [] }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return [] }
        defer { sqlite3_close(db) }

        let sql = setId == 0 ? """
            SELECT id, questions_total, questions_correct, started_at, ended_at, duration_sec, mode
            FROM quiz_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """ : """
            SELECT id, questions_total, questions_correct, started_at, ended_at, duration_sec, mode
            FROM quiz_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """
        var stmt: OpaquePointer?
        var sessions: [QuizSessionSummary] = []
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if setId != 0 { sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId)) }
            while sqlite3_step(stmt) == SQLITE_ROW {
                let id = sqlite3_column_int64(stmt, 0)
                let qTotal = Int(sqlite3_column_int64(stmt, 1))
                let qCorrect = Int(sqlite3_column_int64(stmt, 2))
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
                var mode = "multiple_choice"
                if let cstr = sqlite3_column_text(stmt, 6) { mode = String(cString: cstr) }
                sessions.append(QuizSessionSummary(sessionId: id, questionsTotal: qTotal, questionsCorrect: qCorrect, sessionDate: startDate, duration: duration, mode: mode))
            }
            sqlite3_finalize(stmt)
        }
        return sessions
    }

    func getSessionDetail(sessionId: Int64) -> QuizSessionDetail? {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return nil }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return nil }
        defer { sqlite3_close(db) }
        let sql = """
            SELECT started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers
            FROM quiz_sessions WHERE id=?;
        """
        var stmt: OpaquePointer?
        var detail: QuizSessionDetail?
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
                let qTotal = Int(sqlite3_column_int64(stmt, 3))
                let qCorrect = Int(sqlite3_column_int64(stmt, 4))
                var mode = "multiple_choice"
                if let cstr = sqlite3_column_text(stmt, 5) { mode = String(cString: cstr) }
                let almost = Int(sqlite3_column_int64(stmt, 6))
                let typed = Int(sqlite3_column_int64(stmt, 7))
                detail = QuizSessionDetail(sessionId: sessionId, startedAt: startDate, endedAt: endDate, duration: duration, questionsTotal: qTotal, questionsCorrect: qCorrect, mode: mode, almostAccepted: almost, typedAnswers: typed)
            }
            sqlite3_finalize(stmt)
        }
        return detail
    }
}


