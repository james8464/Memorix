import Foundation
import SQLite

// session summary for stats
struct QuizSessionSummary {
    let sessionId: Int64
    let questionsTotal: Int
    let questionsCorrect: Int
    let sessionDate: Date
    let duration: TimeInterval?
    let mode: String
}

// stats totals
struct QuizAnalyticsData {
    let totalSessions: Int
    let totalQuestions: Int
    let totalCorrect: Int
    let averageAccuracy: Double
}

// session details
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

// quiz session database helper
final class QuizSessionDAO {
    static let shared = QuizSessionDAO()
    private init()
    {
    }

    private static let iso = ISO8601DateFormatter()

    private func intFrom(_ row: Statement.Element, _ index: Int) -> Int
    {
        if let _v = row[index] as? Int
        {
            return _v
        }
        if let _v = row[index] as? Int64
        {
            return Int(_v)
        }
        return 0
    }

    private func int64From(_ row: Statement.Element, _ index: Int) -> Int64
    {
        if let _v = row[index] as? Int64
        {
            return _v
        }
        if let _v = row[index] as? Int
        {
            return Int64(_v)
        }
        return 0
    }

    private func stringFrom(_ row: Statement.Element, _ index: Int) -> String?
    {
        return row[index] as? String
    }

    private func dateFromISO(_ row: Statement.Element, _ index: Int) -> Date?
    {
        guard let _s = stringFrom(row, index)
        else
        {
            return nil
        }
        return Self.iso.date(from: _s)
    }

    // insert quiz session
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
        guard let _db = db
        else
        {
            return false
        }
        _ = try? _db.run("PRAGMA foreign_keys = ON;")

        let insertSQL = """
            INSERT INTO quiz_sessions 
                (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        do
        {
            try _db.run(insertSQL, userId, setId, startedAtISO, endedAtISO, durationSec, questionsTotal, questionsCorrect, mode, almostAccepted, typedAnswers)
            return true
        }
        catch
        {
            let _err = error.localizedDescription
            print("[QuizDAO] Insert failed: \(_err)")
            return false
        }
    }

    // insert with own connection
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
            guard let _db = try? Connection(DatabaseManager.databaseURL.path)
            else
            {
                return
            }
            _ = try? _db.run("PRAGMA foreign_keys = ON;")


            let _insertSQL = """
                INSERT INTO quiz_sessions 
                    (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            do
            {
                try _db.run(_insertSQL, userId, setId, startedAtISO, endedAtISO, durationSec, questionsTotal, questionsCorrect, mode, almostAccepted, typedAnswers)
            }
            catch
            {
                let _err = error.localizedDescription
                print("[QuizDAO] Insert failed: \(_err)")
            }
        }
    }

    // get analytics totals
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
        guard let _db = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return nil
        }
        let _sql = setId == 0 ? """
            SELECT COUNT(1), SUM(questions_total), SUM(questions_correct)
            FROM quiz_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT COUNT(1), SUM(questions_total), SUM(questions_correct)
            FROM quiz_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        var totalSessions = 0
        var totalQuestions = 0
        var totalCorrect = 0
        let stmt = setId == 0
            ? (try? _db.prepare(_sql, userId))
            : (try? _db.prepare(_sql, userId, setId))
        if let row = stmt?.makeIterator().next()
        {
            totalSessions = intFrom(row, 0)
            totalQuestions = intFrom(row, 1)
            totalCorrect = intFrom(row, 2)
        }
        let _avgAcc = totalQuestions > 0 ? Double(totalCorrect) / Double(totalQuestions) : 0.0
        return QuizAnalyticsData(totalSessions: totalSessions, totalQuestions: totalQuestions, totalCorrect: totalCorrect, averageAccuracy: _avgAcc)
    }

    // get sessions list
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
        guard let _db = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return []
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
        var sessions: [QuizSessionSummary] = []

        // convert row to struct
        func makeSummary(from row: Statement.Element) -> QuizSessionSummary
        {
            let _id = int64From(row, 0)
            let _qTotal = intFrom(row, 1)
            let _qCorrect = intFrom(row, 2)
            let _startDate = dateFromISO(row, 3) ?? Date()
            let _endDate = dateFromISO(row, 4)
            let _duration: TimeInterval? = _endDate != nil ? _endDate!.timeIntervalSince(_startDate) : nil
            let _mode = stringFrom(row, 6) ?? "multiple_choice"
            return QuizSessionSummary(sessionId: _id, questionsTotal: _qTotal, questionsCorrect: _qCorrect, sessionDate: _startDate, duration: _duration, mode: _mode)
        }

        let _stmt = setId == 0
            ? (try? _db.prepare(_sql, userId))
            : (try? _db.prepare(_sql, userId, setId))
        if let _stmt = _stmt
        {
            for _row in _stmt
            {
                sessions.append(makeSummary(from: _row))
            }
        }
        return sessions
    }

    // get session details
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
        guard let _db = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return nil
        }
        let _sql = """
            SELECT started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers
            FROM quiz_sessions WHERE id=?;
        """
        let _stmt = try? _db.prepare(_sql, sessionId)
        if let _row = _stmt?.makeIterator().next()
        {
            let _startDate = dateFromISO(_row, 0) ?? Date()
            let _endDate = dateFromISO(_row, 1)
            let _duration: TimeInterval? = _endDate != nil ? _endDate!.timeIntervalSince(_startDate) : nil
            let _qTotal = intFrom(_row, 3)
            let _qCorrect = intFrom(_row, 4)
            let _mode = stringFrom(_row, 5) ?? "multiple_choice"
            let _almost = intFrom(_row, 6)
            let _typed = intFrom(_row, 7)
            return QuizSessionDetail(sessionId: sessionId, startedAt: _startDate, endedAt: _endDate, duration: _duration, questionsTotal: _qTotal, questionsCorrect: _qCorrect, mode: _mode, almostAccepted: _almost, typedAnswers: _typed)
        }
        return nil
    }
}
