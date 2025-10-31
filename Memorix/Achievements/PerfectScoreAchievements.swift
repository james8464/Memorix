import Foundation
import SQLite3

// Evaluates perfect score achievements
final class PerfectScoreAchievements: AchievementEvaluator
{
    static let shared = PerfectScoreAchievements()
    private init() {}
    
    // Public method to check perfect score achievements
    public func checkPerfectScores(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if facts.frPerfectOnce
        {
            _keys.append("review.perfect_100_once")
        }
        
        if facts.quizPerfectOnce
        {
            _keys.append("quiz.perfect_100_once")
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkPerfectScores(db: db, userId: userId, facts: facts)
    }
}

