// humanised
import Foundation
import SQLite

final class HomeViewModel: ObservableObject
{
    @Published var dashboardStats: DashboardStats? = nil
    @Published var recentSets: [SetCardInfo] = []
    @Published var recentAchievement: AchievementInfo? = nil
    @Published var activeDays: Set<String> = []
    @Published var setsWithDueCards: [DueCardSetInfo] = []
    private var _dashboardLoadRequestId: Int = 0

    func loadDashboardData(option: HomeContentOption) //OBJECTIVE ST-4.1
    {
        // tracks most recent request so stale async results are ignored
        _dashboardLoadRequestId += 1
        let _requestId = _dashboardLoadRequestId

        // loads dashboard data on a background thread
        DispatchQueue.global(qos: .userInitiated).async
        {
            // loads the summary stats for the dashboard
            var _stats = self.fetchDashboardStats()

            // loads the set cards for the selected option
            var _sets = self.fetchSets(option: option)

            // loads the most recent unlocked achievement
            var _achievement = self.fetchRecentAchievement()

            // checks if first read returned no usable dashboard data
            var _shouldRetry: Bool = false
            if _stats == nil && _sets.isEmpty && _achievement == nil
            {
                if UserSession.currentUsername != nil
                {
                    _shouldRetry = true
                }
            }

            // retries once when login and dashboard queries overlap
            if _shouldRetry
            {
                Thread.sleep(forTimeInterval: 0.08)
                _stats = self.fetchDashboardStats()
                _sets = self.fetchSets(option: option)
                _achievement = self.fetchRecentAchievement()
            }

            // updates published ui state on the main thread
            DispatchQueue.main.async
            {
                // ignores stale results from older overlapping requests
                if _requestId != self._dashboardLoadRequestId
                {
                    return
                }

                self.dashboardStats = _stats
                self.recentSets = _sets
                self.recentAchievement = _achievement

                // chooses active day source with streak fallback
                if let _stats = _stats
                {
                    self.activeDays = _stats.activeDays
                }
                else if let _username = UserSession.currentUsername, let _userId = self.getUserID(username: _username)
                {
                    let _streakStatus = StreakTracker.shared.getStatus(userId: _userId)
                    self.activeDays = _streakStatus.activeDays
                }
                else
                {
                    self.activeDays = []
                }
            }
        }
    }

    // loads sets with due cards
    func loadSetsWithDueCards()
    {
        // blocks loading when no user is signed in
        guard let _username = UserSession.currentUsername else
        {
            return
        }

        // loads due sets on a background thread
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                // opens a connection to the local database
                let _database = try DatabaseManager.openConnection()

                // resolve the user id once
                guard let _userId = self.resolveUserId(database: _database, username: _username) else
                {
                    return
                }

                // compute due counts using the same logic as the dashboard widget
                let _dueStats = self.computeDueStats(database: _database, userId: _userId)

                // publishes the final list to the ui
                DispatchQueue.main.async
                {
                    self.setsWithDueCards = _dueStats.setsWithDueCards
                }
            }
            catch
            {
                // clears the list when loading fails
                DispatchQueue.main.async
                {
                    self.setsWithDueCards = []
                }
            }
        }
    }

    
    
    // processes navigate to set
    func navigateToSet(setName: String, onNavigate: @escaping (SearchHit) -> Void, onFallback: @escaping () -> Void)
    {
        // triggers fallback when no user is signed in
        guard let _username = UserSession.currentUsername else
        {
            DispatchQueue.main.async
            {
                onFallback()
            }

            return
        }

        // performs search work on a background thread
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                let _index = try SearchIndex(username: _username)
                let _results = try _index.search(query: setName)

                // finds the first matching set result
                var _matched: (Int64, String, String, Double)? = nil

                // scans search results for an exact set name match
                for _result in _results where _matched == nil
                {
                    if _result.1 == "set" && _result.2.lowercased() == setName.lowercased()
                    {
                        _matched = _result
                    }
                }

                // builds a hit object for navigation when a match exists
                if let _setResult = _matched
                {
                    let _setId: Int64 = _setResult.0

                    // confirms the node path can be resolved
                    _ = try _index.pathForNode(id: _setId)

                    let _hit = SearchHit(id: _setId, type: "set", name: setName, score: 1.0)

                    // returns the navigation hit on the main thread
                    DispatchQueue.main.async
                    {
                        onNavigate(_hit)
                    }
                }
                else
                {
                    // triggers fallback when no matching set is found
                    DispatchQueue.main.async
                    {
                        onFallback()
                    }
                }
            }
            catch
            {
                // triggers fallback when the search fails
                DispatchQueue.main.async
                {
                    onFallback()
                }
            }
        }
    }

    // fetches dashboard stats
    private func fetchDashboardStats() -> DashboardStats?
    {
        // blocks querying when no user is signed in
        guard let _username = UserSession.currentUsername else
        {
            return nil
        }

        do
        {
            // opens a connection to the local database
            let _database = try DatabaseManager.openConnection()

            // resolve the user id once
            guard let _userId = resolveUserId(database: _database, username: _username) else
            {
                return nil
            }

            AchievementsService.shared.refreshAllAchievements(database: _database, userId: Int(_userId))

            // compute due counts using the same logic as the due-cards detail sheet
            let _dueStats = computeDueStats(database: _database, userId: _userId)
            let _dueToday: Int64 = Int64(_dueStats.dueToday)

            // builds a set of all flashcards in the user account
            var _newCards: Int64 = 0
            var _allFlashcardIds: Set<Int64> = []
            // collects set ids for the current user
            var _setIds: [Int64] = []

            let _setIdsSQL: String =
            """
            SELECT id
            FROM flashcard_sets
            WHERE user_id = ?;
            """

            if let _statement = try? _database.prepare(_setIdsSQL, [_userId])
            {
                for _row in _statement
                {
                    let _rawId = _row[0]

                    if let _id = _rawId as? Int64
                    {
                        _setIds.append(_id)
                    }
                    else if let _id = _rawId as? Int
                    {
                        _setIds.append(Int64(_id))
                    }
                }
            }

            let _flashcardsForSetSQL: String =
            """
            SELECT id
            FROM flashcards
            WHERE set_id = ?;
            """

            // loads flashcard ids for each set
            for _setId in _setIds
            {
                if let _statement = try? _database.prepare(_flashcardsForSetSQL, [_setId])
                {
                    for _row in _statement
                    {
                        let _rawId = _row[0]

                        if let _id = _rawId as? Int64
                        {
                            _allFlashcardIds.insert(_id)
                        }
                        else if let _id = _rawId as? Int
                        {
                            _allFlashcardIds.insert(Int64(_id))
                        }
                    }
                }
            }

            // counts cards with no progress row as new
            let _hasProgressSQL: String =
            """
            SELECT id
            FROM flashcard_progress
            WHERE user_id = ? AND flashcard_id = ?
            LIMIT 1;
            """

            // counts cards that have never been reviewed
            for _flashcardId in _allFlashcardIds
            {
                if (try? _database.prepare(_hasProgressSQL, [_userId, _flashcardId]))?.makeIterator().next() == nil
                {
                    _newCards += 1
                }
            }

            // reads the shared streak status
            let _streakStatus = StreakTracker.shared.getStatus(userId: Int(_userId), database: _database)

            // sums questions across supported modes
            let _quizTotalSQL =
                """
                SELECT SUM(questions_total)
                FROM quiz_sessions
                WHERE user_id = ? AND ended_at IS NOT NULL;
                """

            let _quizTotal = sumInt64(database: _database, sql: _quizTotalSQL, args: [_userId])

            let _frTotalSQL =
                """
                SELECT SUM(cards_reviewed)
                FROM flashcard_review_sessions
                WHERE user_id = ? AND ended_at IS NOT NULL;
                """

            let _frTotal = sumInt64(database: _database, sql: _frTotalSQL, args: [_userId])

            let _blocksTotalSQL =
                """
                SELECT SUM(questions_total)
                FROM blocks_sessions
                WHERE user_id = ? AND ended_at IS NOT NULL;
                """

            let _blocksTotal = sumInt64(database: _database, sql: _blocksTotalSQL, args: [_userId])

            let _ladderTotalSQL =
                """
                SELECT COUNT(1)
                FROM ladder_round_items i
                JOIN ladder_rounds r ON r.id = i.round_id
                JOIN ladder_sessions s ON s.id = r.session_id
                WHERE s.user_id = ? AND s.ended_at IS NOT NULL;
                """

            let _ladderTotal = sumInt64(database: _database, sql: _ladderTotalSQL, args: [_userId])

            let _tttTotalSQL =
                """
                SELECT SUM(g.remediation_count)
                FROM ttt_games g
                JOIN ttt_sessions s ON s.id = g.session_id
                WHERE s.user_id = ? AND s.ended_at IS NOT NULL;
                """

            let _tttTotal = sumInt64(database: _database, sql: _tttTotalSQL, args: [_userId])

            let _totalQuestions = _quizTotal + _frTotal + _blocksTotal + _ladderTotal + _tttTotal

            let _quizPlayTime = sumSessionPlayTime(database: _database, userId: _userId, tableName: "quiz_sessions")
            let _frPlayTime = sumSessionPlayTime(database: _database, userId: _userId, tableName: "flashcard_review_sessions")
            let _blocksPlayTime = sumSessionPlayTime(database: _database, userId: _userId, tableName: "blocks_sessions")
            let _ladderPlayTime = sumSessionPlayTime(database: _database, userId: _userId, tableName: "ladder_sessions")
            let _tttPlayTime = sumSessionPlayTime(database: _database, userId: _userId, tableName: "ttt_sessions")

            let _totalPlayTimeSeconds = _quizPlayTime + _frPlayTime + _blocksPlayTime + _ladderPlayTime + _tttPlayTime

            let _dueTodayInt = Int(_dueToday)
            let _newCardsInt = Int(_newCards)
            let _totalQuestionsInt = Int(_totalQuestions)
            let _totalPlayTimeSecondsInt = Int(_totalPlayTimeSeconds)
            let _activeDays = _streakStatus.activeDays

            // returns a single snapshot of dashboard stats
            return DashboardStats(dueToday: _dueTodayInt, newCards: _newCardsInt, streak: _streakStatus.visibleDays, hasDoneToday: _streakStatus.hasDoneToday, totalQuestions: _totalQuestionsInt, totalPlayTimeSeconds: _totalPlayTimeSecondsInt, activeDays: _activeDays)
        }
        catch
        {
            return nil
        }
    }

    // resolves the user id for a username using an existing db connection
    private func resolveUserId(database _database: Connection, username: String) -> Int64?
    {
        let _userIdSQL: String =
        """
        SELECT id
        FROM users
        WHERE username = ?
        LIMIT 1;
        """

        guard let _row = (try? _database.prepare(_userIdSQL, [username]))?.makeIterator().next()
        else
        {
            return nil
        }

        let _rawId = _row[0]

        if let _id = _rawId as? Int64 {return _id}
        if let _id = _rawId as? Int {return Int64(_id)}

        return nil
    }

    //  due-today totals and per-set due counts using consistent logic
    private func computeDueStats(database _database: Connection, userId: Int64) -> (dueToday: Int, setsWithDueCards: [DueCardSetInfo])
    {
        let _now: String = ISO8601DateFormatter().string(from: Date())

	        // count all due cards for the user, including cards with no progress rows
	        var _dueToday: Int64 = 0
	        let _dueTotalSQL: String =
	            """
	            SELECT COUNT(1)
	            FROM flashcards f
	            JOIN flashcard_sets s ON s.id = f.set_id
	            LEFT JOIN flashcard_progress p ON p.flashcard_id = f.id AND p.user_id = ?
	            WHERE s.user_id = ? AND (p.next_due_at IS NULL OR p.next_due_at <= ?);
	            """

	        if let _row = (try? _database.prepare(_dueTotalSQL, [userId, userId, _now]))?.makeIterator().next()
	        {
	            if let _v = _row[0] as? Int64
            {
                _dueToday = _v
            }
            else if let _v = _row[0] as? Int
            {
                _dueToday = Int64(_v)
            }
        }

	        // compute due counts per set using the same due criteria
	        var _sets: [DueCardSetInfo] = []
	        let _dueBySetSQL: String =
	            """
	            SELECT s.id, s.name, SUM(CASE WHEN p.next_due_at IS NULL OR p.next_due_at <= ? THEN 1 ELSE 0 END) AS due_count
	            FROM flashcards f
	            JOIN flashcard_sets s ON s.id = f.set_id
	            LEFT JOIN flashcard_progress p ON p.flashcard_id = f.id AND p.user_id = ?
	            WHERE s.user_id = ?
	            GROUP BY s.id, s.name
	            HAVING due_count > 0;
	            """

	        if let _statement = try? _database.prepare(_dueBySetSQL, [_now, userId, userId])
	        {
	            for _row in _statement
            {
                guard let _name = _row[1] as? String else
                {
                    continue
                }

                let _setId: Int64
                if let _v = _row[0] as? Int64
                {
                    _setId = _v
                }
                else if let _v = _row[0] as? Int
                {
                    _setId = Int64(_v)
                }
                else
                {
                    continue
                }

                let _dueCount: Int
                if let _v = _row[2] as? Int64
                {
                    _dueCount = Int(_v)
                }
                else if let _v = _row[2] as? Int
                {
                    _dueCount = _v
                }
                else
                {
                    continue
                }

                _sets.append(DueCardSetInfo(id: Int(_setId), name: _name, dueCount: _dueCount))
            }
        }

        // keep the same ordering used previously in the detail sheet
        _sets.sort
        {
            if $0.dueCount != $1.dueCount {return $0.dueCount > $1.dueCount}

            return $0.name.lowercased() < $1.name.lowercased()
        }

        return (dueToday: Int(_dueToday), setsWithDueCards: _sets)
    }

    // gets user id
    private func getUserID(username: String) -> Int?
    {
        do
        {
            // opens a connection to the local database
            let _database = try DatabaseManager.openConnection()
            if let _userId = resolveUserId(database: _database, username: username) {return Int(_userId)}
            return nil
        }
        catch
        {
            return nil
        }
    }

    // fetches sets
    private func fetchSets(option: HomeContentOption) -> [SetCardInfo]
    {
        // blocks querying when no user is signed in
        guard let _username = UserSession.currentUsername else
        {
            return []
        }

        do
        {
            // opens a connection to the local database
            let _database = try DatabaseManager.openConnection()

            // finds the user id for the current username
            let _userIdSQL: String =
            """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1;
            """

            var _userId: Int64 = 0

            if let _row = (try? _database.prepare(_userIdSQL, [_username]))?.makeIterator().next()
            {
                let _rawId = _row[0]

                if let _id = _rawId as? Int64
                {
                    _userId = _id
                }
                else if let _id = _rawId as? Int
                {
                    _userId = Int64(_id)
                }
            }

            // blocks queries when the user id was not found
            guard _userId != 0 else
            {
                return []
            }

            // fetches all sets with their updated timestamps
            let _setsSQL: String =
            """
            SELECT id, name, updated_at
            FROM flashcard_sets
            WHERE user_id = ?;
            """

            var _allSets: [(id: Int64, name: String, updatedAt: String)] = []

            if let _statement = try? _database.prepare(_setsSQL, [_userId])
            {
                for _row in _statement
                {
                    let _rawId = _row[0]

                    let _setId: Int64?
                    if let _v = _rawId as? Int64 { _setId = _v }
                    else if let _v = _rawId as? Int { _setId = Int64(_v) }
                    else { _setId = nil }

                    guard let _id = _setId, let _name = _row[1] as? String, let _updatedAt = _row[2] as? String
                    else
                    {
                        continue
                    }

                    _allSets.append((id: _id, name: _name, updatedAt: _updatedAt))
                }
            }

            var _setsWithStats: [(set: (id: Int64, name: String, updatedAt: String), dueToday: Int64, cardCount: Int64, reviewedCount: Int64)] = []

            let _countCardsSQL: String =
            """
            SELECT COUNT(*)
            FROM flashcards
            WHERE set_id = ?;
            """

            let _setProgressSQL: String =
            """
            SELECT cards_due_today
            FROM set_progress
            WHERE user_id = ? AND set_id = ?
            LIMIT 1;
            """

            let _flashcardIdsSQL: String =
            """
            SELECT id
            FROM flashcards
            WHERE set_id = ?;
            """

            let _hasProgressSQL: String =
            """
            SELECT id
            FROM flashcard_progress
            WHERE user_id = ? AND flashcard_id = ?
            LIMIT 1;
            """

            // builds per-set stats used for sorting and display
            for _set in _allSets
            {
                let _cardCount = sumCount(database: _database, sql: _countCardsSQL, args: [_set.id])

                // loads the precomputed due count for the set
                var _dueToday: Int64 = 0

                if let _row = (try? _database.prepare(_setProgressSQL, [_userId, _set.id]))?.makeIterator().next()
                {
                    let _rawDue = _row[0]

                    if let _v = _rawDue as? Int64
                    {
                        _dueToday = _v
                    }
                    else if let _v = _rawDue as? Int
                    {
                        _dueToday = Int64(_v)
                    }
                }

                // collects flashcard ids for the current set
                var _flashcardIds: [Int64] = []

                if let _statement = try? _database.prepare(_flashcardIdsSQL, [_set.id])
                {
                    for _row in _statement
                    {
                        let _rawId = _row[0]

                        if let _id = _rawId as? Int64
                        {
                            _flashcardIds.append(_id)
                        }
                        else if let _id = _rawId as? Int
                        {
                            _flashcardIds.append(Int64(_id))
                        }
                    }
                }

                // counts reviewed cards by checking for a progress row
                var _reviewedCount: Int64 = 0

                for _flashcardId in _flashcardIds
                {
                    if (try? _database.prepare(_hasProgressSQL, [_userId, _flashcardId]))?.makeIterator().next() != nil
                    {
                        _reviewedCount += 1
                    }
                }

                _setsWithStats.append((set: _set, dueToday: _dueToday, cardCount: _cardCount, reviewedCount: _reviewedCount))
            }

            // sorts sets using the selected dashboard option
            switch option
            {
            case .recent:
                _setsWithStats.sort { $0.set.updatedAt > $1.set.updatedAt }
            case .oldest:
                _setsWithStats.sort { $0.set.updatedAt < $1.set.updatedAt }
            case .recommended:
                _setsWithStats.sort
                {
                    if $0.dueToday != $1.dueToday {return $0.dueToday > $1.dueToday}

                    let _p0: Double
                    if $0.cardCount > 0
                    {
                        _p0 = Double($0.reviewedCount) / Double($0.cardCount)
                    }
                    else
                    {
                        _p0 = 0.0
                    }

                    let _p1: Double
                    if $1.cardCount > 0
                    {
                        _p1 = Double($1.reviewedCount) / Double($1.cardCount)
                    }
                    else
                    {
                        _p1 = 0.0
                    }
                    return _p0 < _p1
                }
            }

            // builds a small curated list for the dashboard
            var _sets: [SetCardInfo] = []
            let _limit = min(6, _setsWithStats.count)

            for _i in 0..<_limit
            {
                let _item = _setsWithStats[_i]
                let _new: Int64
                if _item.cardCount > _item.reviewedCount
                {
                    _new = _item.cardCount - _item.reviewedCount
                }
                else
                {
                    _new = 0
                }

                let _progress: Double
                if _item.cardCount > 0
                {
                    _progress = Double(_item.reviewedCount) / Double(_item.cardCount)
                }
                else
                {
                    _progress = 0.0
                }

                _sets.append(SetCardInfo( id: Int(_item.set.id), name: _item.set.name, due: Int(_item.dueToday), new: Int(_new), progress: _progress)
                )
            }

            return _sets
        }
        catch
        {
            return []
        }
    }

    // fetches recent achievement
    private func fetchRecentAchievement() -> AchievementInfo?
    {
        // blocks querying when no user is signed in
        guard let _username = UserSession.currentUsername else
        {
            return nil
        }

        do
        {
            // opens a connection to the local database
            let _database = try DatabaseManager.openConnection()

            // finds the user id for the current username
            let _userIdSQL: String =
            """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1;
            """

            var _userId: Int64 = 0

            if let _row = (try? _database.prepare(_userIdSQL, [_username]))?.makeIterator().next()
            {
                let _rawId = _row[0]

                if let _id = _rawId as? Int64
                {
                    _userId = _id
                }
                else if let _id = _rawId as? Int
                {
                    _userId = Int64(_id)
                }
            }

            // blocks queries when the user id was not found
            guard _userId != 0 else
            {
                return nil
            }

            // finds the most recently unlocked achievement id
            let _latestSQL: String =
            """
            SELECT achievement_id, unlocked_at
            FROM user_achievements
            WHERE user_id = ?
            ORDER BY unlocked_at DESC
            LIMIT 1;
            """

            var _achievementId: Int64 = 0

            if let _row = (try? _database.prepare(_latestSQL, [_userId]))?.makeIterator().next()
            {
                let _rawId = _row[0]

                if let _id = _rawId as? Int64
                {
                    _achievementId = _id
                }
                else if let _id = _rawId as? Int
                {
                    _achievementId = Int64(_id)
                }
            }

            // blocks querying when no recent achievement exists
            guard _achievementId != 0 else
            {
                return nil
            }

            // loads the full achievement details
            let _detailsSQL: String =
            """
            SELECT key, title, description, icon, points
            FROM achievements
            WHERE id = ?
            LIMIT 1;
            """

            // reads the achievement details row
            if let _row = (try? _database.prepare(_detailsSQL, [_achievementId]))?.makeIterator().next()
            {
                if let _key = _row[0] as? String, let _title = _row[1] as? String, let _rawDesc = _row[2] as? String, let _icon = _row[3] as? String
                {
                    let _description = capitaliseFirst(_rawDesc)

                    var _points: Int = 0
                    let _rawPoints = _row[4]

                    if let _p = _rawPoints as? Int64
                    {
                        _points = Int(_p)
                    }
                    else if let _p = _rawPoints as? Int
                    {
                        _points = _p
                    }

                    return AchievementInfo(key: _key, title: _title, description: _description, icon: _icon, points: _points)
                }
            }

            return nil
        }
        catch
        {
            return nil
        }
    }

    // processes capitalise first
    private func capitaliseFirst(_ s: String) -> String
    {
        // keeps the original string when it is empty
        guard let _first = s.first else
        {
            return s
        }

        return String(_first).uppercased() + s.dropFirst()
    }

    // processes sum int 64
    private func sumInt64(database _database: Connection, sql: String, args: [Binding?]) -> Int64
    {
        // returns a summed integer value or zero
        if let _row = (try? _database.prepare(sql, args))?.makeIterator().next()
        {
            if let _v = _row[0] as? Int64 { return _v }
            if let _v = _row[0] as? Int { return Int64(_v) }
        }

        return 0
    }

    // processes sum count
    private func sumCount(database _database: Connection, sql: String, args: [Binding?]) -> Int64
    {
        // returns a count value or zero
        if let _row = (try? _database.prepare(sql, args))?.makeIterator().next()
        {
            if let _v = _row[0] as? Int64 { return _v }
            if let _v = _row[0] as? Int { return Int64(_v) }
        }

        return 0
    }

    // totals session play time with simple sql
    private func sumSessionPlayTime(database _database: Connection, userId: Int64, tableName: String) -> Double
    {
        let _sql: String =
        """
        SELECT started_at, ended_at
        FROM \(tableName)
        WHERE user_id = ? AND ended_at IS NOT NULL;
        """

        let _statement: Statement

        do
        {
            _statement = try _database.prepare(_sql, [userId])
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
}

struct DashboardStats
{
    let dueToday: Int
    let newCards: Int
    let streak: Int
    let hasDoneToday: Bool
    let totalQuestions: Int
    let totalPlayTimeSeconds: Int
    let activeDays: Set<String>
}

struct SetCardInfo: Identifiable
{
    let id: Int
    let name: String
    let due: Int
    let new: Int
    let progress: Double
}
