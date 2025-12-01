import Foundation
import SQLite3

// simple streak tracking system
// tracks user streaks based on completed game sessions across all modes
public final class StreakTracker
{
    public static let shared = StreakTracker()
    
    private init() {}
    
    // computes the current streak (consecutive days with completed sessions)
    public func getStreak(userId: Int) -> Int
    {
        guard let db = openDatabase() else 
        {
            return 0
        }
        defer 
        {
            sqlite3_close(db)
        }
        
        let activeDays = getActiveDays(userId: userId, db: db)
        let streak = calculateConsecutiveDays(from: activeDays)
        return streak
    }
    
    // gets all days that have completed sessions (for calendar display)
    public func getActiveDays(userId: Int) -> Set<String>
    {
        guard let db = openDatabase() else 
        {
            return []
        }
        defer 
        {
            sqlite3_close(db)
        }
        
        let days = getActiveDays(userId: userId, db: db)
        return days
    }
    
    // opens database connection
    private func openDatabase() -> OpaquePointer?
    {
        // make sure database exists first
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return nil
        }
        
        // try to open the database
        var db: OpaquePointer?
        let dbPath = DatabaseManager.databaseURL.path
        let result = sqlite3_open(dbPath, &db)
        
        if result != SQLITE_OK
        {
            return nil
        }
        
        // enable foreign keys
        sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        return db
    }
    
    // gets distinct days with completed sessions
    private func getActiveDays(userId: Int, db: OpaquePointer?) -> Set<String>
    {
        guard let db = db else 
        {
            return []
        }
        
        var activeDays = Set<String>()
        
        // set up date formatter
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        
        // query all session tables for completed sessions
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
        
        // prepare the SQL statement
        var stmt: OpaquePointer?
        let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        
        if prepareResult != SQLITE_OK
        {
            return []
        }
        
        // bind the user ID to all 5 placeholders
        let userIdInt64 = sqlite3_int64(userId)
        sqlite3_bind_int64(stmt, 1, userIdInt64)
        sqlite3_bind_int64(stmt, 2, userIdInt64)
        sqlite3_bind_int64(stmt, 3, userIdInt64)
        sqlite3_bind_int64(stmt, 4, userIdInt64)
        sqlite3_bind_int64(stmt, 5, userIdInt64)
        
        defer 
        {
            sqlite3_finalize(stmt)
        }
        
        // execute the query and collect results
        while sqlite3_step(stmt) == SQLITE_ROW
        {
            let text = sqlite3_column_text(stmt, 0)
            if text != nil
            {
                let dayStr = String(cString: text!)
                activeDays.insert(dayStr)
            }
        }
        
        return activeDays
    }
    
    // calculates consecutive days from today backwards
    private func calculateConsecutiveDays(from activeDays: Set<String>) -> Int
    {
        // no active days means no streak
        if activeDays.isEmpty
        {
            return 0
        }
        
        // set up date formatter
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var expectedDate = today
        var consecutiveDays = 0
        var isConsecutive = true
        
        // convert string dates to actual dates
        var dates: [Date] = []
        for dayString in activeDays
        {
            if let date = formatter.date(from: dayString)
            {
                let dayStart = calendar.startOfDay(for: date)
                dates.append(dayStart)
            }
        }
        
        // sort dates with most recent first
        dates.sort { $0 > $1 }
        
        // check each date to see if it continues the streak
        for sessionDate in dates
        {
            if !isConsecutive
            {
                break
            }
            
            let isSameDay = calendar.isDate(sessionDate, inSameDayAs: expectedDate)
            if isSameDay
            {
                consecutiveDays += 1
                
                // move to previous day for next check
                if let previousDay = calendar.date(byAdding: .day, value: -1, to: expectedDate)
                {
                    expectedDate = previousDay
                }
                // if we can't get previous day, keep current date (shouldn't happen)
            }
            else
            {
                // gap found, streak is broken
                isConsecutive = false
            }
        }
        
        return consecutiveDays
    }
}

