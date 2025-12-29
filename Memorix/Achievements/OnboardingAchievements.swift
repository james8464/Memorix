// humanised

import Foundation
import SQLite3

final class OnboardingAchievements: AchievementEvaluator
{
    static let shared = OnboardingAchievements()
    private init() {}
    
    public func checkFirstLogin(db: OpaquePointer?, userId: Int) -> [String]
    {
        var _keys: [String] = []
        
        guard let _db = db else
        {
            return _keys
        }
        
        let _checkAlreadyUnlockedSQL = """
            SELECT COUNT(1) FROM user_achievements ua
            JOIN achievements a ON ua.achievement_id = a.id
            WHERE ua.user_id = ? AND a.key = 'onboarding.first_login';
        """
        
        var _stmt: OpaquePointer?
        var _alreadyUnlocked = false
        
        if sqlite3_prepare_v2(_db, _checkAlreadyUnlockedSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _count = sqlite3_column_int64(_stmt, 0)
                _alreadyUnlocked = _count > 0
            }
            sqlite3_finalize(_stmt)
        }
        
        if _alreadyUnlocked
        {
            return _keys
        }
        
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
    
    // public method to check first set created achievement
    public func checkFirstSetCreated(db: OpaquePointer?, userId: Int) -> [String]
    {
        var _keys: [String] = []
        
        // first, check if the user has already unlocked this achievement
        guard let _db = db else
        {
            return _keys
        }
        
        let _checkAlreadyUnlockedSQL = """
            SELECT COUNT(1) FROM user_achievements ua
            JOIN achievements a ON ua.achievement_id = a.id
            WHERE ua.user_id = ? AND a.key = 'set.first_created';
        """
        
        var _stmt: OpaquePointer?
        var _alreadyUnlocked = false
        
        if sqlite3_prepare_v2(_db, _checkAlreadyUnlockedSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _count = sqlite3_column_int64(_stmt, 0)
                _alreadyUnlocked = _count > 0
            }
            sqlite3_finalize(_stmt)
        }
        
        // if already unlocked, return empty array
        if _alreadyUnlocked
        {
            return _keys
        }
        
        // check if this is the user's first set
        let _sql = "SELECT COUNT(1) FROM flashcard_sets WHERE user_id = ?;"
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _count = sqlite3_column_int64(_stmt, 0)
                if _count == 1  // this is the first set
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
        // not used directly - use checkFirstLogin or checkFirstSetCreated
        return []
    }
}

