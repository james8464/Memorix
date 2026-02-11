import Foundation
import SQLite

// session summary for stats
struct QuizSessionSummary
{
    let sessionId: Int64
    let questionsTotal: Int
    let questionsCorrect: Int
    let sessionDate: Date
    let duration: TimeInterval?
    let mode: String
}


// stats totals
struct QuizAnalyticsData
{
    let totalSessions: Int
    let totalQuestions: Int
    let totalCorrect: Int
    let averageAccuracy: Double
}


// session details
struct QuizSessionDetail
{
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
final class QuizSessionDAO
{
    static let shared = QuizSessionDAO()
    // constructor
    private init()
    {
    }


    private static let iso = ISO8601DateFormatter()

    // convert a row value to int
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


    // convert a row value to int64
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

    // read a string value from a row
    private func stringFrom(_ row: Statement.Element, _ index: Int) -> String?
    {
        return row[index] as? String
    }


    // read an iso date from a row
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
    func insertSessionWithConnection(database: Connection?, userId: Int, setId: Int, startedAtISO: String, endedAtISO: String?, durationSec: Int?, questionsTotal: Int, questionsCorrect: Int, mode: String, almostAccepted: Int, typedAnswers: Int) -> Bool //OBJECTIVE GM-2.9, ST-1.2
    {
        guard let _database = database
        else
        {
            return false
        }

        // enable foreign keys
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            let _ = error
        }
        // insert the session row
        let _insertSQL =
            """
            INSERT INTO quiz_sessions (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """

        do
        {
            try _database.run(_insertSQL, userId, setId, startedAtISO, endedAtISO, durationSec, questionsTotal, questionsCorrect, mode, almostAccepted, typedAnswers)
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
    func insertSession(userId: Int, setId: Int, startedAtISO: String, endedAtISO: String?, durationSec: Int?, questionsTotal: Int, questionsCorrect: Int, mode: String, almostAccepted: Int, typedAnswers: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            // ensure the database exists
            do {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch {
                return
            }
            // open the database
            let _database: Connection
            do {
                _database = try Connection(DatabaseManager.databaseURL.path)
            }
            catch {
                return
            }
            // enable foreign keys
            do {
                try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                let _ = error
            }
            // insert the session row
            let _insertSQL =
                """
                INSERT INTO quiz_sessions (user_id, set_id, started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """

            do
            {
                try _database.run(_insertSQL, userId, setId, startedAtISO, endedAtISO, durationSec, questionsTotal, questionsCorrect, mode, almostAccepted, typedAnswers)
            }
            catch
            {
                let _err = error.localizedDescription
                print("[QuizDAO] Insert failed: \(_err)")
            }
        }
    }

    // get analytics totals
    func getAnalyticsData(userId: Int, setId: Int) -> QuizAnalyticsData? //OBJECTIVE ST-2.2, ST-3.1
    {
        // ensure the database exists
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return nil
        }
        // open the database
        let _database: Connection
        do {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch {
            return nil
        }
        // build the analytics query
        let _sql: String
        if setId == 0
        {
            _sql =
                """
                SELECT COUNT(1), SUM(questions_total), SUM(questions_correct)
                FROM quiz_sessions
                WHERE user_id=? AND ended_at IS NOT NULL;
                """

        }
        else
        {
            _sql =
                """
                SELECT COUNT(1), SUM(questions_total), SUM(questions_correct)
                FROM quiz_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """

        }

        // prepare the statement
        var _statement: Statement?
        do
        {
            if setId == 0
            {
                _statement = try _database.prepare(_sql, userId)
            }
            else
            {
                _statement = try _database.prepare(_sql, userId, setId)
            }
        }
        catch
        {
            _statement = nil
        }


        // read the totals
        var _totalSessions = 0
        var _totalNumOfQuestions = 0
        var _totalCorrect = 0
        if let _statement = _statement, let _row = _statement.makeIterator().next()
        {
            _totalSessions = intFrom(_row, 0)
            _totalNumOfQuestions = intFrom(_row, 1)
            _totalCorrect = intFrom(_row, 2)
        }

        // calculate accuracy
        var _averageAcc = 0.0
        if _totalNumOfQuestions > 0
        {
            _averageAcc = Double(_totalCorrect) / Double(_totalNumOfQuestions)
        }

        return QuizAnalyticsData(totalSessions: _totalSessions, totalQuestions: _totalNumOfQuestions, totalCorrect: _totalCorrect, averageAccuracy: _averageAcc)
    }

    // get sessions list
    func getAllSessions(userId: Int, setId: Int) -> [QuizSessionSummary]
    {
        // ensure the database exists
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return []
        }
        // open the database
        let _database: Connection
        do {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch {
            return []
        }
        // build the session list query
        let _sql: String
        if setId == 0
        {
            _sql =
                """
                SELECT id, questions_total, questions_correct, started_at, ended_at, duration_sec, mode
                FROM quiz_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
                """

        }
        else
        {
            _sql =
                """
                SELECT id, questions_total, questions_correct, started_at, ended_at, duration_sec, mode
                FROM quiz_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
                """

        }


        // build the session summary list
        var _sessions: [QuizSessionSummary] = []

        // convert a row into a summary
        func makeSummary(from row: Statement.Element) -> QuizSessionSummary
        {
            let _id = int64From(row, 0)
            let _qTotal = intFrom(row, 1)
            let _qCorrect = intFrom(row, 2)
            var _startDate = Date()
            if let _parsedDate = dateFromISO(row, 3)
            {
                _startDate = _parsedDate
            }
            let _endDate = dateFromISO(row, 4)
            var _duration: TimeInterval? = nil
            if let _endDate = _endDate
            {
                _duration = _endDate.timeIntervalSince(_startDate)
            }
            var _mode = "multiple_choice"
            if let _modeValue = stringFrom(row, 6)
            {
                _mode = _modeValue
            }
            return QuizSessionSummary(sessionId: _id, questionsTotal: _qTotal, questionsCorrect: _qCorrect, sessionDate: _startDate, duration: _duration, mode: _mode)
        }

        // prepare the statement
        var _statement: Statement?
        do
        {
            if setId == 0
            {
                _statement = try _database.prepare(_sql, userId)
            }
            else
            {
                _statement = try _database.prepare(_sql, userId, setId)
            }
        }
        catch
        {
            _statement = nil
        }

        // read all rows
        if let _statement = _statement
        {
            for _row in _statement
            {
                _sessions.append(makeSummary(from: _row))
            }
        }
        return _sessions
    }

    // get session details
    func getSessionDetail(sessionId: Int64) -> QuizSessionDetail?
    {
        // ensure the database exists
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return nil
        }
        // open the database
        let _database: Connection
        do {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch {
            return nil
        }
        // build the session detail query
        let _sql =
            """
            SELECT started_at, ended_at, duration_sec, questions_total, questions_correct, mode, almost_accepted, typed_answers
            FROM quiz_sessions
            WHERE id=?;
            """

        // prepare the statement
        let _statement: Statement?
        do {
            _statement = try _database.prepare(_sql, sessionId)
        }
        catch {
            return nil
        }
        // read the row
        if let _row = _statement?.makeIterator().next()
        {
            var _startDate = Date()
            if let _parsedDate = dateFromISO(_row, 0)
            {
                _startDate = _parsedDate
            }
            let _endDate = dateFromISO(_row, 1)
            var _duration: TimeInterval? = nil
            if let _endDate = _endDate
            {
                _duration = _endDate.timeIntervalSince(_startDate)
            }
            let _qTotal = intFrom(_row, 3)
            let _qCorrect = intFrom(_row, 4)
            var _mode = "multiple_choice"
            if let _modeValue = stringFrom(_row, 5)
            {
                _mode = _modeValue
            }
            let _almost = intFrom(_row, 6)
            let _typed = intFrom(_row, 7)
            return QuizSessionDetail(sessionId: sessionId, startedAt: _startDate, endedAt: _endDate, duration: _duration, questionsTotal: _qTotal, questionsCorrect: _qCorrect, mode: _mode, almostAccepted: _almost, typedAnswers: _typed)
        }
        return nil
    }
}
