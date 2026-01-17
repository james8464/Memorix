/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()`
 * - All SQL execution now uses raw SQL strings via `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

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
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get achievement ID first
        var _achievementId: Int64 = 0
        let _getAchievementSQL = "SELECT id FROM achievements WHERE key='onboarding.first_login' LIMIT 1;"
        let _getAchievementStmt = try? _db.prepare(_getAchievementSQL)
        if let _row = _getAchievementStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _achievementId = _id
            }
        }
        
        if _achievementId == 0
        {
            return _keys
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // check if user has this achievement
        let _checkUserSQL = "SELECT COUNT(1) FROM user_achievements WHERE user_id=? AND achievement_id=?;"
        var _alreadyUnlocked = false
        
        let _checkUserStmt = try? _db.prepare(_checkUserSQL, userId, _achievementId)
        if let _row = _checkUserStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _count = _row[0] as? Int64
            {
                _alreadyUnlocked = _count > 0
            }
        }
        
        if _alreadyUnlocked
        {
            return _keys
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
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
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _isFirst = _row[0] as? Int64, _isFirst == 1
            {
                _keys.append("onboarding.first_login")
            }
        }
        
        return _keys
    }
    
    // public method to check first set created achievement
    public func checkFirstSetCreated(db: Connection?, userId: Int) -> [String]
    {
        var _keys: [String] = []
        
        // first, check if the user has already unlocked this achievement
        guard let _db = db else
        {
            return _keys
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get achievement ID first
        var _achievementId: Int64 = 0
        let _getAchievementSQL = "SELECT id FROM achievements WHERE key='set.first_created' LIMIT 1;"
        let _getAchievementStmt = try? _db.prepare(_getAchievementSQL)
        if let _row = _getAchievementStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _achievementId = _id
            }
        }
        
        if _achievementId == 0
        {
            return _keys
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // check if user has this achievement
        let _checkUserSQL = "SELECT COUNT(1) FROM user_achievements WHERE user_id=? AND achievement_id=?;"
        var _alreadyUnlocked = false
        
        let _checkUserStmt = try? _db.prepare(_checkUserSQL, userId, _achievementId)
        if let _row = _checkUserStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _count = _row[0] as? Int64
            {
                _alreadyUnlocked = _count > 0
            }
        }
        
        // if already unlocked, return empty array
        if _alreadyUnlocked
        {
            return _keys
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // check if this is the user's first set
        let _sql = "SELECT COUNT(1) FROM flashcard_sets WHERE user_id = ?;"
        
        let _stmt = try? _db.prepare(_sql, userId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _count = _row[0] as? Int64, _count == 1  // this is the first set
            {
                _keys.append("set.first_created")
            }
        }
        
        return _keys
    }
    
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // not used directly - use checkFirstLogin or checkFirstSetCreated
        return []
    }
}
