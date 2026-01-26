import Foundation
import SQLite

final class OnboardingAchievements: AchievementEvaluator
{
    static let shared = OnboardingAchievements()
    private init() {}
    
    public func checkFirstLogin(db: Connection?, userId: Int) -> [String]
    {
        var _keys: [String] = []
        
        guard let _db = db else
        {
            return _keys
        }
        
        var _achievementId: Int64 = 0
        let _getAchievementSQL = """
            SELECT id
            FROM achievements
            WHERE key='onboarding.first_login'
            LIMIT 1;
        """
        let _getAchievementStmt = try? _db.prepare(_getAchievementSQL)
        if let _row = _getAchievementStmt?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _achievementId = _id
            }
        }
        
        if _achievementId == 0
        {
            return _keys
        }
        
        let _checkUserSQL = """
            SELECT COUNT(1)
            FROM user_achievements
            WHERE user_id=?
              AND achievement_id=?;
        """
        var _alreadyUnlocked = false
        
        let _checkUserStmt = try? _db.prepare(_checkUserSQL, userId, _achievementId)
        if let _row = _checkUserStmt?.makeIterator().next()
        {
            if let _count = _row[0] as? Int64
            {
                _alreadyUnlocked = _count > 0
            }
        }
        
        if _alreadyUnlocked
        {
            return _keys
        }
        
        // check if user has done anything yet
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
        
        let _stmt = try? _db.prepare(_sql, userId, userId, userId, userId, userId)
        if let _row = _stmt?.makeIterator().next()
        {
            if let _isFirst = _row[0] as? Int64, _isFirst == 1
            {
                _keys.append("onboarding.first_login")
            }
        }
        
        return _keys
    }
    
    // first set created
    public func checkFirstSetCreated(db: Connection?, userId: Int) -> [String]
    {
        var _keys: [String] = []
        
        // check if already unlocked
        guard let _db = db else
        {
            return _keys
        }
        
        var _achievementId: Int64 = 0
        let _getAchievementSQL = """
            SELECT id
            FROM achievements
            WHERE key='set.first_created'
            LIMIT 1;
        """
        let _getAchievementStmt = try? _db.prepare(_getAchievementSQL)
        if let _row = _getAchievementStmt?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _achievementId = _id
            }
        }
        
        if _achievementId == 0
        {
            return _keys
        }
        
        let _checkUserSQL = """
            SELECT COUNT(1)
            FROM user_achievements
            WHERE user_id=?
              AND achievement_id=?;
        """
        var _alreadyUnlocked = false
        
        let _checkUserStmt = try? _db.prepare(_checkUserSQL, userId, _achievementId)
        if let _row = _checkUserStmt?.makeIterator().next()
        {
            if let _count = _row[0] as? Int64
            {
                _alreadyUnlocked = _count > 0
            }
        }
        
        // already unlocked
        if _alreadyUnlocked
        {
            return _keys
        }

        let _sql = """
            SELECT COUNT(1)
            FROM flashcard_sets
            WHERE user_id = ?;
        """
        
        let _stmt = try? _db.prepare(_sql, userId)
        if let _row = _stmt?.makeIterator().next()
        {
            if let _count = _row[0] as? Int64, _count == 1  // this is the first set
            {
                _keys.append("set.first_created")
            }
        }
        
        return _keys
    }
    
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // handled elsewhere
        return []
    }
}
