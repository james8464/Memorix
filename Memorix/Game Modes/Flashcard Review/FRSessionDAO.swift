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
 * - Handled optional parameters by passing `nil` directly (SQLite.swift handles NULL automatically)
 * - All SQL execution now uses raw SQL strings via `db.run()` or `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import Foundation
import SQLite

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
        db: Connection?,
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
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")

        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // SQLite.swift handles optional values (nil) automatically as NULL
        let _sql = """
            INSERT INTO flashcard_review_sessions
                (user_id, set_id, started_at, ended_at, duration_sec, cards_reviewed, correct, incorrect, avg_difficulty, scheduled_tomorrow)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        do
        {
            try _db.run(_sql, userId, setId, startedAtISO, endedAtISO, durationSec, cardsReviewed, correct, incorrect, avgDifficulty, scheduledTomorrow)
            return true
        }
        catch
        {
            return false
        }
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
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")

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
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _sql = setId == 0 ? """
            SELECT COUNT(1), SUM(cards_reviewed), SUM(correct)
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT COUNT(1), SUM(cards_reviewed), SUM(correct)
            FROM flashcard_review_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        
        var _totalSessions = 0
        var _totalReviewed = 0
        var _totalCorrect = 0
        
        // SQLite.swift: Handle conditional SQL with different parameter counts
        if setId == 0
        {
            let _stmt = try? _db.prepare(_sql, userId)
            if let _row = _stmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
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
        }
        else
        {
            let _stmt = try? _db.prepare(_sql, userId, setId)
            if let _row = _stmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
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
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return []
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        var _sessions: [FRSessionSummary] = []
        
        // SQLite.swift: Handle conditional SQL with different parameter counts
        if setId == 0
        {
            if let _stmt = try? _db.prepare(_sql, userId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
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
        }
        else
        {
            if let _stmt = try? _db.prepare(_sql, userId, setId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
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
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _sql = """
            SELECT started_at, ended_at, duration_sec, cards_reviewed, correct, incorrect, avg_difficulty, scheduled_tomorrow
            FROM flashcard_review_sessions WHERE id=?;
        """
        
        let _stmt = try? _db.prepare(_sql, sessionId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_text/sqlite3_column_int64/sqlite3_column_double)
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
            
            var _avgDiff = 0.0
            if let _avg = _row[6] as? Double
            {
                _avgDiff = _avg
            }
            else if let _avg = _row[6] as? Int64
            {
                _avgDiff = Double(_avg)
            }
            else if let _avg = _row[6] as? Int
            {
                _avgDiff = Double(_avg)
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
            
            return FRSessionDetail(sessionId: sessionId, startedAt: _startDate, endedAt: _endDate, duration: _duration, cardsReviewed: _reviewed, correct: _correct, incorrect: _incorrect, avgDifficulty: _avgDiff, scheduledTomorrow: _tomorrow)
        }
        
        return nil
    }
}

