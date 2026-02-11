import Foundation
import SQLite

final class VolumeAchievements: AchievementEvaluator //OBJECTIVE AC-5.1, AC-3.1
{
    static let shared = VolumeAchievements()
    // constructor
    private init() {}

    // checks volume
    public func checkVolume(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []

        if facts.totalQuestions >= 100
        {
            _keys.append("volume.100_questions")
        }
        if facts.totalQuestions >= 500
        {
            _keys.append("volume.500_questions")
        }
        if facts.totalQuestions >= 1000
        {
            _keys.append("volume.1000_questions")
        }
        if facts.totalQuestions >= 2000
        {
            _keys.append("volume.2000_questions")
        }
        if facts.totalQuestions >= 3000
        {
            _keys.append("volume.3000_questions")
        }
        if facts.totalQuestions >= 5000
        {
            _keys.append("volume.5000_questions")
        }

        return _keys
    }

    // evaluates this rule
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkVolume(database: database, userId: userId, facts: facts)
    }
}
