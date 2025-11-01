import Foundation
import SQLite3

// Simple streak tracking system
// Tracks user streaks based on completed game sessions across all modes
public final class StreakTracker
{
    public static let shared = StreakTracker()
    
    private init() {}
    
    // Computes the current streak (consecutive days with completed sessions)
    public func getStreak(userId: Int) -> Int
    {
        guard let db = openDatabase() else { return 0 }
        defer { sqlite3_close(db) }
        
        let activeDays = getActiveDays(userId: userId, db: db)
        return calculateConsecutiveDays(from: activeDays)
    }
    
    // Gets all days that have completed sessions (for calendar display)
    public func getActiveDays(userId: Int) -> Set<String>
    {
        guard let db = openDatabase() else { return [] }
        defer { sqlite3_close(db) }
        
        return getActiveDays(userId: userId, db: db)
    }
    
    // Opens database connection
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
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else
        {
            return nil
        }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        return db
    }
    
    // Gets distinct days with completed sessions
    private func getActiveDays(userId: Int, db: OpaquePointer?) -> Set<String>
    {
        guard let db = db else { return [] }
        
        var activeDays = Set<String>()
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        
        // Query all session tables for completed sessions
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
        
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_int64(stmt, 3, sqlite3_int64(userId))
        sqlite3_bind_int64(stmt, 4, sqlite3_int64(userId))
        sqlite3_bind_int64(stmt, 5, sqlite3_int64(userId))
        defer { sqlite3_finalize(stmt) }
        
        while sqlite3_step(stmt) == SQLITE_ROW
        {
            if let text = sqlite3_column_text(stmt, 0)
            {
                let dayStr = String(cString: text)
                activeDays.insert(dayStr)
            }
        }
        
        return activeDays
    }
    
    // Calculates consecutive days from today backwards
    private func calculateConsecutiveDays(from activeDays: Set<String>) -> Int
    {
        guard !activeDays.isEmpty else { return 0 }
        
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var expectedDate = today
        var consecutiveDays = 0
        var isConsecutive = true
        
        // Sort dates descending (most recent first)
        let sortedDates = activeDays
            .compactMap { formatter.date(from: $0) }
            .map { calendar.startOfDay(for: $0) }
            .sorted(by: >)
        
        for sessionDate in sortedDates where isConsecutive
        {
            if calendar.isDate(sessionDate, inSameDayAs: expectedDate)
            {
                consecutiveDays += 1
                // Move to previous day
                expectedDate = calendar.date(byAdding: .day, value: -1, to: expectedDate) ?? expectedDate
            }
            else
            {
                // Gap found, streak is broken
                isConsecutive = false
            }
        }
        
        return consecutiveDays
    }
}

