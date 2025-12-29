// humanised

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
    ) -> Bool
    {
        guard let _db = db else
        {
            return false
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        #if DEBUG
        print("[QuizDAO][INSERT][WITH-DB] user=\(userId) set=\(setId) total=\(questionsTotal) correct=\(questionsCorrect) mode=\(mode) typed=\(typedAnswers)")
        #endif

        let _insertSQL = """
            INSERT INTO quiz_sessions 
                (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _insertSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_text(_stmt, 3, (startedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if let endedAtISO
            {
                sqlite3_bind_text(_stmt, 4, (endedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }
            else
            {
                sqlite3_bind_null(_stmt, 4)
            }
            if let durationSec
            {
                sqlite3_bind_int64(_stmt, 5, sqlite3_int64(durationSec))
            }
            else
            {
                sqlite3_bind_null(_stmt, 5)
            }
            sqlite3_bind_int64(_stmt, 6, sqlite3_int64(questionsTotal))
            sqlite3_bind_int64(_stmt, 7, sqlite3_int64(questionsCorrect))
            sqlite3_bind_text(_stmt, 8, (mode as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 9, sqlite3_int64(almostAccepted))
            sqlite3_bind_int64(_stmt, 10, sqlite3_int64(typedAnswers))
            let _rc = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
            if _rc == SQLITE_DONE
            {
                return true
            }
            else
            {
                let _err = String(cString: sqlite3_errmsg(_db))
                print("[QuizDAO][INSERT][WITH-DB][ERROR] rc=\(_rc) err=\(_err)")
                return false
            }
        }
        else
        {
            let _err = String(cString: sqlite3_errmsg(_db))
            print("[QuizDAO][PREPARE][WITH-DB][ERROR] err=\(_err)")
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
    )
    {
        DatabaseManager.databaseQueue.async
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
                sqlite3_close(_db)
            }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            #if DEBUG
            print("[QuizDAO][INSERT][ASYNC] user=\(userId) set=\(setId) total=\(questionsTotal) correct=\(questionsCorrect) mode=\(mode) typed=\(typedAnswers)")
            #endif

            var _stmt: OpaquePointer?
            let _insertSQL = """
                INSERT INTO quiz_sessions 
                    (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            if sqlite3_prepare_v2(_db, _insertSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
                sqlite3_bind_text(_stmt, 3, (startedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if let endedAtISO
                {
                    sqlite3_bind_text(_stmt, 4, (endedAtISO as NSString).utf8String, -1, SQLITE_TRANSIENT)
                }
                else
                {
                    sqlite3_bind_null(_stmt, 4)
                }
                if let durationSec
                {
                    sqlite3_bind_int64(_stmt, 5, sqlite3_int64(durationSec))
                }
                else
                {
                    sqlite3_bind_null(_stmt, 5)
                }
                sqlite3_bind_int64(_stmt, 6, sqlite3_int64(questionsTotal))
                sqlite3_bind_int64(_stmt, 7, sqlite3_int64(questionsCorrect))
                sqlite3_bind_text(_stmt, 8, (mode as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(_stmt, 9, sqlite3_int64(almostAccepted))
                sqlite3_bind_int64(_stmt, 10, sqlite3_int64(typedAnswers))
                let _rc = sqlite3_step(_stmt)
                if _rc != SQLITE_DONE
                {
                    let _err = String(cString: sqlite3_errmsg(_db))
                    print("[QuizDAO][INSERT][ASYNC][ERROR] rc=\(_rc) err=\(_err)")
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _err = String(cString: sqlite3_errmsg(_db))
                print("[QuizDAO][PREPARE][ASYNC][ERROR] err=\(_err)")
            }
        }
    }

    func getAnalyticsData(userId: Int, setId: Int) -> QuizAnalyticsData?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return nil
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return nil
        }
        defer
        {
            sqlite3_close(_db)
        }

        let _sql = setId == 0 ? """
            SELECT COUNT(1), COALESCE(SUM(questions_total),0), COALESCE(SUM(questions_correct),0)
            FROM quiz_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT COUNT(1), COALESCE(SUM(questions_total),0), COALESCE(SUM(questions_correct),0)
            FROM quiz_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        var _stmt: OpaquePointer?
        var _totalSessions = 0
        var _totalQuestions = 0
        var _totalCorrect = 0
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _totalSessions = Int(sqlite3_column_int64(_stmt, 0))
                _totalQuestions = Int(sqlite3_column_int64(_stmt, 1))
                _totalCorrect = Int(sqlite3_column_int64(_stmt, 2))
            }
            sqlite3_finalize(_stmt)
        }
        let _avgAcc = _totalQuestions > 0 ? Double(_totalCorrect) / Double(_totalQuestions) : 0.0
        return QuizAnalyticsData(totalSessions: _totalSessions, totalQuestions: _totalQuestions, totalCorrect: _totalCorrect, averageAccuracy: _avgAcc)
    }

    func getAllSessions(userId: Int, setId: Int) -> [QuizSessionSummary]
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return []
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return []
        }
        defer
        {
            sqlite3_close(_db)
        }

        let _sql = setId == 0 ? """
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
        var _stmt: OpaquePointer?
        var _sessions: [QuizSessionSummary] = []
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _id = sqlite3_column_int64(_stmt, 0)
                let _qTotal = Int(sqlite3_column_int64(_stmt, 1))
                let _qCorrect = Int(sqlite3_column_int64(_stmt, 2))
                var _startDate = Date()
                if let _cstr = sqlite3_column_text(_stmt, 3)
                {
                    let _s = String(cString: _cstr)
                    if let _d = ISO8601DateFormatter().date(from: _s)
                    {
                        _startDate = _d
                    }
                }
                var _endDate: Date?
                if let _cstr = sqlite3_column_text(_stmt, 4)
                {
                    let _s = String(cString: _cstr)
                    _endDate = ISO8601DateFormatter().date(from: _s)
                }
                var _duration: TimeInterval?
                if let _end = _endDate
                {
                    _duration = _end.timeIntervalSince(_startDate)
                }
                var _mode = "multiple_choice"
                if let _cstr = sqlite3_column_text(_stmt, 6)
                {
                    _mode = String(cString: _cstr)
                }
                _sessions.append(QuizSessionSummary(sessionId: _id, questionsTotal: _qTotal, questionsCorrect: _qCorrect, sessionDate: _startDate, duration: _duration, mode: _mode))
            }
            sqlite3_finalize(_stmt)
        }
        return _sessions
    }

    func getSessionDetail(sessionId: Int64) -> QuizSessionDetail?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return nil
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return nil
        }
        defer
        {
            sqlite3_close(_db)
        }
        let _sql = """
            SELECT started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers
            FROM quiz_sessions WHERE id=?;
        """
        var _stmt: OpaquePointer?
        var _detail: QuizSessionDetail?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sessionId)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                var _startDate = Date()
                if let _cstr = sqlite3_column_text(_stmt, 0)
                {
                    let _s = String(cString: _cstr)
                    if let _d = ISO8601DateFormatter().date(from: _s)
                    {
                        _startDate = _d
                    }
                }
                var _endDate: Date?
                if let _cstr = sqlite3_column_text(_stmt, 1)
                {
                    let _s = String(cString: _cstr)
                    _endDate = ISO8601DateFormatter().date(from: _s)
                }
                var _duration: TimeInterval?
                if let _end = _endDate
                {
                    _duration = _end.timeIntervalSince(_startDate)
                }
                let _qTotal = Int(sqlite3_column_int64(_stmt, 3))
                let _qCorrect = Int(sqlite3_column_int64(_stmt, 4))
                var _mode = "multiple_choice"
                if let _cstr = sqlite3_column_text(_stmt, 5)
                {
                    _mode = String(cString: _cstr)
                }
                let _almost = Int(sqlite3_column_int64(_stmt, 6))
                let _typed = Int(sqlite3_column_int64(_stmt, 7))
                _detail = QuizSessionDetail(sessionId: sessionId, startedAt: _startDate, endedAt: _endDate, duration: _duration, questionsTotal: _qTotal, questionsCorrect: _qCorrect, mode: _mode, almostAccepted: _almost, typedAnswers: _typed)
            }
            sqlite3_finalize(_stmt)
        }
        return _detail
    }
}


