import Foundation
import SQLite3

// Evaluates onboarding achievements (first login, first set created)
final class OnboardingAchievements: AchievementEvaluator
{
    static let shared = OnboardingAchievements()
    private init() {}
    
    // Public method to check first login achievement
    public func checkFirstLogin(db: OpaquePointer?, userId: Int) -> [String]
    {
        var _keys: [String] = []
        
        // Check if this is the user's first login by checking if they have any previous sessions
        guard let _db = db else { return _keys }
        
        let _sql = """
            SELECT 
                CASE 
                    WHEN EXISTS (
                        SELECT 1 FROM flashcard_review_sessions WHERE user_id = ?
                        UNION ALL
                        SELECT 1 FROM quiz_sessions WHERE user_id = ?
                        UNION ALL
                        SELECT 1 FROM blocks_sessions WHERE user_id = ?
                        UNION ALL
                        SELECT 1 FROM ladder_sessions WHERE user_id = ?
                        UNION ALL
                        SELECT 1 FROM ttt_sessions WHERE user_id = ?
                    ) THEN 0
                    ELSE 1
                END AS is_first_login;
        """
        
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 4, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 5, sqlite3_int64(userId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _isFirst = sqlite3_column_int64(_stmt, 0)
                if _isFirst == 1
                {
                    _keys.append("onboarding.first_login")
                }
            }
            sqlite3_finalize(_stmt)
        }
        
        return _keys
    }
    
    // Public method to check first set created achievement
    public func checkFirstSetCreated(db: OpaquePointer?, userId: Int) -> [String]
    {
        var _keys: [String] = []
        
        // Check if this is the user's first set
        guard let _db = db else { return _keys }
        
        let _sql = "SELECT COUNT(1) FROM flashcard_sets WHERE user_id = ?;"
        
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _count = sqlite3_column_int64(_stmt, 0)
                if _count == 1  // This is the first set
                {
                    _keys.append("set.first_created")
                }
            }
            sqlite3_finalize(_stmt)
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // Not used directly - use checkFirstLogin or checkFirstSetCreated
        return []
    }
}

