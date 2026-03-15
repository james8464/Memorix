import Foundation
import SQLite

// temporary data seeder used by sidebar tools
final class TemporaryDataSeederService
{
    static let shared = TemporaryDataSeederService()

    private let _runLock = NSLock()
    private var _isRunning: Bool = false
    private let _learnerProfile: TemporaryLearnerProfile = .averageALevel
    private let _runVolume: TemporaryRunVolume = .moderate
    private let _isoFormatter: ISO8601DateFormatter
    private let _dayKeyFormatter: DateFormatter

    // constructor
    private init()
    {
        let _newIsoFormatter = ISO8601DateFormatter()
        _newIsoFormatter.formatOptions = [.withInternetDateTime]
        _newIsoFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        _isoFormatter = _newIsoFormatter

        let _newDayKeyFormatter = DateFormatter()
        _newDayKeyFormatter.locale = Locale(identifier: "en_GB_POSIX")
        _newDayKeyFormatter.timeZone = TimeZone.current
        _newDayKeyFormatter.dateFormat = "yyyy-MM-dd"
        _dayKeyFormatter = _newDayKeyFormatter
    }

    // runs one temporary seeding action
    func run(action: TemporarySeedAction, progress: TemporarySeedProgressState) async
    {
        if !beginRun()
        {
            await MainActor.run
            {
                progress.fail(message: "another temporary action is already running")
            }
            return
        }

        defer
        {
            endRun()
        }

        switch action
        {
        case .createSetsAndFolders:
            await runCreateSetsAndFolders(progress: progress)
        case .populateStatistics:
            await runPopulateStatistics(progress: progress)
        }
    }

    // locks service so only one run can happen
    private func beginRun() -> Bool
    {
        _runLock.lock()
        defer
        {
            _runLock.unlock()
        }

        if _isRunning
        {
            return false
        }

        _isRunning = true
        return true
    }

    // unlocks service after run
    private func endRun()
    {
        _runLock.lock()
        _isRunning = false
        _runLock.unlock()
    }

    // keeps old entrypoint working
    private func runCreateSetsAndFolders(progress: TemporarySeedProgressState) async
    {
        await runCreateSetsAndFolders(description: "general a-level revision", setCount: 4, progress: progress)
    }

    // creates one folder and custom sets from user input
    func runCreateSetsAndFolders(description: String, setCount: Int, progress: TemporarySeedProgressState) async
    {
        await MainActor.run
        {
            progress.start(action: .createSetsAndFolders, totalSteps: 9)
            progress.update(phase: "checking logged-in user", completed: 0)
        }

        let _trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        if _trimmedDescription.isEmpty
        {
            await MainActor.run
            {
                progress.fail(message: "enter a description first")
            }
            return
        }

        let _setCount = min(max(setCount, 1), 10)

        guard let _username = UserSession.currentUsername
        else
        {
            await MainActor.run
            {
                progress.fail(message: "no logged-in user")
            }
            return
        }

        let _userRoot: URL
        do
        {
            _userRoot = try DatabaseManager.checkIfUserFolderExists(username: _username)
        }
        catch
        {
            await MainActor.run
            {
                progress.fail(message: "could not prepare user folder")
            }
            return
        }

        let _database: Connection
        do
        {
            _database = try openDatabase()
        }
        catch
        {
            await MainActor.run
            {
                progress.fail(message: "could not open database")
            }
            return
        }

        guard let _userId = fetchUserId(username: _username, database: _database)
        else
        {
            await MainActor.run
            {
                progress.fail(message: "could not resolve user id")
            }
            return
        }

        await MainActor.run
        {
            progress.update(phase: "planning folder and sets", completed: 1)
        }

        var _summary = TemporaryRunSummary()
        let _existingFolderNames = fetchAllFolderNames(database: _database)
        let _existingSetNames = fetchSetNamesForUser(database: _database, userId: _userId)
        let _folderPlan: FolderPlan
        do
        {
            _folderPlan = try await buildFolderPlan(description: _trimmedDescription, setCount: _setCount, existingFolderNames: _existingFolderNames, existingSetNames: _existingSetNames)
        }
        catch
        {
            await MainActor.run
            {
                progress.fail(message: "could not plan the folder and sets")
            }
            return
        }

        await MainActor.run
        {
            progress.update(phase: "creating folder", completed: 2)
            progress.totalSteps = _folderPlan.sets.count + 6
        }

        let _folderDate = randomDateInPast(daysBack: 30)
        let _folderUrl = _userRoot.appendingPathComponent(_folderPlan.folderName, isDirectory: true)

        if !FileOperations.fileExists(at: _folderUrl)
        {
            do
            {
                try FileOperations.createDirectoryIfNeeded(at: _folderUrl)
            }
            catch
            {
                await MainActor.run
                {
                    progress.fail(message: "could not create folder")
                }
                return
            }
        }

        _summary.foldersCreated = 1

        for _index in _folderPlan.sets.indices
        {
            let _step = 3 + _index
            let _planItem = _folderPlan.sets[_index]
            await MainActor.run
            {
                progress.update(phase: "generating set \(_index + 1) of \(_folderPlan.sets.count)", completed: _step)
            }

            let _generatedCards: [FlashcardWithQuality]
            do
            {
                _generatedCards = try await generateCardsForSet(description: _trimmedDescription, folderName: _folderPlan.folderName, setName: _planItem.setName, topic: _planItem.topic, desiredCount: 14)
            }
            catch
            {
                await MainActor.run
                {
                    progress.addWarning("ai failed for set: \(_planItem.setName)")
                }
                _summary.warnings.append("ai failed for set: \(_planItem.setName)")
                _generatedCards = []
            }

            var _cardsForSet = normaliseGeneratedCards(_generatedCards, minimum: 10, maximum: 16)
            _cardsForSet = addFallbackCardsIfNeeded(cards: _cardsForSet, topic: _planItem.topic, minimum: 10, maximum: 16)
            if _cardsForSet.count < 10
            {
                await MainActor.run
                {
                    progress.addWarning("not enough cards for set: \(_planItem.setName)")
                }
                _summary.warnings.append("not enough cards for set: \(_planItem.setName)")
                continue
            }

            do
            {
                let _savedUrl = try saveGeneratedSet(username: _username, folderURL: _folderUrl, setName: _planItem.setName, cards: _cardsForSet)
                let _setDate = randomDateBetween(start: _folderDate, end: Date())
                applyBackdatedSetTimestamp(database: _database, userId: _userId, setFilePath: _savedUrl.path, date: _setDate)

                _summary.setsCreated += 1
                _summary.cardsCreated += _cardsForSet.count
            }
            catch
            {
                await MainActor.run
                {
                    progress.addWarning("save failed for set: \(_planItem.setName)")
                }
                _summary.warnings.append("save failed for set: \(_planItem.setName)")
            }
        }

        await MainActor.run
        {
            progress.update(phase: "dating folder and sets", completed: _folderPlan.sets.count + 3)
        }

        if _summary.setsCreated > 0
        {
            applyBackdatedFolderTimestamp(database: _database, userId: _userId, folderName: _folderPlan.folderName, date: _folderDate)
        }

        await MainActor.run
        {
            progress.update(phase: "rebuilding search index", completed: _folderPlan.sets.count + 4)
        }

        do
        {
            let _searchIndex = try SearchIndex(username: _username)
            try _searchIndex.build()
        }
        catch
        {
            await MainActor.run
            {
                progress.addWarning("search index rebuild failed")
            }
            _summary.warnings.append("search index rebuild failed")
        }

        AllSetsActions.notifyDataChanged()

        if _summary.setsCreated == 0
        {
            await MainActor.run
            {
                progress.fail(message: "could not generate folders and sets")
            }
            return
        }

        let _warningCount = _summary.warnings.count
        let _summaryText = "created \(_summary.setsCreated) sets and \(_summary.cardsCreated) cards in \(_folderPlan.folderName) (\(_warningCount) warnings)"
        await MainActor.run
        {
            progress.finish(summary: _summaryText)
        }
    }

    // adds realistic study sessions over last 30 days
    private func runPopulateStatistics(progress: TemporarySeedProgressState) async
    {
        await MainActor.run
        {
            progress.start(action: .populateStatistics, totalSteps: 11)
            progress.update(phase: "checking logged-in user", completed: 0)
        }

        guard let _username = UserSession.currentUsername
        else
        {
            await MainActor.run
            {
                progress.fail(message: "no logged-in user")
            }
            return
        }

        let _database: Connection
        do
        {
            _database = try openDatabase()
        }
        catch
        {
            await MainActor.run
            {
                progress.fail(message: "could not open database")
            }
            return
        }

        guard let _userId = fetchUserId(username: _username, database: _database)
        else
        {
            await MainActor.run
            {
                progress.fail(message: "could not resolve user id")
            }
            return
        }

        await MainActor.run
        {
            progress.update(phase: "loading available sets", completed: 1)
        }

        let _sets = fetchSetsWithCards(database: _database, userId: _userId)
        if _sets.isEmpty
        {
            await MainActor.run
            {
                progress.fail(message: "no sets with flashcards were found")
            }
            return
        }

        let _scheduler = SM2Scheduler()
        let _calendar = Calendar.current
        let _today = _calendar.startOfDay(for: Date())
        guard let _startDay = _calendar.date(byAdding: .day, value: -29, to: _today)
        else
        {
            await MainActor.run
            {
                progress.fail(message: "could not calculate date range")
            }
            return
        }

        await MainActor.run
        {
            progress.update(phase: "reading existing history", completed: 2)
        }

        let _existingDailyCounts = fetchExistingDailySessionCounts(database: _database, userId: _userId, startDay: _startDay, endDay: _today)
        let _existingModeCounts = fetchExistingModeCounts(database: _database, userId: _userId)
        let _focusSetIds = pickFocusSetIds(database: _database, userId: _userId, sets: _sets, targetCount: min(3, _sets.count))
        let _weakSetIds = pickWeakSetIds(database: _database, userId: _userId, sets: _sets, targetCount: min(2, _sets.count))

        let _baseSkill = estimateExistingSkill(database: _database, userId: _userId)
        let _dailyPlans = buildDailyPlans(startDay: _startDay, endDay: _today, existingDailyCounts: _existingDailyCounts, profile: _learnerProfile, baseSkill: _baseSkill)

        await MainActor.run
        {
            progress.update(phase: "planning human learning pattern", completed: 3)
        }

        var _summary = TemporaryRunSummary()
        var _modeCounts: [SeedMode: Int] = [:]
        var _touchedCards: [Int: Date] = [:]
        var _remainingSessions = _runVolume.maxSessionsPerRun
        var _insertFailureCount = 0

        for _dayIndex in _dailyPlans.indices
        {
            if _remainingSessions <= 0
            {
                break
            }

            let _plan = _dailyPlans[_dayIndex]
            let _day = _plan.day
            let _dayKey = dayKey(for: _day)
            let _existingDayCount = _existingDailyCounts[_dayKey] ?? 0
            var _sessionsToday = max(0, _plan.targetSessions - _existingDayCount)

            if _plan.shouldSkip && _existingDayCount == 0
            {
                _summary.skippedDays += 1
                continue
            }

            if _sessionsToday == 0
            {
                continue
            }

            _sessionsToday = min(_sessionsToday, _remainingSessions)
            let _sessionStarts = buildSessionStartsForDay(day: _day, count: _sessionsToday)
            if _sessionStarts.isEmpty
            {
                continue
            }

            var _lastSetIdToday: Int? = nil
            var _insertedToday = 0

            for _sessionIndex in _sessionStarts.indices
            {
                guard let _set = chooseSetForSession(sets: _sets, focusSetIds: _focusSetIds, weakSetIds: _weakSetIds, previousSetId: _lastSetIdToday, dayProgress: _plan.confidenceTrend)
                else
                {
                    continue
                }

                _lastSetIdToday = _set.setId
                let _mode = chooseModeForSession(existingModeCounts: _existingModeCounts, seededModeCounts: _modeCounts, dayProgress: _plan.confidenceTrend)
                let _times = makeSessionTimes(startedAt: _sessionStarts[_sessionIndex], mode: _mode)
                let _fatiguePenalty = Double(_sessionIndex) * 0.02
                let _sessionSkill = clamp(_plan.daySkill - _fatiguePenalty + Double.random(in: -0.03...0.04), minimum: 0.20, maximum: 0.98)

                let _inserted: Bool
                switch _mode
                {
                case .flashcardReview:
                    _inserted = insertFlashcardReviewSession(database: _database, scheduler: _scheduler, userId: _userId, set: _set, startedAt: _times.startedAt, endedAt: _times.endedAt, skill: _sessionSkill, touchedCards: &_touchedCards)
                case .quiz:
                    _inserted = insertQuizSession(database: _database, scheduler: _scheduler, userId: _userId, set: _set, startedAt: _times.startedAt, endedAt: _times.endedAt, skill: _sessionSkill, touchedCards: &_touchedCards)
                case .blocks:
                    _inserted = insertBlocksSession(database: _database, userId: _userId, set: _set, startedAt: _times.startedAt, endedAt: _times.endedAt, skill: _sessionSkill)
                case .memoryLadder:
                    _inserted = insertMemoryLadderSession(database: _database, scheduler: _scheduler, userId: _userId, set: _set, startedAt: _times.startedAt, endedAt: _times.endedAt, skill: _sessionSkill, touchedCards: &_touchedCards)
                case .ticTacToe:
                    _inserted = insertTicTacToeSession(database: _database, scheduler: _scheduler, userId: _userId, set: _set, startedAt: _times.startedAt, endedAt: _times.endedAt, skill: _sessionSkill, touchedCards: &_touchedCards)
                }

                if _inserted
                {
                    _summary.sessionsCreated += 1
                    _insertedToday += 1
                    _remainingSessions -= 1
                    _modeCounts[_mode, default: 0] += 1
                }
                else
                {
                    _insertFailureCount += 1
                    if _insertFailureCount <= 6
                    {
                        await MainActor.run
                        {
                            progress.addWarning("one session insert failed and was skipped")
                        }
                    }
                }
            }

            if _insertedToday > 0
            {
                _summary.activeDays += 1
            }

            if _dayIndex == 7
            {
                await MainActor.run
                {
                    progress.update(phase: "simulating early period", completed: 4)
                }
            }

            if _dayIndex == 15
            {
                await MainActor.run
                {
                    progress.update(phase: "simulating middle period", completed: 5)
                }
            }

            if _dayIndex == 23
            {
                await MainActor.run
                {
                    progress.update(phase: "simulating recent period", completed: 6)
                }
            }
        }

        await MainActor.run
        {
            progress.update(phase: "backdating card progress", completed: 7)
        }

        backdateTouchedCardProgress(database: _database, userId: _userId, touchedCards: _touchedCards)

        await MainActor.run
        {
            progress.update(phase: "recomputing set metrics", completed: 8)
        }

        recomputeSetProgress(database: _database, userId: _userId, sets: _sets)

        await MainActor.run
        {
            progress.update(phase: "refreshing app views", completed: 9)
        }

        AllSetsActions.notifyDataChanged()

        if _summary.sessionsCreated == 0
        {
            await MainActor.run
            {
                progress.fail(message: "no sessions were inserted")
            }
            return
        }

        _summary.modeCounts["fr"] = _modeCounts[.flashcardReview, default: 0]
        _summary.modeCounts["quiz"] = _modeCounts[.quiz, default: 0]
        _summary.modeCounts["blocks"] = _modeCounts[.blocks, default: 0]
        _summary.modeCounts["ladder"] = _modeCounts[.memoryLadder, default: 0]
        _summary.modeCounts["ttt"] = _modeCounts[.ticTacToe, default: 0]

        let _fr = _summary.modeCounts["fr"] ?? 0
        let _quiz = _summary.modeCounts["quiz"] ?? 0
        let _blocks = _summary.modeCounts["blocks"] ?? 0
        let _ladder = _summary.modeCounts["ladder"] ?? 0
        let _ttt = _summary.modeCounts["ttt"] ?? 0
        let _summaryText = "seeded \(_summary.sessionsCreated) sessions from \(dayKey(for: _startDay)) to \(dayKey(for: _today)) • active days \(_summary.activeDays) • skipped days \(_summary.skippedDays) • fr \(_fr) quiz \(_quiz) blocks \(_blocks) ladder \(_ladder) ttt \(_ttt)"

        await MainActor.run
        {
            progress.update(phase: "finalising summary", completed: 10)
            progress.finish(summary: _summaryText)
        }
    }

    // opens app database with foreign keys enabled
    private func openDatabase() throws -> Connection
    {
        _ = try DatabaseManager.checkIfDatabaseExists()
        let _database = try Connection(DatabaseManager.databaseURL.path)
        try _database.run("PRAGMA foreign_keys = ON;")
        return _database
    }

    // gets user id for username
    private func fetchUserId(username: String, database: Connection) -> Int?
    {
        let _sql =
            """
            SELECT id
            FROM users
            WHERE username=?
            LIMIT 1;
            """

        guard let _row = (try? database.prepare(_sql, username))?.makeIterator().next()
        else
        {
            return nil
        }

        if let _id = _row[0] as? Int64
        {
            return Int(_id)
        }

        if let _id = _row[0] as? Int
        {
            return _id
        }

        return nil
    }

    // reads all existing folder names across whole database
    private func fetchAllFolderNames(database: Connection) -> Set<String>
    {
        let _sql =
            """
            SELECT LOWER(name)
            FROM folders;
            """

        var _names: Set<String> = []
        if let _statement = try? database.prepare(_sql)
        {
            for _row in _statement
            {
                if let _name = _row[0] as? String
                {
                    _names.insert(_name)
                }
            }
        }

        return _names
    }

    // gets existing set names for one user
    private func fetchSetNamesForUser(database: Connection, userId: Int) -> Set<String>
    {
        let _sql =
            """
            SELECT LOWER(name)
            FROM flashcard_sets
            WHERE user_id=?;
            """

        var _names: Set<String> = []
        if let _statement = try? database.prepare(_sql, userId)
        {
            for _row in _statement
            {
                if let _name = _row[0] as? String
                {
                    _names.insert(_name)
                }
            }
        }

        return _names
    }

    // set plan item used during generation
    private struct SetPlan
    {
        let folderName: String
        let setName: String
        let topic: String
    }

    // folder plan used by custom creation
    private struct FolderPlan
    {
        let folderName: String
        let sets: [SetPlan]
    }

    // raw plan shape returned by the llm
    private struct GeneratedFolderPlan: Decodable
    {
        let folderName: String
        let sets: [GeneratedSetPlan]
    }

    // raw set item returned by the llm
    private struct GeneratedSetPlan: Decodable
    {
        let name: String
        let topic: String
    }

    // minimal set context used during statistics seeding
    private struct SetSeedInfo
    {
        let setId: Int
        let setName: String
        let cardIds: [Int]
    }

    // supported seeded modes
    private enum SeedMode
    {
        case flashcardReview
        case quiz
        case blocks
        case memoryLadder
        case ticTacToe
    }

    // plans one folder and its sets from a user description
    private func buildFolderPlan(description: String, setCount: Int, existingFolderNames: Set<String>, existingSetNames: Set<String>) async throws -> FolderPlan
    {
        let _generatedPlan = try await generateFolderPlan(description: description, setCount: setCount)
        let _fallbackFolderName = makeFallbackFolderName(from: description)
        let _folderBaseName = sanitisedGeneratedName(_generatedPlan.folderName, fallback: _fallbackFolderName)
        let _folderName = nextUniqueFolderName(baseName: _folderBaseName, existingNames: existingFolderNames)

        var _usedSetNames = existingSetNames
        var _plans: [SetPlan] = []

        for _generatedSet in _generatedPlan.sets
        {
            if _plans.count >= setCount
            {
                break
            }

            let _fallbackSetName = "\(_folderName) \(_plans.count + 1)"
            let _setBaseName = sanitisedGeneratedName(_generatedSet.name, fallback: _fallbackSetName)
            let _setName = nextUniqueSetName(baseName: _setBaseName, usedSetNames: &_usedSetNames)
            let _topic = cleanCardText(_generatedSet.topic)
            let _finalTopic: String
            if _topic.isEmpty
            {
                _finalTopic = "a-level revision on \(description)"
            }
            else
            {
                _finalTopic = _topic
            }

            _plans.append(SetPlan(folderName: _folderName, setName: _setName, topic: _finalTopic))
        }

        let _fallbackStyles =
            [
                ("core ideas", "core ideas and key facts"),
                ("exam practice", "short exam-style questions and mark points"),
                ("mistakes", "common mistakes and how to correct them"),
                ("applied examples", "applied examples and worked situations"),
                ("quick recall", "quick recall prompts for active memory")
            ]

        var _styleIndex = 0
        while _plans.count < setCount
        {
            let _style = _fallbackStyles[_styleIndex % _fallbackStyles.count]
            let _rawSetName = "\(_folderName) - \(_style.0)"
            let _setName = nextUniqueSetName(baseName: _rawSetName, usedSetNames: &_usedSetNames)
            let _topic = "a-level revision on \(description) with focus on \(_style.1)"
            _plans.append(SetPlan(folderName: _folderName, setName: _setName, topic: _topic))
            _styleIndex += 1
        }

        return FolderPlan(folderName: _folderName, sets: _plans)
    }

    // makes sure each generated set name is unique for this user
    private func nextUniqueSetName(baseName: String, usedSetNames: inout Set<String>) -> String
    {
        let _trimmedBaseName = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        var _candidate = _trimmedBaseName
        var _counter = 2
        while usedSetNames.contains(_candidate.lowercased())
        {
            _candidate = "\(_trimmedBaseName) \(_counter)"
            _counter += 1
        }

        usedSetNames.insert(_candidate.lowercased())
        return _candidate
    }

    // makes sure the folder name is unique across all users
    private func nextUniqueFolderName(baseName: String, existingNames: Set<String>) -> String
    {
        let _trimmedBaseName = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        var _candidate = _trimmedBaseName
        var _counter = 2
        while existingNames.contains(_candidate.lowercased())
        {
            _candidate = "\(_trimmedBaseName) \(_counter)"
            _counter += 1
        }

        return _candidate
    }

    // asks the llm to plan one folder and several sets
    private func generateFolderPlan(description: String, setCount: Int) async throws -> GeneratedFolderPlan
    {
        let _systemPrompt =
            """
            You plan flashcard content for a study app.
            Return only one valid JSON object.
            Use this exact shape:
            {"folderName":"short folder name","sets":[{"name":"short set name","topic":"clear subtopic focus"}]}
            Rules:
            - make exactly \(setCount) sets
            - folderName must be 2 to 5 words
            - set names must be short and distinct
            - topics must explain what each set should cover
            - do not add markdown or any text outside the JSON object
            """

        let _userPrompt =
            """
            Study request:
            \(description)

            Make one folder for this request and exactly \(setCount) sets that all belong in that folder.
            """

        let _response = try await FlashcardLLMGenerator.shared.generateStructuredText(systemPrompt: _systemPrompt, userPrompt: _userPrompt)
        return try parseGeneratedFolderPlan(from: _response)
    }

    // parses the llm folder plan json
    private func parseGeneratedFolderPlan(from response: String) throws -> GeneratedFolderPlan
    {
        guard let _json = extractJSONObject(from: response)
        else
        {
            throw NSError(domain: "TemporaryDataSeeder", code: 11, userInfo: [NSLocalizedDescriptionKey: "missing plan json"])
        }

        let _data = Data(_json.utf8)
        return try JSONDecoder().decode(GeneratedFolderPlan.self, from: _data)
    }

    // pulls one json object out of a raw llm response
    private func extractJSONObject(from response: String) -> String?
    {
        let _cleaned = response.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let _startIndex = _cleaned.firstIndex(of: "{")
        else
        {
            return nil
        }

        let _slice = String(_cleaned[_startIndex...])
        var _braceDepth = 0
        var _isInsideString = false
        var _shouldEscapeNext = false

        for _index in _slice.indices
        {
            let _character = _slice[_index]

            if _shouldEscapeNext
            {
                _shouldEscapeNext = false
                continue
            }

            if _character == "\\"
            {
                _shouldEscapeNext = true
                continue
            }

            if _character == "\""
            {
                _isInsideString.toggle()
                continue
            }

            if _isInsideString
            {
                continue
            }

            if _character == "{"
            {
                _braceDepth += 1
            }
            else if _character == "}"
            {
                _braceDepth -= 1
                if _braceDepth == 0
                {
                    return String(_slice[..._index])
                }
            }
        }

        return nil
    }

    // keeps generated names safe for files and folders
    private func sanitisedGeneratedName(_ input: String, fallback: String) -> String
    {
        var _name = input.trimmingCharacters(in: .whitespacesAndNewlines)

        _name = _name.replacingOccurrences(of: "\"", with: "")
        _name = _name.replacingOccurrences(of: "/", with: "-")
        _name = _name.replacingOccurrences(of: ":", with: "-")
        _name = _name.replacingOccurrences(of: "\n", with: " ")
        _name = _name.replacingOccurrences(of: "\t", with: " ")

        let _parts = _name.split(separator: " ")
        _name = _parts.joined(separator: " ")

        if _name.isEmpty || _name == "." || _name == ".."
        {
            return fallback
        }

        return _name
    }

    // makes a simple fallback folder name from the request
    private func makeFallbackFolderName(from description: String) -> String
    {
        let _cleaned = cleanCardText(description)
        let _parts = _cleaned.split(separator: " ")

        var _pickedWords: [String] = []
        for _part in _parts
        {
            let _word = String(_part)
            if _word.count < 3
            {
                continue
            }

            _pickedWords.append(_word.capitalized)
            if _pickedWords.count == 4
            {
                break
            }
        }

        if _pickedWords.isEmpty
        {
            return "Study Topic"
        }

        return _pickedWords.joined(separator: " ")
    }

    // asks llm for cards and retries once if first attempt fails
    private func generateCardsForSet(description: String, folderName: String, setName: String, topic: String, desiredCount: Int) async throws -> [FlashcardWithQuality]
    {
        let _minimumCount = max(8, desiredCount - 2)
        let _maximumCount = desiredCount + 2
        let _promptPrimary =
            """
            make between \(_minimumCount) and \(_maximumCount) concise A-level flashcards
            Overall request: \(description)
            Folder name: \(folderName)
            Set title: \(setName)
            Set focus: \(topic)
            each term must be short and easy to scan
            each definition must be unique and not repeated
            include definitions examples exam wording and formula use when relevant
            keep definition length to one or two short sentences
            """

        do
        {
            return try await FlashcardGenerator.generate(from: _promptPrimary)
            {
                _ in
            }
        }
        catch
        {
            let _promptRetry =
                """
                make \(_minimumCount) to \(_maximumCount) short A-level flashcards for \(topic)
                keep them linked to \(description)
                keep terms short and avoid duplicate definitions
                """

            return try await FlashcardGenerator.generate(from: _promptRetry)
            {
                _ in
            }
        }
    }

    // cleans generated cards and limits card count
    private func normaliseGeneratedCards(_ cards: [FlashcardWithQuality], minimum: Int, maximum: Int) -> [[String: String]]
    {
        var _cleaned: [[String: String]] = []
        var _seenPairs: Set<String> = []
        var _seenTerms: Set<String> = []
        var _seenDefinitionStarts: Set<String> = []

        for _card in cards
        {
            let _term = cleanCardText(_card.term)
            let _definition = cleanCardText(_card.definition)
            if _term.isEmpty || _definition.isEmpty
            {
                continue
            }

            if _term.count > 120 || _definition.count > 420
            {
                continue
            }

            if _term.lowercased() == _definition.lowercased()
            {
                continue
            }

            let _termKey = normalisedDedupKey(_term)
            let _definitionKey = normalisedDedupKey(_definition)
            let _pairKey = "\(_termKey)|||\(_definitionKey)"
            if _seenTerms.contains(_termKey)
            {
                continue
            }

            let _definitionStart = String(_definitionKey.prefix(54))
            if _seenDefinitionStarts.contains(_definitionStart)
            {
                continue
            }

            if _seenPairs.contains(_pairKey)
            {
                continue
            }

            if isNearDuplicateCard(term: _termKey, definition: _definitionKey, cards: _cleaned)
            {
                continue
            }

            _seenPairs.insert(_pairKey)
            _seenTerms.insert(_termKey)
            _seenDefinitionStarts.insert(_definitionStart)
            _cleaned.append(["term": _term, "definition": _definition])
        }

        let _targetCount = Int.random(in: minimum...maximum)
        if _cleaned.count > _targetCount
        {
            _cleaned = Array(_cleaned.prefix(_targetCount))
        }

        return _cleaned
    }

    // checks for near-duplicate cards using simple text overlap
    private func isNearDuplicateCard(term: String, definition: String, cards: [[String: String]]) -> Bool
    {
        for _card in cards
        {
            let _existingTerm = normalisedDedupKey(_card["term"] ?? "")
            let _existingDefinition = normalisedDedupKey(_card["definition"] ?? "")
            if _existingTerm == term
            {
                return true
            }

            if _existingDefinition == definition
            {
                return true
            }

            if !_existingDefinition.isEmpty && !definition.isEmpty
            {
                let _existingStart = String(_existingDefinition.prefix(48))
                let _newStart = String(definition.prefix(48))
                if _existingStart == _newStart
                {
                    return true
                }
            }
        }

        return false
    }

    // adds deterministic cards when ai cards are not enough
    private func addFallbackCardsIfNeeded(cards: [[String: String]], topic: String, minimum: Int, maximum: Int) -> [[String: String]]
    {
        var _result = cards
        if _result.count >= minimum
        {
            return _result
        }

        let _fallbackCards = buildFallbackCards(topic: topic, count: maximum)
        var _seenPairs: Set<String> = []
        for _card in _result
        {
            let _term = _card["term"] ?? ""
            let _definition = _card["definition"] ?? ""
            _seenPairs.insert("\(normalisedDedupKey(_term))|||\(normalisedDedupKey(_definition))")
        }

        for _fallbackCard in _fallbackCards
        {
            if _result.count >= maximum
            {
                break
            }

            let _term = _fallbackCard["term"] ?? ""
            let _definition = _fallbackCard["definition"] ?? ""
            if _term.isEmpty || _definition.isEmpty
            {
                continue
            }

            let _pairKey = "\(normalisedDedupKey(_term))|||\(normalisedDedupKey(_definition))"
            if _seenPairs.contains(_pairKey)
            {
                continue
            }

            _seenPairs.insert(_pairKey)
            _result.append(["term": _term, "definition": _definition])
        }

        if _result.count > maximum
        {
            _result = Array(_result.prefix(maximum))
        }

        return _result
    }

    // creates fallback cards from topic words
    private func buildFallbackCards(topic: String, count: Int) -> [[String: String]]
    {
        let _words = topic.lowercased().replacingOccurrences(of: ",", with: " ").replacingOccurrences(of: "-", with: " ").split(separator: " ")
        var _keywords: [String] = []
        for _wordPart in _words
        {
            let _word = String(_wordPart).trimmingCharacters(in: .whitespacesAndNewlines)
            if _word.count < 4
            {
                continue
            }

            if _keywords.contains(_word)
            {
                continue
            }

            _keywords.append(_word)
            if _keywords.count >= 8
            {
                break
            }
        }

        if _keywords.isEmpty
        {
            _keywords = ["core concept", "key term", "common mistake", "worked example"]
        }

        var _cards: [[String: String]] = []
        var _index = 0
        while _cards.count < count
        {
            let _keyword = _keywords[_index % _keywords.count]
            _index += 1

            let _term = "Explain \(_keyword)"
            let _definition = "\(_keyword.capitalized) is an important part of this topic and should be revised with a clear definition, one example, and one exam-style use."
            _cards.append(["term": _term, "definition": _definition])
        }

        return _cards
    }

    // removes extra whitespace and line breaks from ai card text
    private func cleanCardText(_ text: String) -> String
    {
        let _trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let _compact = _trimmed.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\t", with: " ")
        let _parts = _compact.split(separator: " ")
        return _parts.joined(separator: " ")
    }

    // makes a simple dedup key by removing punctuation and case
    private func normalisedDedupKey(_ text: String) -> String
    {
        let _lower = text.lowercased()
        let _allowed = CharacterSet.alphanumerics.union(CharacterSet.whitespaces)
        var _clean = ""
        for _unicodeScalar in _lower.unicodeScalars
        {
            if _allowed.contains(_unicodeScalar)
            {
                _clean.append(String(_unicodeScalar))
            }
        }

        let _parts = _clean.split(separator: " ")
        return _parts.joined(separator: " ")
    }

    // saves one generated set through existing save flow
    private func saveGeneratedSet(username: String, folderURL: URL, setName: String, cards: [[String: String]]) throws -> URL
    {
        let _draftsFolder = DatabaseManager.baseAppSupportURL.appendingPathComponent("Drafts", isDirectory: true)
        try FileOperations.createDirectoryIfNeeded(at: _draftsFolder)

        let _draftUrl = _draftsFolder.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")

        var _cardPayload: [[String: Any]] = []
        for _card in cards
        {
            var _payload: [String: Any] = [:]
            _payload["term"] = _card["term"] ?? ""
            _payload["definition"] = _card["definition"] ?? ""
            _cardPayload.append(_payload)
        }

        var _rootPayload: [String: Any] = [:]
        _rootPayload["name"] = setName
        _rootPayload["cards"] = _cardPayload

        let _data = try JSONSerialization.data(withJSONObject: _rootPayload, options: [.prettyPrinted])
        try _data.write(to: _draftUrl)

        var _savedFileUrl: URL? = nil
        var _setTitle = setName

        _ = try NewSetActions.saveSet(payloadData: _data, desiredName: setName, username: username, savedFileURL: &_savedFileUrl, setTitle: &_setTitle, destinationFolder: folderURL)

        let _ = try? FileOperations.safeRemoveItem(at: _draftUrl)

        if let _savedFileUrl = _savedFileUrl
        {
            return _savedFileUrl
        }

        throw NSError(domain: "TemporaryDataSeeder", code: 2, userInfo: [NSLocalizedDescriptionKey: "save did not return file path"])
    }

    // applies backdated timestamp to one set row
    private func applyBackdatedSetTimestamp(database: Connection, userId: Int, setFilePath: String, date: Date)
    {
        let _iso = isoString(date)
        let _sql =
            """
            UPDATE flashcard_sets
            SET created_at=?, updated_at=?
            WHERE user_id=? AND file_path=?;
            """

        _ = try? database.run(_sql, _iso, _iso, userId, setFilePath)
    }

    // applies backdated timestamp to one folder row
    private func applyBackdatedFolderTimestamp(database: Connection, userId: Int, folderName: String, date: Date)
    {
        let _iso = isoString(date)
        let _sql =
            """
            UPDATE folders
            SET created_at=?, updated_at=?
            WHERE user_id=? AND name=?;
            """

        _ = try? database.run(_sql, _iso, _iso, userId, folderName)
    }

    // loads all sets with flashcard ids for one user
    private func fetchSetsWithCards(database: Connection, userId: Int) -> [SetSeedInfo]
    {
        let _setsSql =
            """
            SELECT id, name
            FROM flashcard_sets
            WHERE user_id=?
            ORDER BY id ASC;
            """

        var _sets: [SetSeedInfo] = []

        guard let _setStatement = try? database.prepare(_setsSql, userId)
        else
        {
            return _sets
        }

        for _row in _setStatement
        {
            let _setId: Int
            if let _id = _row[0] as? Int64
            {
                _setId = Int(_id)
            }
            else if let _id = _row[0] as? Int
            {
                _setId = _id
            }
            else
            {
                continue
            }

            let _setName = (_row[1] as? String) ?? "set \(_setId)"

            let _cardsSql =
                """
                SELECT id
                FROM flashcards
                WHERE set_id=?
                ORDER BY id ASC;
                """

            var _cardIds: [Int] = []
            if let _cardStatement = try? database.prepare(_cardsSql, _setId)
            {
                for _cardRow in _cardStatement
                {
                    if let _id = _cardRow[0] as? Int64
                    {
                        _cardIds.append(Int(_id))
                    }
                    else if let _id = _cardRow[0] as? Int
                    {
                        _cardIds.append(_id)
                    }
                }
            }

            if !_cardIds.isEmpty
            {
                _sets.append(SetSeedInfo(setId: _setId, setName: _setName, cardIds: _cardIds))
            }
        }

        return _sets
    }

    // estimates baseline skill from existing recorded accuracy
    private func estimateExistingSkill(database: Connection, userId: Int) -> Double
    {
        var _correct = 0.0
        var _total = 0.0

        let _frSql =
            """
            SELECT SUM(correct), SUM(cards_reviewed)
            FROM flashcard_review_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """

        if let _row = (try? database.prepare(_frSql, userId))?.makeIterator().next()
        {
            if let _value = _row[0] as? Int64
            {
                _correct += Double(_value)
            }
            else if let _value = _row[0] as? Double
            {
                _correct += _value
            }

            if let _value = _row[1] as? Int64
            {
                _total += Double(_value)
            }
            else if let _value = _row[1] as? Double
            {
                _total += _value
            }
        }

        let _quizSql =
            """
            SELECT SUM(questions_correct), SUM(questions_total)
            FROM quiz_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
            """

        if let _row = (try? database.prepare(_quizSql, userId))?.makeIterator().next()
        {
            if let _value = _row[0] as? Int64
            {
                _correct += Double(_value)
            }
            else if let _value = _row[0] as? Double
            {
                _correct += _value
            }

            if let _value = _row[1] as? Int64
            {
                _total += Double(_value)
            }
            else if let _value = _row[1] as? Double
            {
                _total += _value
            }
        }

        if _total <= 0
        {
            return 0.55
        }

        return clamp(_correct / _total, minimum: 0.35, maximum: 0.85)
    }

    // gets existing sessions per day across all tracked modes
    private func fetchExistingDailySessionCounts(database: Connection, userId: Int, startDay: Date, endDay: Date) -> [String: Int]
    {
        let _startIso = isoString(startDay)
        let _endIso = isoString(endDay.addingTimeInterval(86399))
        let _sql =
            """
            SELECT day_key, COUNT(1)
            FROM
            (
                SELECT date(ended_at) AS day_key
                FROM flashcard_review_sessions
                WHERE user_id=? AND ended_at IS NOT NULL AND ended_at>=? AND ended_at<=?
                UNION ALL
                SELECT date(ended_at) AS day_key
                FROM quiz_sessions
                WHERE user_id=? AND ended_at IS NOT NULL AND ended_at>=? AND ended_at<=?
                UNION ALL
                SELECT date(ended_at) AS day_key
                FROM blocks_sessions
                WHERE user_id=? AND ended_at IS NOT NULL AND ended_at>=? AND ended_at<=?
                UNION ALL
                SELECT date(ended_at) AS day_key
                FROM ladder_sessions
                WHERE user_id=? AND ended_at IS NOT NULL AND ended_at>=? AND ended_at<=?
                UNION ALL
                SELECT date(ended_at) AS day_key
                FROM ttt_sessions
                WHERE user_id=? AND ended_at IS NOT NULL AND ended_at>=? AND ended_at<=?
            )
            GROUP BY day_key;
            """

        var _counts: [String: Int] = [:]
        if let _statement = try? database.prepare(_sql, userId, _startIso, _endIso, userId, _startIso, _endIso, userId, _startIso, _endIso, userId, _startIso, _endIso, userId, _startIso, _endIso)
        {
            for _row in _statement
            {
                guard let _dayKey = _row[0] as? String
                else
                {
                    continue
                }

                if let _count = _row[1] as? Int64
                {
                    _counts[_dayKey] = Int(_count)
                }
                else if let _count = _row[1] as? Int
                {
                    _counts[_dayKey] = _count
                }
            }
        }

        return _counts
    }

    // gets existing mode totals to balance generated sessions
    private func fetchExistingModeCounts(database: Connection, userId: Int) -> [SeedMode: Int]
    {
        var _counts: [SeedMode: Int] = [:]
        let _mapping: [(SeedMode, String)] =
            [
                (.flashcardReview, "flashcard_review_sessions"),
                (.quiz, "quiz_sessions"),
                (.blocks, "blocks_sessions"),
                (.memoryLadder, "ladder_sessions"),
                (.ticTacToe, "ttt_sessions")
            ]

        for _item in _mapping
        {
            let _sql =
                """
                SELECT COUNT(1)
                FROM \(_item.1)
                WHERE user_id=? AND ended_at IS NOT NULL;
                """

            if let _row = (try? database.prepare(_sql, userId))?.makeIterator().next()
            {
                if let _count = _row[0] as? Int64
                {
                    _counts[_item.0] = Int(_count)
                }
                else if let _count = _row[0] as? Int
                {
                    _counts[_item.0] = _count
                }
            }
        }

        return _counts
    }

    // picks a few focus sets so user behaviour looks consistent
    private func pickFocusSetIds(database: Connection, userId: Int, sets: [SetSeedInfo], targetCount: Int) -> Set<Int>
    {
        let _sql =
            """
            SELECT set_id
            FROM set_progress
            WHERE user_id=?
            ORDER BY total_attempts DESC, sessions_count_flashcardReview DESC, sessions_count_quiz DESC
            LIMIT ?;
            """

        var _focusSetIds: Set<Int> = []
        if let _statement = try? database.prepare(_sql, userId, targetCount)
        {
            for _row in _statement
            {
                if let _setId = _row[0] as? Int64
                {
                    _focusSetIds.insert(Int(_setId))
                }
                else if let _setId = _row[0] as? Int
                {
                    _focusSetIds.insert(_setId)
                }
            }
        }

        if _focusSetIds.isEmpty
        {
            let _shuffled = sets.shuffled()
            for _index in 0..<min(targetCount, _shuffled.count)
            {
                _focusSetIds.insert(_shuffled[_index].setId)
            }
        }

        return _focusSetIds
    }

    // picks weaker sets so retries look realistic
    private func pickWeakSetIds(database: Connection, userId: Int, sets: [SetSeedInfo], targetCount: Int) -> Set<Int>
    {
        let _sql =
            """
            SELECT set_id
            FROM set_progress
            WHERE user_id=? AND total_attempts > 0
            ORDER BY (CAST(correct_attempts AS REAL) / CAST(total_attempts AS REAL)) ASC, total_attempts DESC
            LIMIT ?;
            """

        var _weakSetIds: Set<Int> = []
        if let _statement = try? database.prepare(_sql, userId, targetCount)
        {
            for _row in _statement
            {
                if let _setId = _row[0] as? Int64
                {
                    _weakSetIds.insert(Int(_setId))
                }
                else if let _setId = _row[0] as? Int
                {
                    _weakSetIds.insert(_setId)
                }
            }
        }

        if _weakSetIds.isEmpty
        {
            let _shuffled = sets.shuffled()
            for _index in 0..<min(targetCount, _shuffled.count)
            {
                _weakSetIds.insert(_shuffled[_index].setId)
            }
        }

        return _weakSetIds
    }

    // creates daily study targets that look human
    private func buildDailyPlans(startDay: Date, endDay: Date, existingDailyCounts: [String: Int], profile: TemporaryLearnerProfile, baseSkill: Double) -> [TemporaryDailyPlan]
    {
        let _calendar = Calendar.current
        let _totalDays = max(1, _calendar.dateComponents([.day], from: startDay, to: endDay).day ?? 0) + 1
        var _plans: [TemporaryDailyPlan] = []

        for _dayOffset in 0..<_totalDays
        {
            guard let _day = _calendar.date(byAdding: .day, value: _dayOffset, to: startDay)
            else
            {
                continue
            }

            let _dayProgress = Double(_dayOffset) / Double(max(1, _totalDays - 1))
            let _weekWave = sin(Double(_dayOffset) / 3.8) * 0.05

            let _confidenceTrend: Double
            switch profile
            {
            case .averageALevel:
                _confidenceTrend = clamp(0.40 + (_dayProgress * 0.45) + _weekWave, minimum: 0.25, maximum: 0.95)
            }

            let _weekday = _calendar.component(.weekday, from: _day)
            let _isWeekend = (_weekday == 1 || _weekday == 7)

            var _targetSessions = 0
            if _isWeekend
            {
                _targetSessions = Int.random(in: 0...3)
            }
            else
            {
                _targetSessions = Int.random(in: 1...3)
            }

            if _dayProgress > 0.72 && Double.random(in: 0.0...1.0) < 0.45
            {
                _targetSessions += 1
            }

            let _dayKey = dayKey(for: _day)
            let _existingCount = existingDailyCounts[_dayKey] ?? 0
            let _shouldSkip = _existingCount == 0 && Double.random(in: 0.0...1.0) < 0.10

            let _daySkill: Double
            switch profile
            {
            case .averageALevel:
                _daySkill = clamp(baseSkill + (_dayProgress * 0.16) + _weekWave + Double.random(in: -0.05...0.05), minimum: 0.35, maximum: 0.93)
            }

            _plans.append(TemporaryDailyPlan(day: _day, targetSessions: max(0, _targetSessions), shouldSkip: _shouldSkip, daySkill: _daySkill, confidenceTrend: _confidenceTrend))
        }

        return _plans
    }

    // chooses next set using focus and weak-set bias
    private func chooseSetForSession(sets: [SetSeedInfo], focusSetIds: Set<Int>, weakSetIds: Set<Int>, previousSetId: Int?, dayProgress: Double) -> SetSeedInfo?
    {
        if sets.isEmpty
        {
            return nil
        }

        var _candidateSets = sets
        if let _previousSetId = previousSetId
        {
            if _candidateSets.count > 1
            {
                _candidateSets.removeAll
                {
                    _item in
                    return _item.setId == _previousSetId
                }

                if _candidateSets.isEmpty
                {
                    _candidateSets = sets
                }
            }
        }

        var _weakCandidates: [SetSeedInfo] = []
        for _candidate in _candidateSets
        {
            if weakSetIds.contains(_candidate.setId)
            {
                _weakCandidates.append(_candidate)
            }
        }

        var _focusCandidates: [SetSeedInfo] = []
        for _candidate in _candidateSets
        {
            if focusSetIds.contains(_candidate.setId)
            {
                _focusCandidates.append(_candidate)
            }
        }

        if !_weakCandidates.isEmpty && Double.random(in: 0.0...1.0) < (0.30 - (dayProgress * 0.12))
        {
            return _weakCandidates.randomElement()
        }

        if !_focusCandidates.isEmpty && Double.random(in: 0.0...1.0) < 0.63
        {
            return _focusCandidates.randomElement()
        }

        return _candidateSets.randomElement()
    }

    // picks one mode using phase mix and balancing against history
    private func chooseModeForSession(existingModeCounts: [SeedMode: Int], seededModeCounts: [SeedMode: Int], dayProgress: Double) -> SeedMode
    {
        let _targetShares = targetModeShares(dayProgress: dayProgress)

        var _combinedCounts: [SeedMode: Int] = [:]
        let _modes: [SeedMode] = [.flashcardReview, .quiz, .blocks, .memoryLadder, .ticTacToe]
        var _combinedTotal = 0
        for _mode in _modes
        {
            let _existing = existingModeCounts[_mode, default: 0]
            let _seeded = seededModeCounts[_mode, default: 0]
            let _combined = _existing + _seeded
            _combinedCounts[_mode] = _combined
            _combinedTotal += _combined
        }

        if _combinedTotal == 0
        {
            return weightedRandomMode(weights: _targetShares)
        }

        var _weights: [SeedMode: Double] = [:]
        for _mode in _modes
        {
            let _currentShare = Double(_combinedCounts[_mode, default: 0]) / Double(_combinedTotal)
            let _targetShare = _targetShares[_mode, default: 0.0]
            let _difference = _targetShare - _currentShare
            var _weight = _targetShare + max(0.0, _difference * 2.2)
            if _weight < 0.02
            {
                _weight = 0.02
            }
            _weights[_mode] = _weight
        }

        return weightedRandomMode(weights: _weights)
    }

    // returns target shares for early mid and late periods
    private func targetModeShares(dayProgress: Double) -> [SeedMode: Double]
    {
        if dayProgress < 0.34
        {
            return
                [
                    .flashcardReview: 0.40,
                    .quiz: 0.20,
                    .blocks: 0.16,
                    .memoryLadder: 0.14,
                    .ticTacToe: 0.10
                ]
        }

        if dayProgress < 0.67
        {
            return
                [
                    .flashcardReview: 0.30,
                    .quiz: 0.26,
                    .blocks: 0.22,
                    .memoryLadder: 0.14,
                    .ticTacToe: 0.08
                ]
        }

        return
            [
                .flashcardReview: 0.24,
                .quiz: 0.30,
                .blocks: 0.24,
                .memoryLadder: 0.14,
                .ticTacToe: 0.08
            ]
    }

    // samples one mode from a weight map
    private func weightedRandomMode(weights: [SeedMode: Double]) -> SeedMode
    {
        let _modes: [SeedMode] = [.flashcardReview, .quiz, .blocks, .memoryLadder, .ticTacToe]
        var _total = 0.0
        for _mode in _modes
        {
            _total += max(0.0, weights[_mode, default: 0.0])
        }

        if _total <= 0
        {
            return .flashcardReview
        }

        var _roll = Double.random(in: 0.0..._total)
        for _mode in _modes
        {
            let _weight = max(0.0, weights[_mode, default: 0.0])
            _roll -= _weight
            if _roll <= 0
            {
                return _mode
            }
        }

        return .flashcardReview
    }

    // formats a day key used by daily counters
    private func dayKey(for date: Date) -> String
    {
        return _dayKeyFormatter.string(from: date)
    }

    // creates clustered start times for one day
    private func buildSessionStartsForDay(day: Date, count: Int) -> [Date]
    {
        let _calendar = Calendar.current
        let _weekday = _calendar.component(.weekday, from: day)
        let _isWeekend = (_weekday == 1 || _weekday == 7)

        let _startHourRange: ClosedRange<Int>
        if _isWeekend
        {
            _startHourRange = 10...20
        }
        else
        {
            _startHourRange = 16...21
        }

        let _minuteOptions = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55]
        var _components = _calendar.dateComponents([.year, .month, .day], from: day)
        _components.hour = Int.random(in: _startHourRange)
        _components.minute = _minuteOptions.randomElement() ?? 0
        _components.second = Int.random(in: 0...50)

        var _firstStart = _calendar.date(from: _components) ?? day
        let _dayEnd = (_calendar.date(byAdding: .day, value: 1, to: _calendar.startOfDay(for: day)) ?? day).addingTimeInterval(-30.0)
        if _firstStart > _dayEnd
        {
            _firstStart = _dayEnd.addingTimeInterval(-600.0)
        }

        var _starts: [Date] = []
        _starts.append(_firstStart)

        if count <= 1
        {
            return _starts
        }

        var _cursor = _firstStart
        for _ in 1..<count
        {
            let _gap = TimeInterval(Int.random(in: 1800...5400))
            let _nextStart = _cursor.addingTimeInterval(_gap)
            if _nextStart > _dayEnd
            {
                break
            }

            _starts.append(_nextStart)
            _cursor = _nextStart
        }

        return _starts
    }

    // makes one realistic session timespan for one start time
    private func makeSessionTimes(startedAt: Date, mode: SeedMode) -> (startedAt: Date, endedAt: Date)
    {
        let _calendar = Calendar.current
        let _duration: TimeInterval
        switch mode
        {
        case .flashcardReview:
            _duration = TimeInterval(Int.random(in: 240...900))
        case .quiz:
            _duration = TimeInterval(Int.random(in: 180...780))
        case .blocks:
            _duration = TimeInterval(Int.random(in: 300...1200))
        case .memoryLadder:
            _duration = TimeInterval(Int.random(in: 240...900))
        case .ticTacToe:
            _duration = TimeInterval(Int.random(in: 180...660))
        }

        let _dayStart = _calendar.startOfDay(for: startedAt)
        let _nextDayStart = _calendar.date(byAdding: .day, value: 1, to: _dayStart) ?? startedAt.addingTimeInterval(86400.0)
        let _latestEnd = _nextDayStart.addingTimeInterval(-1.0)
        let _rawEnd = startedAt.addingTimeInterval(_duration)
        let _endedAt = min(_rawEnd, _latestEnd)
        return (startedAt: startedAt, endedAt: _endedAt)
    }

    // inserts one flashcard review session and updates sm2
    private func insertFlashcardReviewSession(database: Connection, scheduler: SM2Scheduler, userId: Int, set: SetSeedInfo, startedAt: Date, endedAt: Date, skill: Double, touchedCards: inout [Int: Date]) -> Bool
    {
        let _cardsReviewed = Int.random(in: 8...min(18, max(8, set.cardIds.count * 2)))

        var _correct = 0
        var _difficultySum = 0.0

        for _ in 0..<_cardsReviewed
        {
            guard let _cardId = set.cardIds.randomElement()
            else
            {
                continue
            }

            let _score = randomScore(skill: skill)
            if _score.wasRecalled()
            {
                _correct += 1
            }

            _difficultySum += difficultyValue(for: _score)
            scheduler.updateProgress(database: database, for: _cardId, userId: userId, evaluation: Evaluation(score: _score))
            touchedCards[_cardId] = endedAt
        }

        let _incorrect = _cardsReviewed - _correct
        let _avgDifficulty = _cardsReviewed > 0 ? (_difficultySum / Double(_cardsReviewed)) : 0.0
        let _durationSec = Int(max(1, endedAt.timeIntervalSince(startedAt)))

        return FRSessionDAO.shared.insertSessionWithConnection(database: database, userId: userId, setId: set.setId, startedAtISO: isoString(startedAt), endedAtISO: isoString(endedAt), durationSec: _durationSec, cardsReviewed: _cardsReviewed, correct: _correct, incorrect: _incorrect, avgDifficulty: _avgDifficulty, scheduledTomorrow: Int.random(in: 0...max(0, _cardsReviewed / 3)))
    }

    // inserts one quiz session and updates sm2
    private func insertQuizSession(database: Connection, scheduler: SM2Scheduler, userId: Int, set: SetSeedInfo, startedAt: Date, endedAt: Date, skill: Double, touchedCards: inout [Int: Date]) -> Bool
    {
        let _totalQuestions = Int.random(in: 8...16)
        var _correct = 0
        var _almostAccepted = 0

        for _ in 0..<_totalQuestions
        {
            guard let _cardId = set.cardIds.randomElement()
            else
            {
                continue
            }

            let _score = randomScore(skill: skill)
            if _score.wasRecalled()
            {
                _correct += 1
            }
            else if _score == .nearMiss
            {
                _almostAccepted += 1
            }

            scheduler.updateProgress(database: database, for: _cardId, userId: userId, evaluation: Evaluation(score: _score))
            touchedCards[_cardId] = endedAt
        }

        let _durationSec = Int(max(1, endedAt.timeIntervalSince(startedAt)))
        let _typedAnswers = Int(Double(_totalQuestions) * Double.random(in: 0.25...0.65))

        let _mode: String
        if _typedAnswers == 0
        {
            _mode = "multiple_choice"
        }
        else if _typedAnswers == _totalQuestions
        {
            _mode = "typed"
        }
        else
        {
            _mode = "mixed"
        }

        return QuizSessionDAO.shared.insertSessionWithConnection(database: database, userId: userId, setId: set.setId, startedAtISO: isoString(startedAt), endedAtISO: isoString(endedAt), durationSec: _durationSec, questionsTotal: _totalQuestions, questionsCorrect: _correct, mode: _mode, almostAccepted: _almostAccepted, typedAnswers: _typedAnswers)
    }

    // inserts one blocks session
    private func insertBlocksSession(database: Connection, userId: Int, set: SetSeedInfo, startedAt: Date, endedAt: Date, skill: Double) -> Bool
    {
        let _blocksPlaced = Int(Double.random(in: 24...95) * (0.75 + skill))
        let _linesCleared = Int(Double(_blocksPlaced) * Double.random(in: 0.12...0.35))
        let _questionsTotal = Int.random(in: 6...16)
        let _questionsCorrect = Int(Double(_questionsTotal) * clamp(skill + Double.random(in: -0.12...0.08), minimum: 0.20, maximum: 0.98))
        let _hintsUsed = Int(Double(_blocksPlaced) * Double.random(in: 0.03...0.16))

        var _score = (_blocksPlaced * 12) + (_linesCleared * 140) + (_questionsCorrect * 25) - (_hintsUsed * 35)
        _score += Int.random(in: -250...300)
        if _score < 0
        {
            _score = 0
        }

        let _placementTracker = RecordBlockPlacements()
        for _ in 0..<_blocksPlaced
        {
            let _row = Int.random(in: 0..<10)
            let _col = Int.random(in: 0..<10)
            let _shape = BlockShapeType.allCases.randomElement() ?? .single
            _placementTracker.recordPlacement(row: _row, col: _col, blockType: _shape)
        }

        let _placementData = _placementTracker.PlacementDatatoJSON()

        let _sql =
            """
            INSERT INTO blocks_sessions (user_id, set_id, started_at, ended_at, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, placement_data)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """

        do
        {
            try database.run(_sql, userId, set.setId, isoString(startedAt), isoString(endedAt), _score, _blocksPlaced, _linesCleared, _hintsUsed, _questionsCorrect, _questionsTotal, _placementData)
            return true
        }
        catch
        {
            return false
        }
    }

    // inserts one memory ladder session and rounds
    private func insertMemoryLadderSession(database: Connection, scheduler: SM2Scheduler, userId: Int, set: SetSeedInfo, startedAt: Date, endedAt: Date, skill: Double, touchedCards: inout [Int: Date]) -> Bool
    {
        let _rounds = Int.random(in: 2...6)
        let _levelBase = Int((skill * 8.0).rounded())
        var _highestLevel = max(1, _levelBase + Int.random(in: -1...1))
        if _highestLevel < 1
        {
            _highestLevel = 1
        }

        var _totalScore = 0.0
        var _roundRows: [(Int, Date, Date, Double, Double, Int, Int, String)] = []

        let _sessionDuration = endedAt.timeIntervalSince(startedAt)
        let _roundDuration = max(25.0, _sessionDuration / Double(_rounds))

        for _roundIndex in 0..<_rounds
        {
            let _level = max(1, _highestLevel - (_rounds - _roundIndex - 1))
            let _roundStart = startedAt.addingTimeInterval(Double(_roundIndex) * _roundDuration)
            let _roundEnd = min(endedAt, _roundStart.addingTimeInterval(_roundDuration * Double.random(in: 0.82...1.10)))
            let _cardsAnswered = Int.random(in: 6...14)
            let _accuracy = clamp(skill + Double.random(in: -0.20...0.12), minimum: 0.20, maximum: 0.98)
            let _cardsCorrect = Int(Double(_cardsAnswered) * _accuracy)
            let _averageTime = Double.random(in: 1.1...4.2)

            let _result: String
            if _accuracy >= 0.72
            {
                _result = "advance"
            }
            else if _accuracy >= 0.45
            {
                _result = "hold"
            }
            else
            {
                _result = "drop"
            }

            _totalScore += Double(_cardsCorrect * 11)
            _roundRows.append((_level, _roundStart, _roundEnd, _accuracy, _averageTime, _cardsAnswered, _cardsCorrect, _result))

            for _ in 0..<_cardsAnswered
            {
                guard let _cardId = set.cardIds.randomElement()
                else
                {
                    continue
                }

                let _score = randomScore(skill: _accuracy)
                scheduler.updateProgress(database: database, for: _cardId, userId: userId, evaluation: Evaluation(score: _score))
                touchedCards[_cardId] = _roundEnd
            }
        }

        let _insertSessionSql =
            """
            INSERT INTO ladder_sessions (user_id, set_id, started_at, ended_at, total_rounds, highest_level_reached, total_score)
            VALUES (?, ?, ?, ?, ?, ?, ?);
            """

        do
        {
            try database.run(_insertSessionSql, userId, set.setId, isoString(startedAt), isoString(endedAt), _rounds, _highestLevel, _totalScore)
        }
        catch
        {
            return false
        }

        let _sessionId = database.lastInsertRowid

        let _insertRoundSql =
            """
            INSERT INTO ladder_rounds (session_id, level, started_at, ended_at, accuracy, avg_response_time_seconds, cards_answered, cards_correct, result)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
            """

        for _row in _roundRows
        {
            do
            {
                try database.run(_insertRoundSql, _sessionId, _row.0, isoString(_row.1), isoString(_row.2), _row.3, _row.4, _row.5, _row.6, _row.7)
            }
            catch
            {
                return false
            }
        }

        return true
    }

    // inserts one tic tac toe session and game rows
    private func insertTicTacToeSession(database: Connection, scheduler: SM2Scheduler, userId: Int, set: SetSeedInfo, startedAt: Date, endedAt: Date, skill: Double, touchedCards: inout [Int: Date]) -> Bool
    {
        let _games = Int.random(in: 1...4)
        let _depth = Int.random(in: 2...6)
        let _tau = Double.random(in: 0.15...0.85)

        let _insertSessionSql =
            """
            INSERT INTO ttt_sessions (user_id, set_id, started_at, ended_at, total_games, last_ai_depth, last_ai_tau)
            VALUES (?, ?, ?, ?, ?, ?, ?);
            """

        do
        {
            try database.run(_insertSessionSql, userId, set.setId, isoString(startedAt), isoString(endedAt), _games, _depth, _tau)
        }
        catch
        {
            return false
        }

        let _sessionId = database.lastInsertRowid

        let _insertGameSql =
            """
            INSERT INTO ttt_games (session_id, started_at, ended_at, result, ai_depth, ai_tau, human_accuracy, avg_q_time, moves_total, remediation_count)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """

        let _sessionDuration = endedAt.timeIntervalSince(startedAt)
        let _gameDuration = max(40.0, _sessionDuration / Double(_games))

        for _index in 0..<_games
        {
            let _gameStart = startedAt.addingTimeInterval(Double(_index) * _gameDuration)
            let _gameEnd = min(endedAt, _gameStart.addingTimeInterval(_gameDuration * Double.random(in: 0.75...1.15)))

            let _humanAccuracy = clamp(skill + Double.random(in: -0.22...0.15), minimum: 0.20, maximum: 0.98)
            let _result: String
            let _roll = Double.random(in: 0.0...1.0)
            if _roll < (_humanAccuracy * 0.58)
            {
                _result = "win"
            }
            else if _roll < (_humanAccuracy * 0.58) + 0.22
            {
                _result = "draw"
            }
            else
            {
                _result = "loss"
            }

            let _avgQuestionTime = Double.random(in: 1.1...5.2)
            let _movesTotal = Int.random(in: 6...11)
            let _remediationCount = Int.random(in: 0...max(0, Int((1.0 - _humanAccuracy) * 4.5)))

            do
            {
                try database.run(_insertGameSql, _sessionId, isoString(_gameStart), isoString(_gameEnd), _result, _depth, _tau, _humanAccuracy, _avgQuestionTime, _movesTotal, _remediationCount)
            }
            catch
            {
                return false
            }

            let _questionCount = Int.random(in: 4...10)
            for _ in 0..<_questionCount
            {
                guard let _cardId = set.cardIds.randomElement()
                else
                {
                    continue
                }

                let _score = randomScore(skill: _humanAccuracy)
                scheduler.updateProgress(database: database, for: _cardId, userId: userId, evaluation: Evaluation(score: _score))
                touchedCards[_cardId] = _gameEnd
            }
        }

        return true
    }

    // backdates touched cards so progress reflects seeded timeline
    private func backdateTouchedCardProgress(database: Connection, userId: Int, touchedCards: [Int: Date])
    {
        let _selectSql =
            """
            SELECT id, interval_days
            FROM flashcard_progress
            WHERE user_id=? AND flashcard_id=?
            LIMIT 1;
            """

        let _updateSql =
            """
            UPDATE flashcard_progress
            SET last_reviewed_at=?, next_due_at=?
            WHERE id=?;
            """

        for (_flashcardId, _lastReviewDate) in touchedCards
        {
            var _matchedRowId: Int64? = nil
            var _intervalDays = 1.0

            if let _statement = try? database.prepare(_selectSql, userId, _flashcardId), let _row = _statement.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _matchedRowId = _id
                }

                if let _value = _row[1] as? Double
                {
                    _intervalDays = _value
                }
                else if let _value = _row[1] as? Int64
                {
                    _intervalDays = Double(_value)
                }
                else if let _value = _row[1] as? Int
                {
                    _intervalDays = Double(_value)
                }
            }

            guard let _rowId = _matchedRowId
            else
            {
                continue
            }

            let _nextDueDate = _lastReviewDate.addingTimeInterval(_intervalDays * 86400.0)
            let _lastIso = isoString(_lastReviewDate)
            let _nextIso = isoString(_nextDueDate)
            _ = try? database.run(_updateSql, _lastIso, _nextIso, _rowId)
        }
    }

    // recomputes set progress totals from seeded tables
    private func recomputeSetProgress(database: Connection, userId: Int, sets: [SetSeedInfo])
    {
        let _nowIso = isoString(Date())

        for _set in sets
        {
            let _totals = fetchAttemptTotals(database: database, userId: userId, setId: _set.setId)
            let _dueCount = fetchDueCount(database: database, userId: userId, setId: _set.setId, nowIso: _nowIso)

            let _frMetrics = fetchModeMetrics(database: database, userId: userId, setId: _set.setId, mode: .flashcardReview)
            let _quizMetrics = fetchModeMetrics(database: database, userId: userId, setId: _set.setId, mode: .quiz)
            let _blocksMetrics = fetchModeMetrics(database: database, userId: userId, setId: _set.setId, mode: .blocks)
            let _ladderMetrics = fetchModeMetrics(database: database, userId: userId, setId: _set.setId, mode: .memoryLadder)
            let _tttMetrics = fetchModeMetrics(database: database, userId: userId, setId: _set.setId, mode: .ticTacToe)

            let _lastReviewed = fetchLastReviewedIso(database: database, userId: userId, setId: _set.setId) ?? _nowIso

            let _checkSql =
                """
                SELECT id
                FROM set_progress
                WHERE user_id=? AND set_id=?
                LIMIT 1;
                """

            let _hasRow = (try? database.prepare(_checkSql, userId, _set.setId))?.makeIterator().next() != nil

            if _hasRow
            {
                let _updateSql =
                    """
                    UPDATE set_progress
                    SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?, avg_time_taken_flashcardReview=?, sessions_count_flashcardReview=?, avg_time_taken_quiz=?, sessions_count_quiz=?, avg_time_taken_blocks=?, sessions_count_blocks=?, avg_time_taken_ML=?, sessions_count_ML=?, avg_time_taken_TicTacToe=?, sessions_count_TicTacToe=?
                    WHERE user_id=? AND set_id=?;
                    """

                _ = try? database.run(_updateSql, _lastReviewed, _totals.totalAttempts, _totals.correctAttempts, _totals.averageDifficulty, _dueCount, _frMetrics.averageDuration, _frMetrics.count, _quizMetrics.averageDuration, _quizMetrics.count, _blocksMetrics.averageDuration, _blocksMetrics.count, _ladderMetrics.averageDuration, _ladderMetrics.count, _tttMetrics.averageDuration, _tttMetrics.count, userId, _set.setId)
            }
            else
            {
                let _insertSql =
                    """
                    INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today, avg_time_taken_flashcardReview, sessions_count_flashcardReview, avg_time_taken_quiz, sessions_count_quiz, avg_time_taken_blocks, sessions_count_blocks, avg_time_taken_ML, sessions_count_ML, avg_time_taken_TicTacToe, sessions_count_TicTacToe)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                    """

                _ = try? database.run(_insertSql, userId, _set.setId, _lastReviewed, _totals.totalAttempts, _totals.correctAttempts, _totals.averageDifficulty, _dueCount, _frMetrics.averageDuration, _frMetrics.count, _quizMetrics.averageDuration, _quizMetrics.count, _blocksMetrics.averageDuration, _blocksMetrics.count, _ladderMetrics.averageDuration, _ladderMetrics.count, _tttMetrics.averageDuration, _tttMetrics.count)
            }
        }
    }

    // gets total attempts and average difficulty for set
    private func fetchAttemptTotals(database: Connection, userId: Int, setId: Int) -> (totalAttempts: Int, correctAttempts: Int, averageDifficulty: Double)
    {
        let _sql =
            """
            SELECT SUM(fp.total_attempts), SUM(fp.correct_attempts), AVG(fp.avg_difficulty)
            FROM flashcard_progress fp
            JOIN flashcards f ON f.id = fp.flashcard_id
            WHERE fp.user_id=? AND f.set_id=?;
            """

        guard let _row = (try? database.prepare(_sql, userId, setId))?.makeIterator().next()
        else
        {
            return (0, 0, 0.0)
        }

        var _total = 0
        if let _value = _row[0] as? Int64
        {
            _total = Int(_value)
        }
        else if let _value = _row[0] as? Int
        {
            _total = _value
        }

        var _correct = 0
        if let _value = _row[1] as? Int64
        {
            _correct = Int(_value)
        }
        else if let _value = _row[1] as? Int
        {
            _correct = _value
        }

        var _difficulty = 0.0
        if let _value = _row[2] as? Double
        {
            _difficulty = _value
        }
        else if let _value = _row[2] as? Int64
        {
            _difficulty = Double(_value)
        }

        return (_total, _correct, _difficulty)
    }

    // gets cards due now for set
    private func fetchDueCount(database: Connection, userId: Int, setId: Int, nowIso: String) -> Int
    {
        let _sql =
            """
            SELECT COUNT(1)
            FROM flashcards f
            LEFT JOIN flashcard_progress fp ON fp.flashcard_id = f.id AND fp.user_id = ?
            WHERE f.set_id = ? AND (fp.next_due_at IS NULL OR fp.next_due_at <= ?);
            """

        if let _row = (try? database.prepare(_sql, userId, setId, nowIso))?.makeIterator().next()
        {
            if let _value = _row[0] as? Int64
            {
                return Int(_value)
            }

            if let _value = _row[0] as? Int
            {
                return _value
            }
        }

        return 0
    }

    // gets mode averages and counts for set
    private func fetchModeMetrics(database: Connection, userId: Int, setId: Int, mode: SeedMode) -> (averageDuration: Double, count: Int)
    {
        let _sql: String

        switch mode
        {
        case .flashcardReview:
            _sql =
                """
                SELECT AVG(duration_sec), COUNT(1)
                FROM flashcard_review_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """
        case .quiz:
            _sql =
                """
                SELECT AVG(duration_sec), COUNT(1)
                FROM quiz_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """
        case .blocks:
            _sql =
                """
                SELECT AVG((julianday(ended_at) - julianday(started_at)) * 86400.0), COUNT(1)
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """
        case .memoryLadder:
            _sql =
                """
                SELECT AVG((julianday(ended_at) - julianday(started_at)) * 86400.0), COUNT(1)
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """
        case .ticTacToe:
            _sql =
                """
                SELECT AVG((julianday(ended_at) - julianday(started_at)) * 86400.0), COUNT(1)
                FROM ttt_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """
        }

        guard let _row = (try? database.prepare(_sql, userId, setId))?.makeIterator().next()
        else
        {
            return (0.0, 0)
        }

        var _average = 0.0
        if let _value = _row[0] as? Double
        {
            _average = _value
        }
        else if let _value = _row[0] as? Int64
        {
            _average = Double(_value)
        }

        var _count = 0
        if let _value = _row[1] as? Int64
        {
            _count = Int(_value)
        }
        else if let _value = _row[1] as? Int
        {
            _count = _value
        }

        return (_average, _count)
    }

    // gets latest review date for set across all mode tables
    private func fetchLastReviewedIso(database: Connection, userId: Int, setId: Int) -> String?
    {
        var _latestDate: Date? = nil

        let _queries = [
            "SELECT MAX(fp.last_reviewed_at) FROM flashcard_progress fp JOIN flashcards f ON f.id = fp.flashcard_id WHERE fp.user_id=? AND f.set_id=?;",
            "SELECT MAX(ended_at) FROM flashcard_review_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;",
            "SELECT MAX(ended_at) FROM quiz_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;",
            "SELECT MAX(ended_at) FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;",
            "SELECT MAX(ended_at) FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;",
            "SELECT MAX(ended_at) FROM ttt_sessions WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;"
        ]

        for _query in _queries
        {
            if let _row = (try? database.prepare(_query, userId, setId))?.makeIterator().next(), let _text = _row[0] as? String, let _date = parseIsoString(_text)
            {
                if let _currentLatest = _latestDate
                {
                    if _date > _currentLatest
                    {
                        _latestDate = _date
                    }
                }
                else
                {
                    _latestDate = _date
                }
            }
        }

        guard let _latestDate = _latestDate
        else
        {
            return nil
        }

        return isoString(_latestDate)
    }

    // randomises score based on day skill
    private func randomScore(skill: Double) -> Score
    {
        let _roll = Double.random(in: 0.0...1.0)
        if _roll < skill * 0.24
        {
            return .perfect
        }

        if _roll < skill * 0.68
        {
            return .good
        }

        if _roll < skill * 0.86
        {
            return .hard
        }

        if _roll < skill * 0.95
        {
            return .nearMiss
        }

        return .blackout
    }

    // maps score into numeric difficulty used by fr session rows
    private func difficultyValue(for score: Score) -> Double
    {
        switch score
        {
        case .perfect:
            return 5.0
        case .good:
            return 4.0
        case .hard:
            return 3.0
        case .nearMiss:
            return 2.0
        case .blackout:
            return 1.0
        }
    }

    // returns random date within configured day window
    private func randomDateInPast(daysBack: Int) -> Date
    {
        let _maxSeconds = max(1, daysBack * 86400)
        let _offset = TimeInterval(Int.random(in: 0..._maxSeconds))
        return Date().addingTimeInterval(-_offset)
    }

    // returns random date between two date values
    private func randomDateBetween(start: Date, end: Date) -> Date
    {
        let _start = min(start, end)
        let _end = max(start, end)
        let _window = _end.timeIntervalSince(_start)
        if _window <= 1.0
        {
            return _end
        }

        let _offset = Double.random(in: 0.0..._window)
        return _start.addingTimeInterval(_offset)
    }

    // keeps value inside selected range
    private func clamp(_ value: Double, minimum: Double, maximum: Double) -> Double
    {
        if value < minimum
        {
            return minimum
        }

        if value > maximum
        {
            return maximum
        }

        return value
    }

    // formats timestamps in shared iso format
    private func isoString(_ date: Date) -> String
    {
        return _isoFormatter.string(from: date)
    }

    // parses iso text from database
    private func parseIsoString(_ text: String) -> Date?
    {
        if let _date = _isoFormatter.date(from: text)
        {
            return _date
        }

        let _primaryFormatter = DateFormatter()
        _primaryFormatter.locale = Locale(identifier: "en_US_POSIX")
        _primaryFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        _primaryFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        if let _date = _primaryFormatter.date(from: text)
        {
            return _date
        }

        let _fallbackFormatter = ISO8601DateFormatter()
        return _fallbackFormatter.date(from: text)
    }
}
