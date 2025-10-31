import Foundation
import SQLite3

// Evaluates score-based achievements (blocks score 500, ML level 5, etc.)
final class ScoreAchievements: AchievementEvaluator
{
    static let shared = ScoreAchievements()
    private init() {}
    
    // Public method to check score achievements
    public func checkScores(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        // Blocks score achievements
        if facts.blocksBestScore >= 500
        {
            _keys.append("blocks.score_500")
        }
        
        // Memory Ladder level achievements
        if facts.mlHighestLevel >= 5
        {
            _keys.append("ml.level_5")
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkScores(db: db, userId: userId, facts: facts)
    }
}

