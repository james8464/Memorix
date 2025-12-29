// humanised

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
    ) -> Bool
    {
        guard let _db = db else
        {
            return false
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var _stmt: OpaquePointer?
        let _sql = """
            INSERT INTO flashcard_review_sessions
                (user_id, set_id, started_at, ended_at, duration_sec, cards_reviewed, correct, incorrect, avg_difficulty, scheduled_tomorrow)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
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
            sqlite3_bind_int64(_stmt, 6, sqlite3_int64(cardsReviewed))
            sqlite3_bind_int64(_stmt, 7, sqlite3_int64(correct))
            sqlite3_bind_int64(_stmt, 8, sqlite3_int64(incorrect))
            sqlite3_bind_double(_stmt, 9, avgDifficulty)
            sqlite3_bind_int64(_stmt, 10, sqlite3_int64(scheduledTomorrow))
            let _rc = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
            return _rc == SQLITE_DONE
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

            _ = self.insertSessionWithConnection(
                db: _db,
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

    func getAnalyticsData(userId: Int, setId: Int) -> FRAnalyticsData?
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
            SELECT COUNT(1), COALESCE(SUM(cards_reviewed),0), COALESCE(SUM(correct),0)
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT COUNT(1), COALESCE(SUM(cards_reviewed),0), COALESCE(SUM(correct),0)
            FROM flashcard_review_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        var _stmt: OpaquePointer?
        var _totalSessions = 0
        var _totalReviewed = 0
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
                _totalReviewed = Int(sqlite3_column_int64(_stmt, 1))
                _totalCorrect = Int(sqlite3_column_int64(_stmt, 2))
            }
            sqlite3_finalize(_stmt)
        }
        let _avgAcc = _totalReviewed > 0 ? Double(_totalCorrect) / Double(_totalReviewed) : 0.0
        return FRAnalyticsData(totalSessions: _totalSessions, totalReviewed: _totalReviewed, totalCorrect: _totalCorrect, averageAccuracy: _avgAcc)
    }

    func getAllSessions(userId: Int, setId: Int) -> [FRSessionSummary]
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
        var _stmt: OpaquePointer?
        var _sessions: [FRSessionSummary] = []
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
                let _reviewed = Int(sqlite3_column_int64(_stmt, 1))
                let _correct = Int(sqlite3_column_int64(_stmt, 2))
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
                _sessions.append(FRSessionSummary(sessionId: _id, cardsReviewed: _reviewed, correct: _correct, sessionDate: _startDate, duration: _duration))
            }
            sqlite3_finalize(_stmt)
        }
        return _sessions
    }

    func getSessionDetail(sessionId: Int64) -> FRSessionDetail?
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
            SELECT started_at, ended_at, duration_sec, cards_reviewed, correct, incorrect, avg_difficulty, scheduled_tomorrow
            FROM flashcard_review_sessions WHERE id=?;
        """
        var _stmt: OpaquePointer?
        var _detail: FRSessionDetail?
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
                let _reviewed = Int(sqlite3_column_int64(_stmt, 3))
                let _correct = Int(sqlite3_column_int64(_stmt, 4))
                let _incorrect = Int(sqlite3_column_int64(_stmt, 5))
                let _avgDiff = sqlite3_column_double(_stmt, 6)
                let _tomorrow = Int(sqlite3_column_int64(_stmt, 7))
                _detail = FRSessionDetail(sessionId: sessionId, startedAt: _startDate, endedAt: _endDate, duration: _duration, cardsReviewed: _reviewed, correct: _correct, incorrect: _incorrect, avgDifficulty: _avgDiff, scheduledTomorrow: _tomorrow)
            }
            sqlite3_finalize(_stmt)
        }
        return _detail
    }
}


