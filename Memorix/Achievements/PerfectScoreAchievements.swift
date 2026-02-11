import Foundation
import SQLite


final class PerfectScoreAchievements: AchievementEvaluator //OBJECTIVE AC-5.1, AC-2.1
{
    static let shared = PerfectScoreAchievements()
    // constructor
    private init() {}

    // checks perfect scores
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

    // evaluates this rule
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkPerfectScores(database: database, userId: userId, facts: facts)
    }
}
