// humanised
import Foundation
import SQLite

struct StreakStatus
{
    let visibleDays: Int
    let daysWithToday: Int
    let hasDoneToday: Bool
    let activeDays: Set<String>
}

// tracks streak data across all game modes
public final class StreakTracker
{
    public static let shared = StreakTracker()

    // constructor
    private init()
    {
    }

    // gets the status used by the app
    func getStatus(userId: Int) -> StreakStatus
    {
        guard let _database = openDatabase()
        else
        {
            return StreakStatus(visibleDays: 0, daysWithToday: 0, hasDoneToday: false, activeDays: [])
        }

        return getStatus(userId: userId, database: _database)
    }

    // gets the status using an existing connection
    func getStatus(userId: Int, database: Connection) -> StreakStatus
    {
        let _activeDays = getActiveDays(userId: userId, database: database)
        return buildStatus(activeDays: _activeDays)
    }

    // gets the streak shown on the dashboard
    public func getStreak(userId: Int) -> Int //OBJECTIVE SK-1.1
    {
        let _status = getStatus(userId: userId)
        return _status.visibleDays
    }

    // gets active days for the calendar
    public func getActiveDays(userId: Int) -> Set<String>
    {
        let _status = getStatus(userId: userId)
        return _status.activeDays
    }

    // opens the database
    private func openDatabase() -> Connection?
    {
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return nil
        }

        let _database: Connection

        do
        {
            _database = try Connection(DatabaseManager.databaseURL.path)
        }
        catch
        {
            return nil
        }

        do
        {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch
        {
            let _ = error
        }

        return _database
    }

    // gets days with completed sessions
    private func getActiveDays(userId: Int, database: Connection) -> Set<String> //OBJECTIVE SK-1.2
    {
        var _activeDays = Set<String>()

        let _sql =
            """
            SELECT ended_at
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
            WHERE user_id=? AND ended_at IS NOT NULL
            ORDER BY ended_at DESC;
            """

        let _statement: Statement

        do
        {
            _statement = try database.prepare(_sql, userId, userId, userId, userId, userId)
        }
        catch
        {
            return []
        }

        let _calendar = Calendar.current
        let _formatter = DateFormatter()
        _formatter.timeZone = _calendar.timeZone
        _formatter.dateFormat = "yyyy-MM-dd"

        for _row in _statement
        {
            let _rawEndedAt = _row[0]

            if let _endedAt = _rawEndedAt as? String
            {
                if let _date = parseISODate(_endedAt)
                {
                    let _day = _calendar.startOfDay(for: _date)
                    let _dayKey = _formatter.string(from: _day)
                    _activeDays.insert(_dayKey)
                }
            }
        }

        return _activeDays
    }

    // builds the final streak status
    private func buildStatus(activeDays: Set<String>) -> StreakStatus
    {
        if activeDays.isEmpty
        {
            return StreakStatus(visibleDays: 0, daysWithToday: 0, hasDoneToday: false, activeDays: [])
        }

        let _calendar = Calendar.current
        let _formatter = DateFormatter()
        _formatter.timeZone = _calendar.timeZone
        _formatter.dateFormat = "yyyy-MM-dd"

        let _today = _calendar.startOfDay(for: Date())
        let _todayKey = _formatter.string(from: _today)
        let _hasDoneToday = activeDays.contains(_todayKey)

        var _daysWithToday = 0
        if _hasDoneToday
        {
            _daysWithToday = countDays(activeDays: activeDays, startDate: _today, formatter: _formatter, calendar: _calendar)
        }

        var _visibleDays = _daysWithToday

        if !_hasDoneToday
        {
            if let _yesterday = _calendar.date(byAdding: .day, value: -1, to: _today)
            {
                let _yesterdayKey = _formatter.string(from: _yesterday)

                if activeDays.contains(_yesterdayKey)
                {
                    _visibleDays = countDays(activeDays: activeDays, startDate: _yesterday, formatter: _formatter, calendar: _calendar)
                }
            }
        }

        return StreakStatus(visibleDays: _visibleDays, daysWithToday: _daysWithToday, hasDoneToday: _hasDoneToday, activeDays: activeDays)
    }

    // counts consecutive days from a start day
    private func countDays(activeDays: Set<String>, startDate: Date, formatter: DateFormatter, calendar: Calendar) -> Int
    {
        var _days = 0
        var _currentDate = startDate
        var _shouldKeepCounting = true

        while _shouldKeepCounting
        {
            let _dayKey = formatter.string(from: _currentDate)

            if activeDays.contains(_dayKey)
            {
                _days += 1

                if let _previousDay = calendar.date(byAdding: .day, value: -1, to: _currentDate)
                {
                    _currentDate = _previousDay
                }
                else
                {
                    _shouldKeepCounting = false
                }
            }
            else
            {
                _shouldKeepCounting = false
            }
        }

        return _days
    }

    // reads one iso date string
    private func parseISODate(_ text: String) -> Date?
    {
        let _fractionalFormatter = ISO8601DateFormatter()
        _fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let _fractionalDate = _fractionalFormatter.date(from: text)
        if _fractionalDate != nil
        {
            return _fractionalDate
        }

        let _plainFormatter = ISO8601DateFormatter()
        _plainFormatter.formatOptions = [.withInternetDateTime]

        return _plainFormatter.date(from: text)
    }
}
