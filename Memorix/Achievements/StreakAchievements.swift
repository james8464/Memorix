import Foundation
import SQLite

final class StreakAchievements: AchievementEvaluator //OBJECTIVE AC-5.1, AC-4.1
{
    static let shared = StreakAchievements()
    // constructor
    private init() {}

    // checks streak
    public func checkStreak(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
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

    // evaluates this rule
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkStreak(database: database, userId: userId, facts: facts)
    }
}
