// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class FirstSessionAchievements: AchievementEvaluator
{
    static let shared = FirstSessionAchievements()
    private init() {}
    
    public func checkFirstSession(db: OpaquePointer?, userId: Int, mode: String, facts: AchievementFacts) -> [String]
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
    private func isAlreadyUnlocked(db: OpaquePointer?, userId: Int, key: String) -> Bool
    {
        guard let _db = db else { return false }
        
        let _sql = """
            SELECT COUNT(1) FROM user_achievements ua
            JOIN achievements a ON ua.achievement_id = a.id
            WHERE ua.user_id = ? AND a.key = ?;
        """
        
        var _stmt: OpaquePointer?
        var _alreadyUnlocked = false
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_text(_stmt, 2, (key as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _count = sqlite3_column_int64(_stmt, 0)
                _alreadyUnlocked = _count > 0
            }
            sqlite3_finalize(_stmt)
        }
        
        return _alreadyUnlocked
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // not used directly - use checkFirstSession with mode parameter
        return []
    }
}

