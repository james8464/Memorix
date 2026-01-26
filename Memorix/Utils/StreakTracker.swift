import Foundation
import SQLite

// tracks consecutive days with completed sessions across all game modes
public final class StreakTracker
{
    // shared instance
    public static let shared = StreakTracker()

    private init() {}

    // get current streak for user
    public func getStreak(userId: Int) -> Int
    {
        guard let db = openDB() else
        {
            return 0
        }

        let activeDays = getActiveDays(userId: userId, db: db)
        return calculateConsecutiveDays(from: activeDays)
    }
    
    public func getActiveDays(userId: Int) -> Set<String>
    {
        guard let db = openDB() else
        {
            return []
        }

        return getActiveDays(userId: userId, db: db)
    }

    // open database connection
    private func openDB() -> Connection?
    {
        _ = try? DatabaseManager.ensureDatabaseExists()
        let db = try? Connection(DatabaseManager.databaseURL.path)
        _ = try? db?.run("PRAGMA foreign_keys = ON;")
        return db
    }

    // get days with completed sessions
    private func getActiveDays(userId: Int, db: Connection) -> Set<String>
    {
        var activeDays = Set<String>()

        let sql = """
            SELECT DISTINCT date(ended_at) as session_date
            FROM (
                SELECT ended_at FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL
                UNION ALL SELECT ended_at FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL
                UNION ALL SELECT ended_at FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL
                UNION ALL SELECT ended_at FROM ladder_sessions WHERE user_id=? AND ended_at IS NOT NULL
                UNION ALL SELECT ended_at FROM ttt_sessions WHERE user_id=? AND ended_at IS NOT NULL
            )
            ORDER BY session_date DESC;
        """

        // Same userId bound 5 times (simple + readable)
        let stmt = try? db.prepare(sql, userId, userId, userId, userId, userId)
        guard let stmt else
        {
            return []
        }

        for row in stmt
        {
            if let day = row[0] as? String
            {
                activeDays.insert(day)
            }
        }

        return activeDays
    }

    // calculate consecutive day streak
    private func calculateConsecutiveDays(from activeDays: Set<String>) -> Int
    {
        if activeDays.isEmpty
        {
            return 0
        }
        
        let _formatter = DateFormatter()
        _formatter.timeZone = TimeZone(secondsFromGMT: 0)
        _formatter.dateFormat = "yyyy-MM-dd"
        
        let _calendar = Calendar.current
        let _today = _calendar.startOfDay(for: Date())
        var _expectedDate = _today
        var _consecutiveDays = 0
        var _isConsecutive = true
        
        var _dates: [Date] = []
        for _dayString in activeDays
        {
            if let _date = _formatter.date(from: _dayString)
            {
                let _dayStart = _calendar.startOfDay(for: _date)
                _dates.append(_dayStart)
            }
        }
        
        _dates.sort
        {
            $0 > $1
        }
        
        for _sessionDate in _dates
        {
            if !_isConsecutive
            {
                break
            }
            
            let _isSameDay = _calendar.isDate(_sessionDate, inSameDayAs: _expectedDate)
            if _isSameDay
            {
                _consecutiveDays += 1
                
                if let _previousDay = _calendar.date(byAdding: .day, value: -1, to: _expectedDate)
                {
                    _expectedDate = _previousDay
                }
            }
            else
            {
                _isConsecutive = false
            }
        }
        
        return _consecutiveDays
    }
}
