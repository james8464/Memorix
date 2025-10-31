import Foundation
import SQLite3

// Evaluates variety-based achievements (playing multiple modes)
final class VarietyAchievements: AchievementEvaluator
{
    static let shared = VarietyAchievements()
    private init() {}
    
    // Public method to check variety achievements
    public func checkVariety(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        // Play 3 different modes in one day
        if facts.modesPlayedToday >= 3
        {
            _keys.append("variety.play_3_modes_day")
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkVariety(db: db, userId: userId, facts: facts)
    }
}

