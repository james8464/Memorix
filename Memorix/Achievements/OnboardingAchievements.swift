import Foundation
import SQLite

final class OnboardingAchievements: AchievementEvaluator //OBJECTIVE AC-5.1
{
    static let shared = OnboardingAchievements()
    // constructor
    private init() {}


    // checks first login
    public func checkFirstLogin(database: Connection?, userId: Int) -> [String]
    {
        var _keys: [String] = []

        guard let _database = database
        else
        {
            return []
        }

        var _achievementId: Int64 = 0
        let _getAchievementSQL =
            """
            SELECT id
            FROM achievements
            WHERE key='onboarding.first_login'
            LIMIT 1;
            """

        let _getAchievementStatement = {
            do {
                return Optional(try _database.prepare(_getAchievementSQL))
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
            return _keys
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

        if _alreadyUnlocked
        {
            return _keys
        }


        // check if user has done anything yet
        let _sql =
            """
            SELECT CASE WHEN EXISTS ( SELECT 1
            FROM flashcard_review_sessions
            WHERE user_id = ?
            UNION ALL SELECT 1
            FROM quiz_sessions
            WHERE user_id = ?
            UNION ALL SELECT 1
            FROM blocks_sessions
            WHERE user_id = ?
            UNION ALL SELECT 1
            FROM ladder_sessions
            WHERE user_id = ?
            UNION ALL SELECT 1
            FROM ttt_sessions
            WHERE user_id = ? ) THEN 0 ELSE 1 END AS is_first_login;
            """

        let _statement = {
            do {
                return Optional(try _database.prepare(_sql, userId, userId, userId, userId, userId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _statement?.makeIterator().next()
        {
            if let _isFirst = _row[0] as? Int64, _isFirst == 1
            {
                _keys.append("onboarding.first_login")
            }
        }

        return _keys
    }


    // first set created
    public func checkFirstSetCreated(database: Connection?, userId: Int) -> [String]
    {
        var _keys: [String] = []

        // check if already unlocked
        guard let _database = database
        else
        {
            return _keys
        }

        var _achievementId: Int64 = 0
        let _getAchievementSQL =
            """
            SELECT id
            FROM achievements
            WHERE key='set.first_created'
            LIMIT 1;
            """

        let _getAchievementStatement = {
            do {
                return Optional(try _database.prepare(_getAchievementSQL))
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
            return _keys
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

        // already unlocked
        if _alreadyUnlocked
        {
            return _keys
        }


        let _sql =
            """
            SELECT COUNT(1)
            FROM flashcard_sets
            WHERE user_id = ?;
            """

        let _statement = {
            do {
                return Optional(try _database.prepare(_sql, userId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _statement?.makeIterator().next()
        {
            if let _count = _row[0] as? Int64, _count == 1
            {
                _keys.append("set.first_created")
            }
        }

        return _keys
    }

    // evaluates this rule
    func evaluate(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // handled elsewhere
        return []
    }
}
