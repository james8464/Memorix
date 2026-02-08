import Foundation
import SQLite

final class ScoreAchievements: AchievementEvaluator
{
    static let shared = ScoreAchievements()
    // sets up instance
    private init() {}

    // handles
    public func checkScores(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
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

    // handles
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkScores(database: database, userId: userId, facts: facts)
    }
}
