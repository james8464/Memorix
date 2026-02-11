import Foundation
import SQLite

final class FRSessionDAO //OBJECTIVE GM-1.5, ST-2.4
{
    static let shared = FRSessionDAO()
    // constructor
    private init()
    {
    }


    func insertSessionWithConnection(database: Connection?, userId: Int, setId: Int, startedAtISO: String, endedAtISO: String?, durationSec: Int?, cardsReviewed: Int, correct: Int, incorrect: Int, avgDifficulty: Double, scheduledTomorrow: Int) -> Bool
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
        let _sql =
            """
            INSERT INTO flashcard_review_sessions (user_id, set_id, started_at, ended_at, duration_sec, cards_reviewed, correct, incorrect, avg_difficulty, scheduled_tomorrow)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """

        do
        {
            try _database.run(_sql, userId, setId, startedAtISO, endedAtISO, durationSec, cardsReviewed, correct, incorrect, avgDifficulty, scheduledTomorrow)
            return true
        }
        catch
        {
            return false
        }
    }

    // processes insert session
    func insertSession(userId: Int, setId: Int, startedAtISO: String, endedAtISO: String?, durationSec: Int?, cardsReviewed: Int, correct: Int, incorrect: Int, avgDifficulty: Double, scheduledTomorrow: Int)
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
            _ = self.insertSessionWithConnection(database: _database, userId: userId, setId: setId, startedAtISO: startedAtISO, endedAtISO: endedAtISO, durationSec: durationSec, cardsReviewed: cardsReviewed, correct: correct, incorrect: incorrect, avgDifficulty: avgDifficulty, scheduledTomorrow: scheduledTomorrow)
        }
    }


    // gets analytics data
    func getAnalyticsData(userId: Int, setId: Int) -> FRAnalyticsData?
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
        // choose the analytics query
        let _sql: String
        if setId == 0
        {
            _sql =
                """
                SELECT COUNT(1), SUM(cards_reviewed), SUM(correct)
                FROM flashcard_review_sessions
                WHERE user_id=? AND ended_at IS NOT NULL;
                """

        }
        else
        {
            _sql =
                """
                SELECT COUNT(1), SUM(cards_reviewed), SUM(correct)
                FROM flashcard_review_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """

        }

        var _totalSessions = 0
        var _totalReviewed = 0
        var _totalCorrect = 0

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
        if let _statement = _statement, let _row = _statement.makeIterator().next()
        {
            if let _count = _row[0] as? Int64
            {
                _totalSessions = Int(_count)
            }
            else if let _count = _row[0] as? Int
            {
                _totalSessions = _count
            }

            if let _reviewed = _row[1] as? Int64
            {
                _totalReviewed = Int(_reviewed)
            }
            else if let _reviewed = _row[1] as? Int
            {
                _totalReviewed = _reviewed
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

        // calculate average accuracy
        var _averageAcc = 0.0
        if _totalReviewed > 0
        {
            _averageAcc = Double(_totalCorrect) / Double(_totalReviewed)
        }
        return FRAnalyticsData(totalSessions: _totalSessions, totalReviewed: _totalReviewed, totalCorrect: _totalCorrect, averageAccuracy: _averageAcc)
    }


    // gets all sessions
    func getAllSessions(userId: Int, setId: Int) -> [FRSessionSummary]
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
        // choose the list query
        let _sql: String
        if setId == 0
        {
            _sql =
                """
                SELECT id, cards_reviewed, correct, started_at, ended_at
                FROM flashcard_review_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
                """

        }
        else
        {
            _sql =
                """
                SELECT id, cards_reviewed, correct, started_at, ended_at
                FROM flashcard_review_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
                """

        }

        var _sessions: [FRSessionSummary] = []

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
                var _id: Int64 = 0
                if let _sessionId = _row[0] as? Int64
                {
                    _id = _sessionId
                }
                else if let _sessionId = _row[0] as? Int
                {
                    _id = Int64(_sessionId)
                }

                var _reviewed = 0
                if let _r = _row[1] as? Int64
                {
                    _reviewed = Int(_r)
                }
                else if let _r = _row[1] as? Int
                {
                    _reviewed = _r
                }

                var _correct = 0
                if let _c = _row[2] as? Int64
                {
                    _correct = Int(_c)
                }
                else if let _c = _row[2] as? Int
                {
                    _correct = _c
                }

                var _startDate = Date()
                if let _startString = _row[3] as? String
                {
                    if let _d = ISO8601DateFormatter().date(from: _startString)
                    {
                        _startDate = _d
                    }
                }

                var _endDate: Date?
                if let _endString = _row[4] as? String
                {
                    _endDate = ISO8601DateFormatter().date(from: _endString)
                }

                var _duration: TimeInterval?
                if let _end = _endDate
                {
                    _duration = _end.timeIntervalSince(_startDate)
                }

                _sessions.append(FRSessionSummary(sessionId: _id, cardsReviewed: _reviewed, correct: _correct, sessionDate: _startDate, duration: _duration))
            }
        }

        return _sessions
    }

    // gets session detail
    func getSessionDetail(sessionId: Int64) -> FRSessionDetail?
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
        // build the detail query
        let _sql =
            """
            SELECT started_at, ended_at, duration_sec, cards_reviewed, correct, incorrect, avg_difficulty, scheduled_tomorrow
            FROM flashcard_review_sessions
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
            if let _startString = _row[0] as? String
            {
                if let _d = ISO8601DateFormatter().date(from: _startString)
                {
                    _startDate = _d
                }
            }

            var _endDate: Date?
            if let _endString = _row[1] as? String
            {
                _endDate = ISO8601DateFormatter().date(from: _endString)
            }

            var _duration: TimeInterval?
            if let _end = _endDate
            {
                _duration = _end.timeIntervalSince(_startDate)
            }

            var _reviewed = 0
            if let _r = _row[3] as? Int64
            {
                _reviewed = Int(_r)
            }
            else if let _r = _row[3] as? Int
            {
                _reviewed = _r
            }

            var _correct = 0
            if let _c = _row[4] as? Int64
            {
                _correct = Int(_c)
            }
            else if let _c = _row[4] as? Int
            {
                _correct = _c
            }

            var _incorrect = 0
            if let _i = _row[5] as? Int64
            {
                _incorrect = Int(_i)
            }
            else if let _i = _row[5] as? Int
            {
                _incorrect = _i
            }

            var _averageDiff = 0.0
            if let _average = _row[6] as? Double
            {
                _averageDiff = _average
            }
            else if let _average = _row[6] as? Int64
            {
                _averageDiff = Double(_average)
            }
            else if let _average = _row[6] as? Int
            {
                _averageDiff = Double(_average)
            }


            var _tomorrow = 0
            if let _t = _row[7] as? Int64
            {
                _tomorrow = Int(_t)
            }
            else if let _t = _row[7] as? Int
            {
                _tomorrow = _t
            }

            return FRSessionDetail(sessionId: sessionId, startedAt: _startDate, endedAt: _endDate, duration: _duration, cardsReviewed: _reviewed, correct: _correct, incorrect: _incorrect, avgDifficulty: _averageDiff, scheduledTomorrow: _tomorrow)
        }

        return nil
    }
}
