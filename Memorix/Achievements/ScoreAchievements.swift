// humanised

import Foundation
import SQLite3

final class ScoreAchievements: AchievementEvaluator
{
    static let shared = ScoreAchievements()
    private init() {}
    
    public func checkScores(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if facts.blocksBestScore >= 500
        {
            _keys.append("blocks.score_500")
        }
        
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

