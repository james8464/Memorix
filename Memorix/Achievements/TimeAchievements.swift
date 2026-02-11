import Foundation
import SQLite

final class TimeAchievements: AchievementEvaluator //OBJECTIVE AC-5.1, AC-3.3
{
    static let shared = TimeAchievements()
    // constructor
    private init() {}

    // checks time
    public func checkTime(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []

        if facts.minutesPlayed >= 30
        {
            _keys.append("time.play_30_min_total")
        }
        if facts.minutesPlayed >= 120
        {
            _keys.append("time.play_120_min_total")
        }
        if facts.minutesPlayed >= 300
        {
            _keys.append("time.300_min")
        }
        if facts.minutesPlayed >= 600
        {
            _keys.append("time.600_min")
        }
        if facts.minutesPlayed >= 1200
        {
            _keys.append("time.1200_min")
        }

        return _keys
    }


    // evaluates this rule
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkTime(database: database, userId: userId, facts: facts)
    }
}
