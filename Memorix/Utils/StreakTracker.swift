// humanised

import Foundation
import SQLite3

// tracks consecutive days with completed sessions across all game modes
public final class StreakTracker
{
    public static let shared = StreakTracker()
    
    private init() {}
    
    public func getStreak(userId: Int) -> Int
    {
        guard let _db = openDatabase() else
        {
            return 0
        }
        defer 
        {
            sqlite3_close(_db)
        }
        
        let _activeDays = getActiveDays(userId: userId, db: _db)
        let _streak = calculateConsecutiveDays(from: _activeDays)
        return _streak
    }
    
    public func getActiveDays(userId: Int) -> Set<String>
    {
        guard let _db = openDatabase() else
        {
            return []
        }
        defer 
        {
            sqlite3_close(_db)
        }
        
        let _days = getActiveDays(userId: userId, db: _db)
        return _days
    }
    
    private func openDatabase() -> OpaquePointer?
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
        let _dbPath = DatabaseManager.databaseURL.path
        let _result = sqlite3_open(_dbPath, &_db)
        
        if _result != SQLITE_OK
        {
            return nil
        }
        
        sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        return _db
    }
    
    private func getActiveDays(userId: Int, db: OpaquePointer?) -> Set<String>
    {
        guard let _db = db else
        {
            return []
        }
        
        var _activeDays = Set<String>()
        
        let _formatter = DateFormatter()
        _formatter.timeZone = TimeZone(secondsFromGMT: 0)
        _formatter.dateFormat = "yyyy-MM-dd"
        
        let _sql = """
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
        
        var _stmt: OpaquePointer?
        let _prepareResult = sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil)
        
        if _prepareResult != SQLITE_OK
        {
            return []
        }
        
        let _userIdInt64 = sqlite3_int64(userId)
        sqlite3_bind_int64(_stmt, 1, _userIdInt64)
        sqlite3_bind_int64(_stmt, 2, _userIdInt64)
        sqlite3_bind_int64(_stmt, 3, _userIdInt64)
        sqlite3_bind_int64(_stmt, 4, _userIdInt64)
        sqlite3_bind_int64(_stmt, 5, _userIdInt64)
        
        defer 
        {
            sqlite3_finalize(_stmt)
        }
        
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _text = sqlite3_column_text(_stmt, 0)
            if _text != nil
            {
                let _dayStr = String(cString: _text!)
                _activeDays.insert(_dayStr)
            }
        }
        
        return _activeDays
    }
    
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

