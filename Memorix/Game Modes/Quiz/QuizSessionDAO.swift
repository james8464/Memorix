/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_open`/`sqlite3_close` with `Connection(path)` initialization
 * - Replaced `sqlite3_exec` with `db.run(sql)` for executing SQL statements
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()` and `db.run()`
 * - All SQL execution now uses raw SQL strings via `db.run()` or `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import Foundation
import SQLite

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

    // SQLite.swift: Converted to use Connection? and db.run() with parameter binding
    @discardableResult
    func insertSessionWithConnection(
        db: Connection?,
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
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        try? _db.run("PRAGMA foreign_keys = ON;")

        #if DEBUG
        print("[QuizDAO][INSERT][WITH-DB] user=\(userId) set=\(setId) total=\(questionsTotal) correct=\(questionsCorrect) mode=\(mode) typed=\(typedAnswers)")
        #endif

        let _insertSQL = """
            INSERT INTO quiz_sessions 
                (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // Note: SQLite.swift handles nil for optional parameters automatically
        do
        {
            try _db.run(_insertSQL, userId, setId, startedAtISO, endedAtISO, durationSec, questionsTotal, questionsCorrect, mode, almostAccepted, typedAnswers)
            return true
        }
        catch
        {
            let _err = error.localizedDescription
            print("[QuizDAO][INSERT][WITH-DB][ERROR] err=\(_err)")
            return false
        }
    }

    // SQLite.swift: Converted to use Connection(path) and db.run() with parameter binding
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
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            try? _db.run("PRAGMA foreign_keys = ON;")

            #if DEBUG
            print("[QuizDAO][INSERT][ASYNC] user=\(userId) set=\(setId) total=\(questionsTotal) correct=\(questionsCorrect) mode=\(mode) typed=\(typedAnswers)")
            #endif

            let _insertSQL = """
                INSERT INTO quiz_sessions 
                    (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            do
            {
                try _db.run(_insertSQL, userId, setId, startedAtISO, endedAtISO, durationSec, questionsTotal, questionsCorrect, mode, almostAccepted, typedAnswers)
            }
            catch
            {
                let _err = error.localizedDescription
                print("[QuizDAO][INSERT][ASYNC][ERROR] err=\(_err)")
            }
        }
    }

    // SQLite.swift: Converted to use Connection(path) and db.prepare() with conditional SQL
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
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }
        // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)

        // SQLite.swift: Use separate prepare calls for conditional SQL (setId == 0 vs setId != 0)
        let _sql = setId == 0 ? """
            SELECT COUNT(1), SUM(questions_total), SUM(questions_correct)
            FROM quiz_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT COUNT(1), SUM(questions_total), SUM(questions_correct)
            FROM quiz_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        var _totalSessions = 0
        var _totalQuestions = 0
        var _totalCorrect = 0
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        if setId == 0
        {
            let _stmt = try? _db.prepare(_sql, userId)
            if let _row = _stmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
                if let _sessions = _row[0] as? Int64
                {
                    _totalSessions = Int(_sessions)
                }
                else if let _sessions = _row[0] as? Int
                {
                    _totalSessions = _sessions
                }
                
                if let _questions = _row[1] as? Int64
                {
                    _totalQuestions = Int(_questions)
                }
                else if let _questions = _row[1] as? Int
                {
                    _totalQuestions = _questions
                }
                
                if let _correct = _row[2] as? Int64
                {
                    _totalCorrect = Int(_correct)
                }
                else if let _correct = _row[2] as? Int
                {
                    _totalCorrect = _correct
                }
            }
        }
        else
        {
            let _stmt = try? _db.prepare(_sql, userId, setId)
            if let _row = _stmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
                if let _sessions = _row[0] as? Int64
                {
                    _totalSessions = Int(_sessions)
                }
                else if let _sessions = _row[0] as? Int
                {
                    _totalSessions = _sessions
                }
                
                if let _questions = _row[1] as? Int64
                {
                    _totalQuestions = Int(_questions)
                }
                else if let _questions = _row[1] as? Int
                {
                    _totalQuestions = _questions
                }
                
                if let _correct = _row[2] as? Int64
                {
                    _totalCorrect = Int(_correct)
                }
                else if let _correct = _row[2] as? Int
                {
                    _totalCorrect = _correct
                }
            }
        }
        
        let _avgAcc = _totalQuestions > 0 ? Double(_totalCorrect) / Double(_totalQuestions) : 0.0
        return QuizAnalyticsData(totalSessions: _totalSessions, totalQuestions: _totalQuestions, totalCorrect: _totalCorrect, averageAccuracy: _avgAcc)
    }

    // SQLite.swift: Converted to use Connection(path) and db.prepare() with row iteration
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
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return []
        }
        // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)

        // SQLite.swift: Use separate prepare calls for conditional SQL (setId == 0 vs setId != 0)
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
        var _sessions: [QuizSessionSummary] = []
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        if setId == 0
        {
            if let _stmt = try? _db.prepare(_sql, userId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                    var _id: Int64 = 0
                    if let _i = _row[0] as? Int64
                    {
                        _id = _i
                    }
                    else if let _i = _row[0] as? Int
                    {
                        _id = Int64(_i)
                    }
                    
                    var _qTotal = 0
                    if let _q = _row[1] as? Int64
                    {
                        _qTotal = Int(_q)
                    }
                    else if let _q = _row[1] as? Int
                    {
                        _qTotal = _q
                    }
                    
                    var _qCorrect = 0
                    if let _q = _row[2] as? Int64
                    {
                        _qCorrect = Int(_q)
                    }
                    else if let _q = _row[2] as? Int
                    {
                        _qCorrect = _q
                    }
                    
                    var _startDate = Date()
                    if let _startStr = _row[3] as? String
                    {
                        if let _d = ISO8601DateFormatter().date(from: _startStr)
                        {
                            _startDate = _d
                        }
                    }
                    
                    var _endDate: Date?
                    if let _endStr = _row[4] as? String
                    {
                        _endDate = ISO8601DateFormatter().date(from: _endStr)
                    }
                    
                    var _duration: TimeInterval?
                    if let _end = _endDate
                    {
                        _duration = _end.timeIntervalSince(_startDate)
                    }
                    
                    var _mode = "multiple_choice"
                    if let _m = _row[6] as? String
                    {
                        _mode = _m
                    }
                    
                    _sessions.append(QuizSessionSummary(sessionId: _id, questionsTotal: _qTotal, questionsCorrect: _qCorrect, sessionDate: _startDate, duration: _duration, mode: _mode))
                }
            }
        }
        else
        {
            if let _stmt = try? _db.prepare(_sql, userId, setId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                    var _id: Int64 = 0
                    if let _i = _row[0] as? Int64
                    {
                        _id = _i
                    }
                    else if let _i = _row[0] as? Int
                    {
                        _id = Int64(_i)
                    }
                    
                    var _qTotal = 0
                    if let _q = _row[1] as? Int64
                    {
                        _qTotal = Int(_q)
                    }
                    else if let _q = _row[1] as? Int
                    {
                        _qTotal = _q
                    }
                    
                    var _qCorrect = 0
                    if let _q = _row[2] as? Int64
                    {
                        _qCorrect = Int(_q)
                    }
                    else if let _q = _row[2] as? Int
                    {
                        _qCorrect = _q
                    }
                    
                    var _startDate = Date()
                    if let _startStr = _row[3] as? String
                    {
                        if let _d = ISO8601DateFormatter().date(from: _startStr)
                        {
                            _startDate = _d
                        }
                    }
                    
                    var _endDate: Date?
                    if let _endStr = _row[4] as? String
                    {
                        _endDate = ISO8601DateFormatter().date(from: _endStr)
                    }
                    
                    var _duration: TimeInterval?
                    if let _end = _endDate
                    {
                        _duration = _end.timeIntervalSince(_startDate)
                    }
                    
                    var _mode = "multiple_choice"
                    if let _m = _row[6] as? String
                    {
                        _mode = _m
                    }
                    
                    _sessions.append(QuizSessionSummary(sessionId: _id, questionsTotal: _qTotal, questionsCorrect: _qCorrect, sessionDate: _startDate, duration: _duration, mode: _mode))
                }
            }
        }
        
        return _sessions
    }

    // SQLite.swift: Converted to use Connection(path) and db.prepare() to get first row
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
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }
        // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
        
        let _sql = """
            SELECT started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers
            FROM quiz_sessions WHERE id=?;
        """
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _stmt = try? _db.prepare(_sql, sessionId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_text/sqlite3_column_int64)
            var _startDate = Date()
            if let _startStr = _row[0] as? String
            {
                if let _d = ISO8601DateFormatter().date(from: _startStr)
                {
                    _startDate = _d
                }
            }
            
            var _endDate: Date?
            if let _endStr = _row[1] as? String
            {
                _endDate = ISO8601DateFormatter().date(from: _endStr)
            }
            
            var _duration: TimeInterval?
            if let _end = _endDate
            {
                _duration = _end.timeIntervalSince(_startDate)
            }
            
            var _qTotal = 0
            if let _q = _row[3] as? Int64
            {
                _qTotal = Int(_q)
            }
            else if let _q = _row[3] as? Int
            {
                _qTotal = _q
            }
            
            var _qCorrect = 0
            if let _q = _row[4] as? Int64
            {
                _qCorrect = Int(_q)
            }
            else if let _q = _row[4] as? Int
            {
                _qCorrect = _q
            }
            
            var _mode = "multiple_choice"
            if let _m = _row[5] as? String
            {
                _mode = _m
            }
            
            var _almost = 0
            if let _a = _row[6] as? Int64
            {
                _almost = Int(_a)
            }
            else if let _a = _row[6] as? Int
            {
                _almost = _a
            }
            
            var _typed = 0
            if let _t = _row[7] as? Int64
            {
                _typed = Int(_t)
            }
            else if let _t = _row[7] as? Int
            {
                _typed = _t
            }
            
            return QuizSessionDetail(sessionId: sessionId, startedAt: _startDate, endedAt: _endDate, duration: _duration, questionsTotal: _qTotal, questionsCorrect: _qCorrect, mode: _mode, almostAccepted: _almost, typedAnswers: _typed)
        }
        return nil
    }
}

