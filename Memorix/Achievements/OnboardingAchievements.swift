import Foundation
import SQLite

func checkOnboardingAchievements(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
{
    var _keys: [String] = []

    let _hasSessions = facts.frTotalSessions > 0 ||
                       facts.quizTotalSessions > 0 ||
                       facts.blocksTotalSessions > 0 ||
                       facts.mlTotalSessions > 0 ||
                       facts.tttTotalSessions > 0

    addAchievementKey(&_keys, database: database, userId: userId, key: "onboarding.first_login", shouldUnlock: !_hasSessions)

    return _keys
}

func checkFirstLoginDirect(database: Connection?, userId: Int) -> String?
{
    if achievementIsAlreadyUnlocked(database: database, userId: userId, key: "onboarding.first_login")
    {
        return nil
    }

    guard let _database = database
    else
    {
        return nil
    }

    let _sql =
        """
        SELECT CASE
            WHEN EXISTS (
                SELECT 1
                FROM flashcard_review_sessions
                WHERE user_id = ?
                UNION ALL
                SELECT 1
                FROM quiz_sessions
                WHERE user_id = ?
                UNION ALL
                SELECT 1
                FROM blocks_sessions
                WHERE user_id = ? AND questions_total > 0
                UNION ALL
                SELECT 1
                FROM ladder_sessions
                WHERE user_id = ?
                UNION ALL
                SELECT 1
                FROM ttt_sessions
                WHERE user_id = ?
            ) THEN 0
            ELSE 1
        END AS is_first_login;
        """

    let _statement: Statement

    do
    {
        _statement = try _database.prepare(_sql, userId, userId, userId, userId, userId)
    }
    catch
    {
        return nil
    }

    guard let _row = _statement.makeIterator().next()
    else
    {
        return nil
    }

    if let _result = _row[0] as? Int64, _result == 1
    {
        return "onboarding.first_login"
    }

    if let _result = _row[0] as? Int, _result == 1
    {
        return "onboarding.first_login"
    }

    return nil
}

func checkFirstSetCreatedDirect(database: Connection?, userId: Int) -> String?
{
    if achievementIsAlreadyUnlocked(database: database, userId: userId, key: "set.first_created")
    {
        return nil
    }

    guard let _database = database
    else
    {
        return nil
    }

    let _sql =
        """
        SELECT COUNT(1)
        FROM flashcard_sets
        WHERE user_id = ?;
        """

    let _statement: Statement

    do
    {
        _statement = try _database.prepare(_sql, userId)
    }
    catch
    {
        return nil
    }

    guard let _row = _statement.makeIterator().next()
    else
    {
        return nil
    }

    if let _count = _row[0] as? Int64, _count == 1
    {
        return "set.first_created"
    }

    if let _count = _row[0] as? Int, _count == 1
    {
        return "set.first_created"
    }

    return nil
}
