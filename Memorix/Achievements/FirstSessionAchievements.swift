import Foundation
import SQLite

final class FirstSessionAchievements: AchievementEvaluator //OBJECTIVE AC-5.1
{
    static let shared = FirstSessionAchievements()
    // constructor
    private init() {}

    // checks first session
    public func checkFirstSession(database: Connection?, userId: Int, mode: String, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        var _achievementKey: String? = nil

        switch mode
        {
        case "flashcard":
            if facts.frTotalSessions >= 1 && facts.frEndedRecently
            {
                _achievementKey = "review.first_session"
            }
        case "quiz":
            if facts.quizTotalSessions >= 1 && facts.quizEndedRecently
            {
                _achievementKey = "quiz.first_session"
            }
        case "blocks":
            if facts.blocksTotalSessions >= 1 && facts.blocksEndedRecently
            {
                _achievementKey = "blocks.first_session"
            }
        case "memoryLadder":
            if facts.mlTotalSessions >= 1 && facts.mlEndedRecently
            {
                _achievementKey = "ml.first_session"
            }
        case "ticTacToe":
            if facts.tttTotalSessions >= 1 && facts.tttEndedRecently
            {
                _achievementKey = "ttt.first_session"
            }
        default:
            break
        }

        // check if already unlocked before returning
        if let _key = _achievementKey,
           let _database = database,
           !isAlreadyUnlocked(database: _database, userId: userId, key: _key)
        {
            _keys.append(_key)
        }

        return _keys
    }


    // check if achievement is already unlocked
    private func isAlreadyUnlocked(database: Connection?, userId: Int, key: String) -> Bool
    {
        guard let _database = database
        else
        {
            return false
        }

        var _achievementId: Int64 = 0
        let _getAchievementSQL =
            """
            SELECT id
            FROM achievements
            WHERE key=?
            LIMIT 1;
            """

        let _getAchievementStatement = {
            do {
                return Optional(try _database.prepare(_getAchievementSQL, key))
            }
            catch {
                return nil
            }
        }()
        if let _row = _getAchievementStatement?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _achievementId = _id
            }
        }

        if _achievementId == 0
        {
            return false
        }

        let _checkUserSQL =
            """
            SELECT COUNT(1)
            FROM user_achievements
            WHERE user_id=? AND achievement_id=?;
            """

        var _alreadyUnlocked = false

        let _checkUserStatement = {
            do {
                return Optional(try _database.prepare(_checkUserSQL, userId, _achievementId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _checkUserStatement?.makeIterator().next()
        {
            if let _count = _row[0] as? Int64
            {
                _alreadyUnlocked = _count > 0
            }
        }

        return _alreadyUnlocked
    }


    // evaluates this rule
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // use checkFirstSession with mode
        return []
    }
}
