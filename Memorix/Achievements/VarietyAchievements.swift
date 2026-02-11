import Foundation
import SQLite

final class VarietyAchievements: AchievementEvaluator //OBJECTIVE AC-5.1, AC-4.2
{
    static let shared = VarietyAchievements()
    // constructor
    private init() {}

    // checks variety
    public func checkVariety(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []

        if facts.modesPlayedToday >= 3
        {
            _keys.append("variety.play_3_modes_day")
        }

        return _keys
    }


    // evaluates this rule
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkVariety(database: database, userId: userId, facts: facts)
    }
}
