import Foundation
import SQLite

final class AchievementsService
{
    static let shared = AchievementsService()
    // constructor
    private init() {}


    // checks first login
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


    // checks first set created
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

    // checks all achievements for an existing account
    func refreshAllAchievements(database: Connection?, userId: Int)
    {
        guard database != nil
        else
        {
            return
        }

        let _modes: [String] = ["flashcard", "quiz", "blocks", "memoryLadder", "ticTacToe"]

        for _mode in _modes
        {
            checkAndUnlock(database: database, userId: userId, setId: 0, mode: _mode)
        }
    }


    // check rules after session ends
    func checkAndUnlock(database: Connection?, userId: Int, setId: Int, mode: String) //OBJECTIVE AC-5.1
    {
        guard let _database = database
        else
        {
            return
        }
        _database.busyTimeout = 5.0

        // compute facts via SQL
        let _facts = gatherFacts(database: _database, userId: userId, mode: mode)

        // collect achievement keys from individual check functions
        var _keys: [String] = []

        // onboarding achievements
        let _globalCheckFirstLogin: (Connection?, Int, AchievementFacts) -> String? = Memorix.checkFirstLogin
        let _globalCheckFirstSetCreated: (Connection?, Int, AchievementFacts) -> String? = Memorix.checkFirstSetCreated

        if let _key = _globalCheckFirstLogin(_database, userId, _facts)
        {
            _keys.append(_key)
        }
        if let _key = _globalCheckFirstSetCreated(_database, userId, _facts)
        {
            _keys.append(_key)
        }

        // first session achievements
        if let _key = checkFirstReview(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }
        if let _key = checkFirstQuiz(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }
        if let _key = checkBlockParty(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }
        if let _key = checkFirstLadder(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }
        if let _key = checkOpeningMove(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }

        // perfect score achievements
        if let _key = checkPerfectRecall(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }
        if let _key = checkQuizAce(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }

        // score/level achievements
        if let _key = checkGettingThere(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }
        if let _key = checkClimber(database: _database, userId: userId, facts: _facts)
        {
            _keys.append(_key)
        }

        // session count achievements - review
        if let _key = checkReview10(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReview25(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReview50(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReview100(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - quiz
        if let _key = checkQuiz10(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuiz25(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuiz50(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuiz100(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - blocks
        if let _key = checkBlocks10(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocks25(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocks50(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocks100(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - ladder
        if let _key = checkLadder10(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadder25(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadder50(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadder100(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - tic tac toe
        if let _key = checkBoard10(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoard25(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoard50(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoard100(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - review
        if let _key = checkReviewAccuracy70(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReviewAccuracy80(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReviewAccuracy90(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - quiz
        if let _key = checkQuizAccuracy70(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuizAccuracy80(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuizAccuracy90(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - blocks
        if let _key = checkBlocksAccuracy70(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocksAccuracy80(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocksAccuracy90(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - ladder (not implemented yet)
        if let _key = checkLadderAccuracy70(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadderAccuracy80(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadderAccuracy90(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - tic tac toe (not implemented yet)
        if let _key = checkBoardAccuracy70(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoardAccuracy80(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoardAccuracy90(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // volume achievements
        if let _key = checkCentury(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkFiveHundred(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkMillennium(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = check2000Club(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = check3000Club(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = check5000Club(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // time achievements
        if let _key = checkHalfHour(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkMarathon(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkTime300Min(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkTime600Min(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkTime1200Min(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // streak achievements
        if let _key = checkGettingWarm(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkOneWeek(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkStreak14(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkStreak30(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        // variety achievements
        if let _key = checkVarietyPack(database: _database, userId: userId, facts: _facts) { _keys.append(_key) }

        unlock(database: _database, userId: userId, keys: _keys)
    }

    // collects lightweight aggregate facts for achievement checks
    private func gatherFacts(database: Connection?, userId: Int, mode: String) -> AchievementFacts
    {
        // reads scalar int
        func scalarInt(_ sql: String, _ params: Binding?...) -> Int64
        {
            guard let _database = database
            else
            {
                return 0
            }
            let _statement = {
                do {
                    return Optional(try _database.prepare(sql, Array(params)))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _statement?.makeIterator().next()
            {
                if let _value = _row[0] as? Int64 {return _value}
                if let _value = _row[0] as? Int {return Int64(_value)}
            }
            return 0
        }

        // reads scalar double
        func scalarDouble(_ sql: String, _ params: Binding?...) -> Double
        {
            guard let _database = database
            else
            {
                return 0.0
            }
            let _statement = {
                do {
                    return Optional(try _database.prepare(sql, Array(params)))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _statement?.makeIterator().next()
            {
                if let _value = _row[0] as? Double {return _value}
                if let _value = _row[0] as? Int64 {return Double(_value)}
                if let _value = _row[0] as? Int {return Double(_value)}
            }
            return 0.0
        }

        // counts per mode
        let _frTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """, userId
        )
        let _quizTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM quiz_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """, userId
        )
        let _blocksTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM blocks_sessions
            WHERE user_id=? AND ended_at IS NOT NULL AND questions_total > 0;
            """, userId
        )
        let _mlTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM ladder_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """, userId
        )
        let _tttTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM ttt_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """, userId
        )

        // perfect once checks
        let _frPerfectCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL AND cards_reviewed>0 AND correct*1.0/cards_reviewed>=1.0
            LIMIT 1;
            """, userId
        )
        let _frPerfect = _frPerfectCount > 0
        let _quizPerfectCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM quiz_sessions
            WHERE user_id=? AND ended_at IS NOT NULL AND questions_total>0 AND questions_correct*1.0/questions_total>=1.0
            LIMIT 1;
            """, userId
        )
        let _quizPerfect = _quizPerfectCount > 0

        // bests
        let _blocksBestValue = scalarInt(
            """
            SELECT MAX(score)
            FROM blocks_sessions
            WHERE user_id=? AND questions_total > 0;
            """, userId
        )
        let _blocksBest = _blocksBestValue > 0 ? _blocksBestValue : 0
        let _mlHighestValue = scalarInt(
            """
            SELECT MAX(highest_level_reached)
            FROM ladder_sessions
            WHERE user_id=?;
            """, userId
        )
        let _mlHighest = _mlHighestValue > 0 ? _mlHighestValue : 0

        // variety (distinct modes today)
        let _modesToday = scalarInt("""
            SELECT COUNT(DISTINCT m)
            FROM ( SELECT 'review' AS m
            FROM flashcard_review_sessions
            WHERE user_id=? AND date(ended_at)=date('now')
            UNION ALL SELECT 'quiz'
            FROM quiz_sessions
            WHERE user_id=? AND date(ended_at)=date('now')
            UNION ALL SELECT 'blocks'
            FROM blocks_sessions
            WHERE user_id=? AND date(ended_at)=date('now') AND questions_total > 0
            UNION ALL SELECT 'ladder'
            FROM ladder_sessions
            WHERE user_id=? AND date(ended_at)=date('now')
            UNION ALL SELECT 'ttt'
            FROM ttt_sessions
            WHERE user_id=? AND date(ended_at)=date('now') )
        """, userId, userId, userId, userId, userId)

        // totals across modes
        let _quizQuestionsTotal = scalarInt(
            """
            SELECT SUM(questions_total)
            FROM quiz_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """, userId
        )
        let _frCardsTotal = scalarInt(
            """
            SELECT SUM(cards_reviewed)
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """, userId
        )
        let _blocksQuestionsTotal = scalarInt(
            """
            SELECT SUM(questions_total)
            FROM blocks_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """, userId
        )
        let _ladderQuestionsTotal = scalarInt(
            """
            SELECT COUNT(1)
            FROM ladder_round_items i
            JOIN ladder_rounds r ON r.id = i.round_id
            JOIN ladder_sessions s ON s.id = r.session_id
            WHERE s.user_id=? AND s.ended_at IS NOT NULL;
            """, userId
        )
        let _tttQuestionsTotal = scalarInt(
            """
            SELECT SUM(g.remediation_count)
            FROM ttt_games g
            JOIN ttt_sessions s ON s.id = g.session_id
            WHERE s.user_id=? AND s.ended_at IS NOT NULL;
            """, userId
        )
        let _totalQuestions = _quizQuestionsTotal + _frCardsTotal + _blocksQuestionsTotal + _ladderQuestionsTotal + _tttQuestionsTotal

        // totals play time using basic session queries
        let _quizDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "quiz_sessions")
        let _frDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "flashcard_review_sessions")
        let _blocksDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "blocks_sessions")
        let _ladderDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "ladder_sessions")
        let _tttDuration = sumSessionPlayTime(database: database, userId: userId, tableName: "ttt_sessions")
        let _totalSeconds = _quizDuration + _frDuration + _blocksDuration + _ladderDuration + _tttDuration
        let _minutesPlayed = _totalSeconds / 60.0

        // ended recently (guard against accidental unlocks on early exits)
        let _frEndedRecentlyCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');
            """, userId
        )
        let _frEndedRecently = _frEndedRecentlyCount > 0
        let _quizEndedRecentlyCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM quiz_sessions
            WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');
            """, userId
        )
        let _quizEndedRecently = _quizEndedRecentlyCount > 0
        let _blocksEndedRecentlyCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM blocks_sessions
            WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') AND questions_total > 0;
            """, userId
        )
        let _blocksEndedRecently = _blocksEndedRecentlyCount > 0
        let _mlEndedRecentlyCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM ladder_sessions
            WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');
            """, userId
        )
        let _mlEndedRecently = _mlEndedRecentlyCount > 0
        let _tttEndedRecentlyCount = scalarInt(
            """
            SELECT COUNT(1)
            FROM ttt_sessions
            WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');
            """, userId
        )
        let _tttEndedRecently = _tttEndedRecentlyCount > 0

        // get recent session accuracies for accuracy achievements
        var _frRecentAccuracy: Double? = nil
        if _frEndedRecently
        {
            // get recent session data
            let _cardsReviewed = scalarInt(
                """
                SELECT cards_reviewed
                FROM flashcard_review_sessions
                WHERE user_id=? AND ended_at >= datetime('now','-15 minutes')
                ORDER BY ended_at DESC
                LIMIT 1;
                """, userId
            )
            let _correct = scalarInt(
                """
                SELECT correct
                FROM flashcard_review_sessions
                WHERE user_id=? AND ended_at >= datetime('now','-15 minutes')
                ORDER BY ended_at DESC
                LIMIT 1;
                """, userId
            )
            let _acc = _cardsReviewed > 0 ? Double(_correct) / Double(_cardsReviewed) : 0.0
            if _acc > 0.0
            {
                _frRecentAccuracy = _acc
            }
        }

        var _quizRecentAccuracy: Double? = nil
        if _quizEndedRecently
        {
            // get recent session data
            let _questionsTotal = scalarInt(
                """
                SELECT questions_total
                FROM quiz_sessions
                WHERE user_id=? AND ended_at >= datetime('now','-15 minutes')
                ORDER BY ended_at DESC
                LIMIT 1;
                """, userId
            )
            let _questionsCorrect = scalarInt(
                """
                SELECT questions_correct
                FROM quiz_sessions
                WHERE user_id=? AND ended_at >= datetime('now','-15 minutes')
                ORDER BY ended_at DESC
                LIMIT 1;
                """, userId
            )
            let _acc = _questionsTotal > 0 ? Double(_questionsCorrect) / Double(_questionsTotal) : 0.0
            if _acc > 0.0
            {
                _quizRecentAccuracy = _acc
            }
        }

        var _blocksRecentAccuracy: Double? = nil
        if _blocksEndedRecently
        {
            // get recent session data
            let _questionsTotal = scalarInt(
                """
                SELECT questions_total
                FROM blocks_sessions
                WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') AND questions_total > 0
                ORDER BY ended_at DESC
                LIMIT 1;
                """, userId
            )
            let _questionsCorrect = scalarInt(
                """
                SELECT questions_correct
                FROM blocks_sessions
                WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') AND questions_total > 0
                ORDER BY ended_at DESC
                LIMIT 1;
                """, userId
            )
            let _acc = _questionsTotal > 0 ? Double(_questionsCorrect) / Double(_questionsTotal) : 0.0
            if _acc > 0.0
            {
                _blocksRecentAccuracy = _acc
            }
        }

        // simple streak: consecutive days with any ended session up to today
        let _streakDays = computeStreak(database: database, userId: userId)

        let _frTotalSessions = Int(_frTotal)
        let _quizTotalSessions = Int(_quizTotal)
        let _blocksTotalSessions = Int(_blocksTotal)
        let _mlTotalSessions = Int(_mlTotal)
        let _tttTotalSessions = Int(_tttTotal)
        let _blocksBestScore = Int(_blocksBest)
        let _mlHighestLevel = Int(_mlHighest)
        let _modesPlayedTodayInt = Int(_modesToday)
        let _totalQuestionsInt = Int(_totalQuestions)
        let _minutesPlayedInt = Int(_minutesPlayed)
        let _streakDaysInt = Int(_streakDays)

        return AchievementFacts(frTotalSessions: _frTotalSessions, quizTotalSessions: _quizTotalSessions,
            blocksTotalSessions: _blocksTotalSessions, mlTotalSessions: _mlTotalSessions,
            tttTotalSessions: _tttTotalSessions, frEndedRecently: _frEndedRecently,
            quizEndedRecently: _quizEndedRecently, blocksEndedRecently: _blocksEndedRecently,
            mlEndedRecently: _mlEndedRecently, tttEndedRecently: _tttEndedRecently,
            frPerfectOnce: _frPerfect, quizPerfectOnce: _quizPerfect,
            blocksBestScore: _blocksBestScore, mlHighestLevel: _mlHighestLevel,
            modesPlayedToday: _modesPlayedTodayInt, totalQuestions: _totalQuestionsInt,
            minutesPlayed: _minutesPlayedInt, streakDays: _streakDaysInt,
            frRecentAccuracy: _frRecentAccuracy, quizRecentAccuracy: _quizRecentAccuracy,
            blocksRecentAccuracy: _blocksRecentAccuracy
        )
    }

    // totals session play time with simple sql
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
            WHERE user_id=? AND ended_at IS NOT NULL;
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
            let _rawStartedAt = _row[0]
            let _rawEndedAt = _row[1]

            var _startedAt = ""
            var _endedAt = ""

            if let _value = _rawStartedAt as? String
            {
                _startedAt = _value
            }
            if let _value = _rawEndedAt as? String
            {
                _endedAt = _value
            }

            if _startedAt.isEmpty || _endedAt.isEmpty
            {
                continue
            }

            let _startDate = parseISODate(_startedAt)
            let _endDate = parseISODate(_endedAt)

            if let _startDateValue = _startDate, let _endDateValue = _endDate
            {
                let _seconds = _endDateValue.timeIntervalSince(_startDateValue)
                if _seconds > 0
                {
                    _totalSeconds += _seconds
                }
            }
        }

        return _totalSeconds
    }

    // reads one iso date string
    private func parseISODate(_ text: String) -> Date?
    {
        let _fractionalFormatter = ISO8601DateFormatter()
        _fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let _fractionalDate = _fractionalFormatter.date(from: text)
        if _fractionalDate != nil
        {
            return _fractionalDate
        }

        let _plainFormatter = ISO8601DateFormatter()
        _plainFormatter.formatOptions = [.withInternetDateTime]

        return _plainFormatter.date(from: text)
    }

    // computes streak
    private func computeStreak(database: Connection?, userId: Int) -> Int
    {
        var _days = 0
        let _fmt = DateFormatter()
        _fmt.timeZone = TimeZone(secondsFromGMT: 0)
        _fmt.dateFormat = "yyyy-MM-dd"

        guard let _database = database
        else
        {
            return 0
        }

        let _sql =
            """
            SELECT DISTINCT date(ended_at)
            FROM ( SELECT ended_at
            FROM quiz_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            UNION ALL SELECT ended_at
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            UNION ALL SELECT ended_at
            FROM blocks_sessions
            WHERE user_id=? AND ended_at IS NOT NULL AND questions_total > 0
            UNION ALL SELECT ended_at
            FROM ladder_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            UNION ALL SELECT ended_at
            FROM ttt_sessions
            WHERE user_id=? AND ended_at IS NOT NULL )
            ORDER BY 1 DESC
            """

        guard let _statement = try? _database.prepare(_sql, userId, userId, userId, userId, userId)
        else
        {
            return 0
        }

        let _cursor = Date()
        var _shouldCount = true
        for _row in _statement where _shouldCount
        {
            if let _txt = _row[0] as? String
            {
                let _dayStr = _txt
                if let _d = _fmt.date(from: _dayStr)
                {
                    // if the day matches the current cursor day, increment and move cursor back a day
                    let _today = Date()
                    let _expectedDay = Calendar.current.date(byAdding: .day, value: -_days, to: _today)!
                    if Calendar.current.isDate(_d, inSameDayAs: _cursor) ||
                       Calendar.current.isDate(_d, inSameDayAs: _expectedDay)
                    {
                        _days += 1
                        continue
                    }
                    _shouldCount = false
                }
            }
        }
        return _days
    }


    // unlocks achievements
    func unlockAchievements(database: Connection?, userId: Int, keys: [String]) //OBJECTIVE AC-5.1
    {
        unlock(database: database, userId: userId, keys: keys)
    }

    // unlocks this section
    private func unlock(database: Connection?, userId: Int, keys: [String])
    {

        guard let _database = database
        else
        {
            return
        }

        var _newlyUnlocked: [String] = []

        let _sql =
            """
            INSERT OR IGNORE INTO user_achievements(user_id, achievement_id, unlocked_at) SELECT ?, a.id, strftime('%Y-%m-%dT%H:%M:%fZ','now')
            FROM achievements a
            WHERE a.key = ?;
            """

        for _k in keys
        {
            do
            {
                try _database.run(_sql, userId, _k)
                if _database.changes > 0
                {
                    _newlyUnlocked.append(_k)
                }
            }
            catch
            {
                // insert failed, skip this key
                continue
            }
        }

        // notify about newly unlocked achievements
        if !_newlyUnlocked.isEmpty
        {
            AchievementNotificationManager.shared.notifyAchievementsUnlocked(achievementKeys: _newlyUnlocked)
        }
    }
}
