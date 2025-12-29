// humanised

import Foundation
import SQLite3

final class StreakAchievements: AchievementEvaluator
{
    static let shared = StreakAchievements()
    private init() {}
    
    public func checkStreak(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if facts.streakDays >= 3
        {
            _keys.append("streak.3_days")
        }
        if facts.streakDays >= 7
        {
            _keys.append("streak.7_days")
        }
        if facts.streakDays >= 14
        {
            _keys.append("streak.14_days")
        }
        if facts.streakDays >= 30
        {
            _keys.append("streak.30_days")
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkStreak(db: db, userId: userId, facts: facts)
    }
}

