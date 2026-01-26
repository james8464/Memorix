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
        
        var _achievementId: Int64 = 0
        let _getAchievementSQL = "SELECT id FROM achievements WHERE key=? LIMIT 1;"
        let _getAchievementStmt = try? _db.prepare(_getAchievementSQL, key)
        if let _row = _getAchievementStmt?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _achievementId = _id
            }
        }
        
        if _achievementId == 0
        {
            return false
        }
        
        let _checkUserSQL = "SELECT COUNT(1) FROM user_achievements WHERE user_id=? AND achievement_id=?;"
        var _alreadyUnlocked = false
        
        let _checkUserStmt = try? _db.prepare(_checkUserSQL, userId, _achievementId)
        if let _row = _checkUserStmt?.makeIterator().next()
        {
            if let _count = _row[0] as? Int64
            {
                _alreadyUnlocked = _count > 0
            }
        }
        
        return _alreadyUnlocked
    }
    
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // use checkFirstSession with mode
        return []
    }
}
