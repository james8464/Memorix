import Foundation
import SQLite

final class ScoreAchievements: AchievementEvaluator //OBJECTIVE AC-5.1, AC-2.3, AC-2.4
{
    static let shared = ScoreAchievements()
    // constructor
    private init() {}

    // checks scores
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

    // evaluates this rule
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkScores(database: database, userId: userId, facts: facts)
    }
}
