import Foundation
import SQLite

struct AchievementFacts
{
    let frTotalSessions: Int
    let quizTotalSessions: Int
    let blocksTotalSessions: Int
    let mlTotalSessions: Int
    let tttTotalSessions: Int

    let frEndedRecently: Bool
    let quizEndedRecently: Bool
    let blocksEndedRecently: Bool
    let mlEndedRecently: Bool
    let tttEndedRecently: Bool

    let frPerfectOnce: Bool
    let quizPerfectOnce: Bool

    let blocksBestScore: Int
    let mlHighestLevel: Int

    let modesPlayedToday: Int
    let totalQuestions: Int
    let minutesPlayed: Int
    let streakDays: Int

    let frRecentAccuracy: Double?
    let quizRecentAccuracy: Double?
    let blocksRecentAccuracy: Double?
}

func achievementIsAlreadyUnlocked(database: Connection?, userId: Int, key: String) -> Bool
{
    guard let _database = database
    else
    {
        return false
    }

    let _achievementIdSql =
        """
        SELECT id
        FROM achievements
        WHERE key = ?
        LIMIT 1;
        """

    let _achievementStatement: Statement

    do
    {
        _achievementStatement = try _database.prepare(_achievementIdSql, key)
    }
    catch
    {
        return false
    }

    guard let _achievementRow = _achievementStatement.makeIterator().next()
    else
    {
        return false
    }

    guard let _achievementId = _achievementRow[0] as? Int64
    else
    {
        return false
    }

    let _checkSql =
        """
        SELECT COUNT(1)
        FROM user_achievements
        WHERE user_id = ? AND achievement_id = ?;
        """

    let _checkStatement: Statement

    do
    {
        _checkStatement = try _database.prepare(_checkSql, userId, _achievementId)
    }
    catch
    {
        return false
    }

    guard let _checkRow = _checkStatement.makeIterator().next()
    else
    {
        return false
    }

    if let _count = _checkRow[0] as? Int64
    {
        return _count > 0
    }

    if let _count = _checkRow[0] as? Int
    {
        return _count > 0
    }

    return false
}

func addAchievementKey(_ keys: inout [String], database: Connection?, userId: Int, key: String, shouldUnlock: Bool)
{
    if !shouldUnlock
    {
        return
    }

    if achievementIsAlreadyUnlocked(database: database, userId: userId, key: key)
    {
        return
    }

    keys.append(key)
}

final class AchievementsService
{
    static let shared = AchievementsService()

    private init()
    {
    }

    func checkFirstLogin(userId: Int)
    {
        let _database: Connection

        do
        {
            _database = try DatabaseManager.openConnection()
        }
        catch
        {
            return
        }

        if let _key = checkFirstLoginDirect(database: _database, userId: userId)
        {
            unlock(database: _database, userId: userId, keys: [_key])
        }
    }

    func checkFirstSetCreated(userId: Int)
    {
        let _database: Connection

        do
        {
            _database = try DatabaseManager.openConnection()
        }
        catch
        {
            return
        }

        if let _key = checkFirstSetCreatedDirect(database: _database, userId: userId)
        {
            unlock(database: _database, userId: userId, keys: [_key])
        }
    }

    func refreshAllAchievements(database: Connection?, userId: Int)
    {
        checkAndUnlock(database: database, userId: userId, setId: 0, mode: "")
    }

    func checkAndUnlock(database: Connection?, userId: Int, setId: Int, mode: String)
    {
        guard let _database = database
        else
        {
            return
        }

        _database.busyTimeout = 5.0

        let _facts = gatherFacts(database: _database, userId: userId)
        var _keys: [String] = []

        _keys.append(contentsOf: checkOnboardingAchievements(database: _database, userId: userId, facts: _facts))
        _keys.append(contentsOf: checkPerformanceAchievements(database: _database, userId: userId, facts: _facts))
        _keys.append(contentsOf: checkVolumeAchievements(database: _database, userId: userId, facts: _facts))
        _keys.append(contentsOf: checkConsistencyAchievements(database: _database, userId: userId, facts: _facts))

        unlock(database: _database, userId: userId, keys: _keys)
    }

    private func gatherFacts(database: Connection?, userId: Int) -> AchievementFacts
    {
        func scalarInt(_ sql: String, _ params: Binding?...) -> Int64
        {
            guard let _database = database
            else
            {
                return 0
            }

            let _statement: Statement

            do
            {
                _statement = try _database.prepare(sql, Array(params))
            }
            catch
            {
                return 0
            }

            guard let _row = _statement.makeIterator().next()
            else
            {
                return 0
            }

            if let _value = _row[0] as? Int64
            {
                return _value
            }

            if let _value = _row[0] as? Int
            {
                return Int64(_value)
            }

            return 0
        }

        let _frTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM flashcard_review_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL;
            """,
            userId
        )
        let _quizTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM quiz_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL;
            """,
            userId
        )
        let _blocksTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM blocks_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL AND questions_total > 0;
            """,
            userId
        )
        let _mlTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM ladder_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL;
            """,
            userId
        )
        let _tttTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM ttt_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL;
            """,
            userId
        )

        let _frPerfectCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM flashcard_review_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL AND cards_reviewed > 0 AND correct * 1.0 / cards_reviewed >= 1.0
            LIMIT 1;
            """,
            userId
        )
        let _quizPerfectCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM quiz_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL AND questions_total > 0 AND questions_correct * 1.0 / questions_total >= 1.0
            LIMIT 1;
            """,
            userId
        )

        let _blocksBest = scalarInt(
            """
            SELECT MAX(score)
            FROM blocks_sessions
            WHERE user_id = ? AND questions_total > 0;
            """,
            userId
        )
        let _mlHighest = scalarInt(
            """
            SELECT MAX(highest_level_reached)
            FROM ladder_sessions
            WHERE user_id = ?;
            """,
            userId
        )

        let _modesToday = scalarInt(
            """
            SELECT COUNT(DISTINCT m)
            FROM (
                SELECT 'review' AS m
                FROM flashcard_review_sessions
                WHERE user_id = ? AND date(ended_at) = date('now')
                UNION ALL
                SELECT 'quiz'
                FROM quiz_sessions
                WHERE user_id = ? AND date(ended_at) = date('now')
                UNION ALL
                SELECT 'blocks'
                FROM blocks_sessions
                WHERE user_id = ? AND date(ended_at) = date('now') AND questions_total > 0
                UNION ALL
                SELECT 'ladder'
                FROM ladder_sessions
                WHERE user_id = ? AND date(ended_at) = date('now')
                UNION ALL
                SELECT 'ttt'
                FROM ttt_sessions
                WHERE user_id = ? AND date(ended_at) = date('now')
            );
            """,
            userId,
            userId,
            userId,
            userId,
            userId
        )

        let _quizQuestionsTotal = scalarInt(
            """
            SELECT SUM(questions_total)
            FROM quiz_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL;
            """,
            userId
        )
        let _frCardsTotal = scalarInt(
            """
            SELECT SUM(cards_reviewed)
            FROM flashcard_review_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL;
            """,
            userId
        )
        let _blocksQuestionsTotal = scalarInt(
            """
            SELECT SUM(questions_total)
            FROM blocks_sessions
            WHERE user_id = ? AND ended_at IS NOT NULL;
            """,
            userId
        )
        let _ladderQuestionsTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM ladder_round_items i
            JOIN ladder_rounds r ON r.id = i.round_id
            JOIN ladder_sessions s ON s.id = r.session_id
            WHERE s.user_id = ? AND s.ended_at IS NOT NULL;
            """,
            userId
        )
        let _tttQuestionsTotal = scalarInt(
            """
            SELECT SUM(g.remediation_count)
            FROM ttt_games g
            JOIN ttt_sessions s ON s.id = g.session_id
            WHERE s.user_id = ? AND s.ended_at IS NOT NULL;
            """,
            userId
        )
        let _totalQuestions = _quizQuestionsTotal + _frCardsTotal + _blocksQuestionsTotal + _ladderQuestionsTotal + _tttQuestionsTotal

        let _quizDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "quiz_sessions")
        let _frDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "flashcard_review_sessions")
        let _blocksDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "blocks_sessions")
        let _ladderDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "ladder_sessions")
        let _tttDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "ttt_sessions")
        let _minutesPlayed = Int((_quizDuration + _frDuration + _blocksDuration + _ladderDuration + _tttDuration) / 60.0)

        let _frEndedRecently = scalarInt(
            """
            SELECT COUNT(1)
            FROM flashcard_review_sessions
            WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes');
            """,
            userId
        ) > 0
        let _quizEndedRecently = scalarInt(
            """
            SELECT COUNT(1)
            FROM quiz_sessions
            WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes');
            """,
            userId
        ) > 0
        let _blocksEndedRecently = scalarInt(
            """
            SELECT COUNT(1)
            FROM blocks_sessions
            WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes') AND questions_total > 0;
            """,
            userId
        ) > 0
        let _mlEndedRecently = scalarInt(
            """
            SELECT COUNT(1)
            FROM ladder_sessions
            WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes');
            """,
            userId
        ) > 0
        let _tttEndedRecently = scalarInt(
            """
            SELECT COUNT(1)
            FROM ttt_sessions
            WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes');
            """,
            userId
        ) > 0

        var _frRecentAccuracy: Double? = nil

        if _frEndedRecently
        {
            let _cardsReviewed = scalarInt(
                """
                SELECT cards_reviewed
                FROM flashcard_review_sessions
                WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes')
                ORDER BY ended_at DESC
                LIMIT 1;
                """,
                userId
            )
            let _correct = scalarInt(
                """
                SELECT correct
                FROM flashcard_review_sessions
                WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes')
                ORDER BY ended_at DESC
                LIMIT 1;
                """,
                userId
            )

            if _cardsReviewed > 0
            {
                _frRecentAccuracy = Double(_correct) / Double(_cardsReviewed)
            }
        }

        var _quizRecentAccuracy: Double? = nil

        if _quizEndedRecently
        {
            let _questionsTotal = scalarInt(
                """
                SELECT questions_total
                FROM quiz_sessions
                WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes')
                ORDER BY ended_at DESC
                LIMIT 1;
                """,
                userId
            )
            let _questionsCorrect = scalarInt(
                """
                SELECT questions_correct
                FROM quiz_sessions
                WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes')
                ORDER BY ended_at DESC
                LIMIT 1;
                """,
                userId
            )

            if _questionsTotal > 0
            {
                _quizRecentAccuracy = Double(_questionsCorrect) / Double(_questionsTotal)
            }
        }

        var _blocksRecentAccuracy: Double? = nil

        if _blocksEndedRecently
        {
            let _questionsTotal = scalarInt(
                """
                SELECT questions_total
                FROM blocks_sessions
                WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes') AND questions_total > 0
                ORDER BY ended_at DESC
                LIMIT 1;
                """,
                userId
            )
            let _questionsCorrect = scalarInt(
                """
                SELECT questions_correct
                FROM blocks_sessions
                WHERE user_id = ? AND ended_at >= datetime('now','-15 minutes') AND questions_total > 0
                ORDER BY ended_at DESC
                LIMIT 1;
                """,
                userId
            )

            if _questionsTotal > 0
            {
                _blocksRecentAccuracy = Double(_questionsCorrect) / Double(_questionsTotal)
            }
        }

        let _streakStatus: StreakStatus

        if let _database = database
        {
            _streakStatus = StreakTracker.shared.getStatus(userId: userId, database: _database)
        }
        else
        {
            _streakStatus = StreakStatus(visibleDays: 0, daysWithToday: 0, hasDoneToday: false, activeDays: [])
        }

        return AchievementFacts(
            frTotalSessions: Int(_frTotal),
            quizTotalSessions: Int(_quizTotal),
            blocksTotalSessions: Int(_blocksTotal),
            mlTotalSessions: Int(_mlTotal),
            tttTotalSessions: Int(_tttTotal),
            frEndedRecently: _frEndedRecently,
            quizEndedRecently: _quizEndedRecently,
            blocksEndedRecently: _blocksEndedRecently,
            mlEndedRecently: _mlEndedRecently,
            tttEndedRecently: _tttEndedRecently,
            frPerfectOnce: _frPerfectCount > 0,
            quizPerfectOnce: _quizPerfectCount > 0,
            blocksBestScore: Int(_blocksBest),
            mlHighestLevel: Int(_mlHighest),
            modesPlayedToday: Int(_modesToday),
            totalQuestions: Int(_totalQuestions),
            minutesPlayed: _minutesPlayed,
            streakDays: _streakStatus.daysWithToday,
            frRecentAccuracy: _frRecentAccuracy,
            quizRecentAccuracy: _quizRecentAccuracy,
            blocksRecentAccuracy: _blocksRecentAccuracy
        )
    }

    private func sumSessionPlayTime(database: Connection?, userId: Int, tableName: String) -> Double
    {
        guard let _database = database
        else
        {
            return 0.0
        }

        let _sql =
            """
            SELECT started_at, ended_at
            FROM \(tableName)
            WHERE user_id = ? AND ended_at IS NOT NULL;
            """

        let _statement: Statement

        do
        {
            _statement = try _database.prepare(_sql, userId)
        }
        catch
        {
            return 0.0
        }

        var _totalSeconds = 0.0

        for _row in _statement
        {
            guard let _startedAt = _row[0] as? String, let _endedAt = _row[1] as? String
            else
            {
                continue
            }

            guard let _startDate = parseISODate(_startedAt), let _endDate = parseISODate(_endedAt)
            else
            {
                continue
            }

            let _seconds = _endDate.timeIntervalSince(_startDate)

            if _seconds > 0
            {
                _totalSeconds += _seconds
            }
        }

        return _totalSeconds
    }

    private func parseISODate(_ text: String) -> Date?
    {
        let _fractionalFormatter = ISO8601DateFormatter()
        _fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        if let _date = _fractionalFormatter.date(from: text)
        {
            return _date
        }

        let _plainFormatter = ISO8601DateFormatter()
        _plainFormatter.formatOptions = [.withInternetDateTime]

        return _plainFormatter.date(from: text)
    }

    func unlockAchievements(database: Connection?, userId: Int, keys: [String])
    {
        unlock(database: database, userId: userId, keys: keys)
    }

    private func unlock(database: Connection?, userId: Int, keys: [String])
    {
        guard let _database = database
        else
        {
            return
        }

        let _sql =
            """
            INSERT OR IGNORE INTO user_achievements(user_id, achievement_id, unlocked_at)
            SELECT ?, a.id, strftime('%Y-%m-%dT%H:%M:%fZ','now')
            FROM achievements a
            WHERE a.key = ?;
            """

        var _newlyUnlocked: [String] = []

        for _key in keys
        {
            do
            {
                try _database.run(_sql, userId, _key)
            }
            catch
            {
                continue
            }

            if _database.changes > 0
            {
                _newlyUnlocked.append(_key)
            }
        }

        if !_newlyUnlocked.isEmpty
        {
            AchievementNotificationManager.shared.notifyAchievementsUnlocked(achievementKeys: _newlyUnlocked)
        }
    }
}
