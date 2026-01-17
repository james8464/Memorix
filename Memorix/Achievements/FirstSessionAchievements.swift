/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()`
 * - Fixed bug: removed duplicate binding of key string to parameter 2 (should only bind achievement_id)
 */

// humanised

import Foundation
import SQLite

final class FirstSessionAchievements: AchievementEvaluator
{
    static let shared = FirstSessionAchievements()
    private init() {}
    
    public func checkFirstSession(db: Connection?, userId: Int, mode: String, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        var _achievementKey: String? = nil
        
        switch mode
        {
        case "flashcard":
            if facts.frTotalSessions >= 1 && facts.frEndedRecently
            {
                _achievementKey = "review.first_session"
            }
        case "quiz":
            if facts.quizTotalSessions >= 1 && facts.quizEndedRecently
            {
                _achievementKey = "quiz.first_session"
            }
        case "blocks":
            if facts.blocksTotalSessions >= 1 && facts.blocksEndedRecently
            {
                _achievementKey = "blocks.first_session"
            }
        case "memoryLadder":
            if facts.mlTotalSessions >= 1 && facts.mlEndedRecently
            {
                _achievementKey = "ml.first_session"
            }
        case "ticTacToe":
            if facts.tttTotalSessions >= 1 && facts.tttEndedRecently
            {
                _achievementKey = "ttt.first_session"
            }
        default:
            break
        }
        
        // check if already unlocked before returning
        if let _key = _achievementKey,
           let _db = db,
           !isAlreadyUnlocked(db: _db, userId: userId, key: _key)
        {
            _keys.append(_key)
        }
        
        return _keys
    }
    
    // check if achievement is already unlocked
    private func isAlreadyUnlocked(db: Connection?, userId: Int, key: String) -> Bool
    {
        guard let _db = db else { return false }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get achievement ID first
        var _achievementId: Int64 = 0
        let _getAchievementSQL = "SELECT id FROM achievements WHERE key=? LIMIT 1;"
        let _getAchievementStmt = try? _db.prepare(_getAchievementSQL, key)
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
            return false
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
        
        return _alreadyUnlocked
    }
    
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // not used directly - use checkFirstSession with mode parameter
        return []
    }
}
