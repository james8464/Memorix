import Foundation
import SQLite


final class PerfectScoreAchievements: AchievementEvaluator
{
    static let shared = PerfectScoreAchievements()
    // sets up instance
    private init() {}

    // handles
    public func checkPerfectScores(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []

        if facts.frPerfectOnce
        {
            _keys.append("review.perfect_100_once")
        }


        if facts.quizPerfectOnce
        {
            _keys.append("quiz.perfect_100_once")
        }

        return _keys
    }

    // handles
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkPerfectScores(database: database, userId: userId, facts: facts)
    }
}
