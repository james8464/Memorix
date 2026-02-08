import Foundation
import SQLite

// tracks consecutive days with completed sessions across all game modes
public final class StreakTracker
{
    // shared instance
    public static let shared = StreakTracker()

    // sets up instance
    private init()
    {
    }

    // get current streak for user
    public func getStreak(userId: Int) -> Int
    {
        // open the database
        guard let _database = openDatabase()
        else
        {
            return 0
        }

        // load the active days
        let _activeDays = getActiveDays(userId: userId, database: _database)
        return calculateConsecutiveDays(from: _activeDays)
    }

    // handles
    public func getActiveDays(userId: Int) -> Set<String>
    {
        // open the database
        guard let _database = openDatabase()
        else
        {
            return []
        }

        return getActiveDays(userId: userId, database: _database)
    }

    // open database connection
    private func openDatabase() -> Connection?
    {
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return nil
        }
        let _database: Connection
        do {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch {
            return nil
        }
        do {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            let _ = error
        }
        return _database
    }

    // get days with completed sessions
    private func getActiveDays(userId: Int, database: Connection) -> Set<String>
    {
        var _activeDays = Set<String>()

        let _sql =
            """
            SELECT DISTINCT date(ended_at) as session_date
            FROM ( SELECT ended_at
            FROM quiz_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            UNION ALL SELECT ended_at
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            UNION ALL SELECT ended_at
            FROM blocks_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            UNION ALL SELECT ended_at
            FROM ladder_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            UNION ALL SELECT ended_at
            FROM ttt_sessions
            WHERE user_id=? AND ended_at IS NOT NULL )
            ORDER BY session_date DESC;
            """

        // binds the user id for each session source
        var _statement: Statement?
        do {
            _statement = try database.prepare(_sql, userId, userId, userId, userId, userId)
        }
        catch {
            _statement = nil
        }
        guard let _statement = _statement else
        {
            return []
        }

        for _row in _statement
        {
            if let _day = _row[0] as? String
            {
                _activeDays.insert(_day)
            }
        }

        return _activeDays
    }

    // calculate consecutive day streak
    private func calculateConsecutiveDays(from activeDays: Set<String>) -> Int
    {
        if activeDays.isEmpty
        {
            return 0
        }

        // prepares date parsing and calendar tools
        let _formatter = DateFormatter()
        _formatter.timeZone = TimeZone(secondsFromGMT: 0)
        _formatter.dateFormat = "yyyy-MM-dd"

        let _calendar = Calendar.current
        let _today = _calendar.startOfDay(for: Date())
        var _expectedDate = _today
        var _consecutiveDays = 0
        var _isConsecutive = true

        // converts stored strings into dates
        var _dates: [Date] = []
        for _dayString in activeDays
        {
            if let _date = _formatter.date(from: _dayString)
            {
                let _dayStart = _calendar.startOfDay(for: _date)
                _dates.append(_dayStart)
            }
        }

        // sorts dates from newest to oldest
        if _dates.count > 1
        {
            var _outerIndex = 0
            while _outerIndex < _dates.count
            {
                var _bestIndex = _outerIndex
                var _innerIndex = _outerIndex + 1
                while _innerIndex < _dates.count
                {
                    if _dates[_innerIndex] > _dates[_bestIndex]
                    {
                        _bestIndex = _innerIndex
                    }
                    _innerIndex += 1
                }
                if _bestIndex != _outerIndex
                {
                    let _swap = _dates[_outerIndex]
                    _dates[_outerIndex] = _dates[_bestIndex]
                    _dates[_bestIndex] = _swap
                }
                _outerIndex += 1
            }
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

                // steps back one day for the next comparison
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
