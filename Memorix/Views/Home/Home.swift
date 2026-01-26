import Foundation
import SQLite

final class HomeViewModel: ObservableObject
{
    @Published var dashboardStats: DashboardStats? = nil
    @Published var recentSets: [SetCardInfo] = []
    @Published var recentAchievement: AchievementInfo? = nil
    @Published var activeDays: Set<String> = []
    @Published var setsWithDueCards: [DueCardSetInfo] = []

    func loadDashboardData(option: HomeContentOption)
    {
        // loads dashboard data on a background thread
        DispatchQueue.global(qos: .userInitiated).async
        {
            // loads the summary stats for the dashboard
            let _stats = self.fetchDashboardStats()

            // loads the set cards for the selected option
            let _sets = self.fetchSets(option: option)

            // loads the most recent unlocked achievement
            let _achievement = self.fetchRecentAchievement()

            // updates published ui state on the main thread
            DispatchQueue.main.async
            {
                self.dashboardStats = _stats
                self.recentSets = _sets
                self.recentAchievement = _achievement

                // chooses the source for active day highlights
                // uses streak tracker when the stats query returns nothing
                if let _stats = _stats
                {
                    self.activeDays = _stats.activeDays
                }
                else if let _username = UserSession.currentUsername,
                        let _userId = self.getUserID(username: _username)
                {
                    self.activeDays = StreakTracker.shared.getActiveDays(userId: _userId)
                }
                else
                {
                    self.activeDays = []
                }
            }
        }
    }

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
                _ = try DatabaseManager.ensureDatabaseExists()

                // opens a connection to the local database
                guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
                {
                    return
                }

                _ = try? _db.run("PRAGMA foreign_keys = ON;")

                // finds the user id for the current username
                let _userIdSQL: String =
                """
                SELECT id
                FROM users
                WHERE username = ?
                LIMIT 1;
                """

                var _userId: Int64 = 0

                if let _row = (try? _db.prepare(_userIdSQL, [_username]))?.makeIterator().next()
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
                    return
                }

                // fetches all sets belonging to the user
                let _setsSQL: String =
                """
                SELECT id, name
                FROM flashcard_sets
                WHERE user_id = ?;
                """

                var _allSets: [(id: Int64, name: String)] = []

                if let _stmt = try? _db.prepare(_setsSQL, [_userId])
                {
                    for _row in _stmt
                    {
                        let _rawId = _row[0]
                        let _rawName = _row[1]

                        let _id: Int64?
                        if let _v = _rawId as? Int64 { _id = _v }
                        else if let _v = _rawId as? Int { _id = Int64(_v) }
                        else { _id = nil }

                        guard let _setId = _id, let _name = _rawName as? String else
                        {
                            continue
                        }

                        _allSets.append((id: _setId, name: _name))
                    }
                }

                // uses iso8601 strings to compare due dates
                let _now: String = ISO8601DateFormatter().string(from: Date())

                var _sets: [DueCardSetInfo] = []

                // checks each set to find how many cards are due
                for _set in _allSets
                {
                    // collects flashcard ids for the current set
                    let _flashcardsSQL: String =
                    """
                    SELECT id
                    FROM flashcards
                    WHERE set_id = ?;
                    """

                    var _flashcardIds: [Int64] = []

                    if let _stmt = try? _db.prepare(_flashcardsSQL, [_set.id])
                    {
                        for _row in _stmt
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

                    // counts cards that are due now or missing progress
                    let _progressSQL: String =
                    """
                    SELECT next_due_at
                    FROM flashcard_progress
                    WHERE user_id = ? AND flashcard_id = ?
                    LIMIT 1;
                    """

                    var _dueCount: Int64 = 0

                    // checks each card for a due date or missing progress
                    for _flashcardId in _flashcardIds
                    {
                        if let _row = (try? _db.prepare(_progressSQL, [_userId, _flashcardId]))?.makeIterator().next()
                        {
                            let _rawDue = _row[0]

                            if let _dueAt = _rawDue as? String
                            {
                                if _dueAt <= _now
                                {
                                    _dueCount += 1
                                }
                            }
                            else
                            {
                                _dueCount += 1
                            }
                        }
                        else
                        {
                            _dueCount += 1
                        }
                    }

                    // keeps only sets that have at least one due card
                    if _dueCount > 0
                    {
                        _sets.append(DueCardSetInfo(id: Int(_set.id), name: _set.name, dueCount: Int(_dueCount)))
                    }
                }

                // sorts sets by due count and then alphabetically
                _sets.sort
                {
                    if $0.dueCount != $1.dueCount
                    {
                        return $0.dueCount > $1.dueCount
                    }

                    return $0.name.lowercased() < $1.name.lowercased()
                }

                // publishes the final list to the ui
                DispatchQueue.main.async
                {
                    self.setsWithDueCards = _sets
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
                for _result in _results
                {
                    if _result.1 == "set" && _result.2.lowercased() == setName.lowercased()
                    {
                        _matched = _result
                        break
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

    private func fetchDashboardStats() -> DashboardStats?
    {
        // blocks querying when no user is signed in
        guard let _username = UserSession.currentUsername else
        {
            return nil
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()

            // opens a connection to the local database
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return nil
            }

            _ = try? _db.run("PRAGMA foreign_keys = ON;")

            // finds the user id for the current username
            let _userIdSQL: String =
            """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1;
            """

            var _userId: Int64 = 0

            if let _row = (try? _db.prepare(_userIdSQL, [_username]))?.makeIterator().next()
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

            // collects due cards based on progress rows
            // collects flashcards that are due now
            var _dueFlashcardIds: Set<Int64> = []
            let _now: String = ISO8601DateFormatter().string(from: Date())

            let _progressSQL: String =
            """
            SELECT flashcard_id, next_due_at
            FROM flashcard_progress
            WHERE user_id = ?;
            """

            if let _stmt = try? _db.prepare(_progressSQL, [_userId])
            {
                for _row in _stmt
                {
                    let _rawId = _row[0]
                    let _rawDue = _row[1]

                    let _id: Int64?
                    if let _v = _rawId as? Int64 { _id = _v }
                    else if let _v = _rawId as? Int { _id = Int64(_v) }
                    else { _id = nil }

                    guard let _flashcardId = _id else
                    {
                        continue
                    }

                    if let _dueAt = _rawDue as? String
                    {
                        if _dueAt <= _now
                        {
                            _dueFlashcardIds.insert(_flashcardId)
                        }
                    }
                    else
                    {
                        _dueFlashcardIds.insert(_flashcardId)
                    }
                }
            }

            // converts the due set to a count
            let _dueToday: Int64 = Int64(_dueFlashcardIds.count)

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

            if let _stmt = try? _db.prepare(_setIdsSQL, [_userId])
            {
                for _row in _stmt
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
                if let _stmt = try? _db.prepare(_flashcardsForSetSQL, [_setId])
                {
                    for _row in _stmt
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
                if (try? _db.prepare(_hasProgressSQL, [_userId, _flashcardId]))?.makeIterator().next() == nil
                {
                    _newCards += 1
                }
            }

            // calculates the current streak
            let _streak = StreakTracker.shared.getStreak(userId: Int(_userId))

            // sums questions across supported modes
            let _quizTotal = sumInt64(
                db: _db,
                sql:
                """
                SELECT SUM(questions_total)
                FROM quiz_sessions
                WHERE user_id = ? AND ended_at IS NOT NULL;
                """,
                args: [_userId]
            )

            let _frTotal = sumInt64(
                db: _db,
                sql:
                """
                SELECT SUM(cards_reviewed)
                FROM flashcard_review_sessions
                WHERE user_id = ? AND ended_at IS NOT NULL;
                """,
                args: [_userId]
            )

            let _blocksTotal = sumInt64(
                db: _db,
                sql:
                """
                SELECT SUM(questions_total)
                FROM blocks_sessions
                WHERE user_id = ? AND ended_at IS NOT NULL;
                """,
                args: [_userId]
            )

            let _totalQuestions = _quizTotal + _frTotal + _blocksTotal

            // sums session duration where it exists
            let _quizDuration = sumDouble(
                db: _db,
                sql:
                """
                SELECT SUM(duration_sec)
                FROM quiz_sessions
                WHERE user_id = ? AND ended_at IS NOT NULL;
                """,
                args: [_userId]
            )

            let _frDuration = sumDouble(
                db: _db,
                sql:
                """
                SELECT SUM(duration_sec)
                FROM flashcard_review_sessions
                WHERE user_id = ? AND ended_at IS NOT NULL;
                """,
                args: [_userId]
            )

            let _totalSeconds = _quizDuration + _frDuration
            let _totalMinutes = _totalSeconds / 60.0

            // returns a single snapshot of dashboard stats
            return DashboardStats(
                dueToday: Int(_dueToday),
                newCards: Int(_newCards),
                streak: _streak,
                totalQuestions: Int(_totalQuestions),
                totalMinutes: Int(_totalMinutes),
                activeDays: StreakTracker.shared.getActiveDays(userId: Int(_userId))
            )
        }
        catch
        {
            return nil
        }
    }

    private func getUserID(username: String) -> Int?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()

            // opens a connection to the local database
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return nil
            }

            _ = try? _db.run("PRAGMA foreign_keys = ON;")

            // looks up the user id by username
            let _sql: String =
            """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1;
            """

            // reads the first matching user row
            if let _row = (try? _db.prepare(_sql, [username]))?.makeIterator().next()
            {
                let _rawId = _row[0]

                if let _id = _rawId as? Int64
                {
                    return Int(_id)
                }
                else if let _id = _rawId as? Int
                {
                    return _id
                }
            }

            return nil
        }
        catch
        {
            return nil
        }
    }

    private func fetchSets(option: HomeContentOption) -> [SetCardInfo]
    {
        // blocks querying when no user is signed in
        guard let _username = UserSession.currentUsername else
        {
            return []
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()

            // opens a connection to the local database
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return []
            }

            _ = try? _db.run("PRAGMA foreign_keys = ON;")

            // finds the user id for the current username
            let _userIdSQL: String =
            """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1;
            """

            var _userId: Int64 = 0

            if let _row = (try? _db.prepare(_userIdSQL, [_username]))?.makeIterator().next()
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

            if let _stmt = try? _db.prepare(_setsSQL, [_userId])
            {
                for _row in _stmt
                {
                    let _rawId = _row[0]

                    let _setId: Int64?
                    if let _v = _rawId as? Int64 { _setId = _v }
                    else if let _v = _rawId as? Int { _setId = Int64(_v) }
                    else { _setId = nil }

                    guard let _id = _setId,
                          let _name = _row[1] as? String,
                          let _updatedAt = _row[2] as? String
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
                let _cardCount = sumCount(db: _db, sql: _countCardsSQL, args: [_set.id])

                // loads the precomputed due count for the set
                var _dueToday: Int64 = 0

                if let _row = (try? _db.prepare(_setProgressSQL, [_userId, _set.id]))?.makeIterator().next()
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

                if let _stmt = try? _db.prepare(_flashcardIdsSQL, [_set.id])
                {
                    for _row in _stmt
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
                    if (try? _db.prepare(_hasProgressSQL, [_userId, _flashcardId]))?.makeIterator().next() != nil
                    {
                        _reviewedCount += 1
                    }
                }

                _setsWithStats.append((set: _set, dueToday: _dueToday, cardCount: _cardCount, reviewedCount: _reviewedCount))
            }

            // applies the selected ordering logic
            // sorts sets based on the selected dashboard option
            switch option
            {
            case .recent:
                _setsWithStats.sort { $0.set.updatedAt > $1.set.updatedAt }
            case .oldest:
                _setsWithStats.sort { $0.set.updatedAt < $1.set.updatedAt }
            case .recommended:
                _setsWithStats.sort
                {
                    if $0.dueToday != $1.dueToday
                    {
                        return $0.dueToday > $1.dueToday
                    }

                    let _p0 = $0.cardCount > 0 ? Double($0.reviewedCount) / Double($0.cardCount) : 0.0
                    let _p1 = $1.cardCount > 0 ? Double($1.reviewedCount) / Double($1.cardCount) : 0.0
                    return _p0 < _p1
                }
            }

            // converts stats into lightweight cards for the ui
            // returns a small curated list for the dashboard
            var _sets: [SetCardInfo] = []
            let _limit = min(6, _setsWithStats.count)

            for _i in 0..<_limit
            {
                let _item = _setsWithStats[_i]
                let _new = _item.cardCount > _item.reviewedCount ? _item.cardCount - _item.reviewedCount : 0
                let _progress = _item.cardCount > 0 ? Double(_item.reviewedCount) / Double(_item.cardCount) : 0.0

                _sets.append(
                    SetCardInfo(
                        id: Int(_item.set.id),
                        name: _item.set.name,
                        due: Int(_item.dueToday),
                        new: Int(_new),
                        progress: _progress
                    )
                )
            }

            return _sets
        }
        catch
        {
            return []
        }
    }

    private func fetchRecentAchievement() -> AchievementInfo?
    {
        // blocks querying when no user is signed in
        guard let _username = UserSession.currentUsername else
        {
            return nil
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()

            // opens a connection to the local database
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return nil
            }

            _ = try? _db.run("PRAGMA foreign_keys = ON;")

            // finds the user id for the current username
            let _userIdSQL: String =
            """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1;
            """

            var _userId: Int64 = 0

            if let _row = (try? _db.prepare(_userIdSQL, [_username]))?.makeIterator().next()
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

            if let _row = (try? _db.prepare(_latestSQL, [_userId]))?.makeIterator().next()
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
            if let _row = (try? _db.prepare(_detailsSQL, [_achievementId]))?.makeIterator().next()
            {
                if let _key = _row[0] as? String,
                   let _title = _row[1] as? String,
                   let _rawDesc = _row[2] as? String,
                   let _icon = _row[3] as? String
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

                    return AchievementInfo(
                        key: _key,
                        title: _title,
                        description: _description,
                        icon: _icon,
                        points: _points
                    )
                }
            }

            return nil
        }
        catch
        {
            return nil
        }
    }

    private func capitaliseFirst(_ s: String) -> String
    {
        // keeps the original string when it is empty
        guard let _first = s.first else
        {
            return s
        }

        return String(_first).uppercased() + s.dropFirst()
    }

    private func sumInt64(db: Connection, sql: String, args: [Binding?]) -> Int64
    {
        // returns a summed integer value or zero
        if let _row = (try? db.prepare(sql, args))?.makeIterator().next()
        {
            if let _v = _row[0] as? Int64 { return _v }
            if let _v = _row[0] as? Int { return Int64(_v) }
        }

        return 0
    }

    private func sumDouble(db: Connection, sql: String, args: [Binding?]) -> Double
    {
        // returns a summed double value or zero
        if let _row = (try? db.prepare(sql, args))?.makeIterator().next()
        {
            if let _v = _row[0] as? Double { return _v }
            if let _v = _row[0] as? Int64 { return Double(_v) }
            if let _v = _row[0] as? Int { return Double(_v) }
        }

        return 0.0
    }

    private func sumCount(db: Connection, sql: String, args: [Binding?]) -> Int64
    {
        // returns a count value or zero
        if let _row = (try? db.prepare(sql, args))?.makeIterator().next()
        {
            if let _v = _row[0] as? Int64 { return _v }
            if let _v = _row[0] as? Int { return Int64(_v) }
        }

        return 0
    }
}

struct DashboardStats
{
    let dueToday: Int
    let newCards: Int
    let streak: Int
    let totalQuestions: Int
    let totalMinutes: Int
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
