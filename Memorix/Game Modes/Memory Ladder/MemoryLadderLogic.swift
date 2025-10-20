import Foundation
import SwiftUI
import SQLite3

fileprivate let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension MemoryLadder
{

    // loads and sets up all game data needed for a memory ladder round
    func loadGameData()
    {
        isLoading = true

        guard let _username = UserSession.currentUsername
        else
        {
            isLoading = false
            return
        }

        guard let _root = UserSession.getCurrentUserRoot()
        else
        {
            isLoading = false
            return
        }

        guard let _setUrl = AllDecksActions.findSetFileURL(
            named: set.name,
            under: _root
        )
        else
        {
            isLoading = false
            return
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            let _cards = MarkupParser.loadFlashcardsFromJSON(
                fileURL: _setUrl
            )

            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }

            var _db: OpaquePointer?
            guard sqlite3_open(
                DatabaseManager.databaseURL.path,
                &_db
            ) == SQLITE_OK
            else
            {
                return
            }

            defer
            {
                if let _db
                {
                    sqlite3_close(_db)
                }
            }

            _ = sqlite3_exec(
                _db,
                "PRAGMA foreign_keys = ON;",
                nil,
                nil,
                nil
            )

            if let _userId = dbUserId(
                for: _username,
                db: _db
            )
            {
                var _setId: Int64 = 0
                var _stmt: OpaquePointer?
                let _setSql =
                    "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"

                if sqlite3_prepare_v2(
                    _db,
                    _setSql,
                    -1,
                    &_stmt,
                    nil
                ) == SQLITE_OK
                {
                    sqlite3_bind_int64(
                        _stmt,
                        1,
                        sqlite3_int64(_userId)
                    )
                    sqlite3_bind_text(
                        _stmt,
                        2,
                        (_setUrl.path as NSString).utf8String,
                        -1,
                        sqliteTransient
                    )
                    if sqlite3_step(_stmt) == SQLITE_ROW
                    {
                        _setId = sqlite3_column_int64(_stmt, 0)
                    }
                    sqlite3_finalize(_stmt)
                }

                if _setId != 0
                {
                    GameSessionTracker.shared.startSession(
                        userId: _userId,
                        setId: Int(_setId),
                        mode: .memoryLadder
                    )

                    DispatchQueue.main.async
                    {
                        self.sessionStarted = true
                        self.sessionUserId = _userId
                        self.sessionSetId = Int(_setId)
                        self.sessionEnded = false

                        // Session will be created/updated by persistRoundTransactionally() on first round
                    }
                }
            }

            DispatchQueue.main.async
            {
                self.availableCards = _cards
                self.allAvailableCards = _cards
                self.isLoading = false
            }
        }
    }

    // marks start of a memory ladder game
    func startGame()
    {
        gameStarted = true
        generateNewBatch()
    }

    // starts a new batch of cards for a round
    func generateNewBatch()
    {
        let _level = currentLevelData
        let _requestedBatchSize = min(
            _level.batchSize,
            availableCards.count
        )

        if let _userId = sessionUserId,
           let _setId = sessionSetId
        {
            sm2Snapshots = prefetchSm2(
                for: _userId,
                setId: _setId
            )
        }

        totalMsBudget = Double(_requestedBatchSize) *
            _level.timeLimit * 1000

        let (_selectedCards, _) = scoreAndSelectCardsWithFallback(
            requestedCount: _requestedBatchSize
        )

        // Deduplicate cards by flashcard ID to prevent duplicate cards in batch
        var _seenIds = Set<Int>()
        let _uniqueCards = _selectedCards.filter { card in
            guard let id = card.flashcardId else { return true }
            if _seenIds.contains(id) {
                return false
            }
            _seenIds.insert(id)
            return true
        }

        effectiveBatchSize = _uniqueCards.count

        currentBatch = _uniqueCards.map
        {
            LadderCard(
                flashcard: $0.flashcard,
                difficulty: _level.difficulty,
                flashcardId: $0.flashcardId
            )
        }

        orderedBatch = createOptimalSequence(
            from: currentBatch
        )

        // Final assertion to catch any remaining duplicates
        let _ids = orderedBatch.compactMap { $0.flashcardId }
        let _uniqueIds = Set(_ids)
        if _ids.count != _uniqueIds.count
        {
            print("ASSERT FAIL: Duplicate card IDs found in orderedBatch. IDs: \(_ids)")
        }

        currentCardIndex = 0
        showingFront = true
        userAnswer = ""
        roundAborted = false

        activateCurrentCard()

        #if DEBUG_MEMORY_LADDER
        if let _data = collectDeveloperData()
        {
            DispatchQueue.main.async
            {
                self.developerData = _data
            }
        }
        #endif
    }

    // activates timer for the currently displayed card
    private func activateCurrentCard()
    {
        timeRemaining = currentLevelData.timeLimit
        currentCardStartTime = Date()
        startTimer()
        generateAnswerOptions()
    }
    
    // generates 4 answer options for the current card (Quiz-style)
    private func generateAnswerOptions()
    {
        guard let currentCard = currentCard else { return }
        
        let correctAnswer = currentCard.flashcard.definition
        
        // Get all available definitions as wrong answers
        var wrongAnswers = allAvailableCards
            .map { $0.definition }
            .filter { $0 != correctAnswer }
        
        wrongAnswers.shuffle()
        
        // Create four options: 3 wrong + 1 correct
        var fourOptions = Array(wrongAnswers.prefix(3))
        fourOptions.append(correctAnswer)
        fourOptions.shuffle()
        
        answerOptions = fourOptions
        selectedAnswerIndex = nil
        isAnswerCorrect = nil
    }

    // starts the countdown timer for user input on the current card
    func startTimer()
    {
        timer?.invalidate()
        isTimerRunning = false

        timer = Timer.scheduledTimer(
            withTimeInterval: 0.1,
            repeats: true
        )
        { _ in
            if self.timeRemaining > 0
            {
                self.timeRemaining = max(0, self.timeRemaining - 0.1)
            }
            else
            {
                guard let _currentCard = self.currentCard,
                _currentCard.isCorrect == nil
                else
                {
                    return
                }
                self.submitAnswer(isCorrect: false)
            }
        }

        isTimerRunning = true
    }

    // resumes the countdown timer after a pause without resetting remaining time
    func resumeTimer()
    {
        timer?.invalidate()
        isTimerRunning = false

        timer = Timer.scheduledTimer(
            withTimeInterval: 0.1,
            repeats: true
        )
        { _ in
            if self.timeRemaining > 0
            {
                self.timeRemaining = max(0, self.timeRemaining - 0.1)
            }
            else
            {
                guard let _currentCard = self.currentCard,
                _currentCard.isCorrect == nil
                else
                {
                    return
                }
                self.submitAnswer(isCorrect: false)
            }
        }

        isTimerRunning = true
    }

    // called when the app goes to background, this pauses the timer
    func handleBackground()
    {
        if isTimerRunning
        {
            timer?.invalidate()
            isTimerRunning = false
            pauseTimestamp = Date()
            isBackgrounded = true
        }
    }

    // called when the app returns to foreground, resumes timer
    func handleForeground()
    {
        if isBackgrounded
        {
            if let _pauseTime = pauseTimestamp
            {
                let _pauseDuration = Date().timeIntervalSince(_pauseTime)
                currentCardStartTime = currentCardStartTime?.addingTimeInterval(_pauseDuration)
            }

            resumeTimer()
            isBackgrounded = false
            pauseTimestamp = nil
        }
    }

    // processes answer input from user and moves to next card or ends round
    func submitAnswer(isCorrect: Bool? = nil)
    {
        guard let _card = currentCard
        else
        {
            return
        }

        guard _card.isCorrect == nil
        else
        {
            return
        }

        timer?.invalidate()
        isTimerRunning = false

        let _responseTime =
            currentCardStartTime != nil
            ? Date().timeIntervalSince(currentCardStartTime!)
            : 0.0

        let _correct =
            isCorrect ??
            (
                userAnswer.lowercased().trimmingCharacters(
                    in: .whitespacesAndNewlines
                ) ==
                _card.flashcard.definition.lowercased().trimmingCharacters(
                    in: .whitespacesAndNewlines
                )
            )

        let _budgetMs = Int(currentLevelData.timeLimit * 1000)
        let _elapsedMs = Int(_responseTime * 1000)
        let _quality = sm2Quality(
            correct: _correct,
            elapsedMs: _elapsedMs,
            budgetMs: _budgetMs
        )

        var _currentCard = orderedBatch[currentCardIndex]

        // Calculate time-adjusted difficulty based on SM2 quality score
        let _adjustedDifficulty = calculateTimeAdjustedDifficulty(
            sm2Quality: _quality,
            responseTime: _responseTime,
            timeLimit: currentLevelData.timeLimit
        )
        
        // Debug logging for time adjustment
        print("[MemoryLadder] Time adjustment: sm2Quality=\(_quality), " +
              "time=\(String(format: "%.1f", _responseTime))s/\(String(format: "%.1f", currentLevelData.timeLimit))s, " +
              "adjusted=\(String(format: "%.1f", _adjustedDifficulty))")
        _currentCard.isCorrect = _correct
        _currentCard.responseTime = _responseTime
        _currentCard.sm2Quality = _quality
        _currentCard.difficulty = _adjustedDifficulty
        orderedBatch[currentCardIndex] = _currentCard

        if !_correct
        {
            handleRehabilitation(for: _card)
        }

        updateRoundScore()

        if currentCardIndex < orderedBatch.count - 1
        {
            currentCardIndex += 1
            showingFront = true
            userAnswer = ""
            activateCurrentCard()
        }
        else
        {
            endRound()
        }
    }
    
    // handles multiple choice answer selection (Quiz-style)
    func selectAnswerOption(index: Int)
    {
        guard selectedAnswerIndex == nil else { return }
        
        selectedAnswerIndex = index
        
        guard let currentCard = currentCard else { return }
        
        let chosenAnswer = answerOptions[index]
        let isCorrect = chosenAnswer == currentCard.flashcard.definition
        
        isAnswerCorrect = isCorrect
        
        // Auto-advance after 0.3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.submitAnswer(isCorrect: isCorrect)
        }
    }

    // updates the numeric score for the current batch/round
    func updateRoundScore()
    {
        let _correctCount = orderedBatch.filter
        {
            $0.isCorrect == true
        }.count

        let _totalCount = orderedBatch.count

        roundScore = _totalCount > 0
            ? Double(_correctCount) / Double(_totalCount)
            : 0
    }

    // finalises a round and processes promotion/demotion logic
    func endRound()
    {
        let _summary = calculateRoundSummary()
        roundSummary = _summary
        roundResult = _summary.result
        let _levelUsed = currentLevel

        #if DEBUG_MEMORY_LADDER
        if let _data = collectDeveloperData()
        {
            DispatchQueue.main.async
            {
                self.developerData = _data
            }
        }
        #endif

        switch roundResult
        {
            case .promote:
                if currentLevel < LadderLevel.levels.count
                {
                    currentLevel += 1
                }
            case .demote:
                if currentLevel > 1
                {
                    currentLevel -= 1
                }
            default: break
        }

        #if DEBUG
        verifyRoundIntegrity()
        #endif

        persistRoundTransactionally(
            summary: _summary,
            levelUsed: _levelUsed
        )
    }

    // persists all round data in a single atomic database transaction
    func persistRoundTransactionally(summary: RoundSummary, levelUsed: Int)
    {
        // Guard against duplicate persistence
        guard !hasPersistedThisRound else
        {
            return
        }
        
        guard let _userId = sessionUserId,
              let _setId = sessionSetId
        else
        {
            DispatchQueue.main.async
            {
                self.saveErrorMessage = "Missing user or set ID"
                self.showSaveError = true
                self.hasPersistedThisRound = false
            }
            return
        }

        DatabaseManager.databaseQueue.async
        {
            let _result = LadderSessionDao.shared.persistRoundTransactionally(
                userId: _userId,
                setId: _setId,
                level: levelUsed,
                summary: summary,
                cards: self.orderedBatch
            )

            DispatchQueue.main.async
            {
                switch _result
                {
                    case .success(let _ids):
                        let (_sessionId, _roundId) = _ids
                        self.currentSessionId = _sessionId
                        self.currentRoundId = _roundId
                        self.hasPersistedThisRound = true
                        self.showResults = true
                    case .failure(let _error):
                        self.saveErrorMessage = _error.message
                        self.showSaveError = true
                        self.hasPersistedThisRound = false
                        self.showResults = false
                }
            }
        }
    }

    #if DEBUG
    // checks consistency and data integrity of round results for debugging
    private func verifyRoundIntegrity()
    {
        guard let _summary = roundSummary
        else
        {
            print("ASSERT FAIL: No round summary available for verification")
            return
        }

        let _answered = orderedBatch.filter
        {
            $0.isCorrect != nil
        }
        let _expected = orderedBatch.count
        if _answered.count != _expected
        {
            print("ASSERT FAIL: Expected \(_expected) answered cards, got \(_answered.count)")
        }

        let _ids = orderedBatch.compactMap { $0.flashcardId }
        let _uniqueIds = Set(_ids)
        if _ids.count != _uniqueIds.count
        {
            print("ASSERT FAIL: Duplicate card IDs found in batch. IDs: \(_ids)")
        }

        let _unanswered = orderedBatch.filter
        {
            $0.isCorrect == nil
        }
        if !_unanswered.isEmpty
        {
            print("ASSERT FAIL: \(_unanswered.count) cards remain unanswered")
        }

        let _expectedResult: RoundResult

        if _summary.accuracy >= 0.85 && _summary.compositeScore >= 0.75
        {
            _expectedResult = .promote
        }
        else if _summary.accuracy <= 0.6
        {
            _expectedResult = .demote
        }
        else
        {
            _expectedResult = .hold
        }

        if roundResult != _expectedResult
        {
            print("ASSERT FAIL: Promotion decision mismatch. Expected: \(_expectedResult), Got: \(String(describing: roundResult))")
        }
    }
    #endif

    struct Sm2Snapshot
    {
        let nextDueAt: Double
        let intervalDays: Double
        let easeFactor: Double
        let lastReviewed: Double
    }

    // loads and returns SM-2 progress data for a user and flashcard set
    private func prefetchSm2(for userId: Int, setId: Int) -> [Int: Sm2Snapshot]
    {
        var _snapshots: [Int: Sm2Snapshot] = [:]

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return _snapshots
        }

        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return _snapshots
        }

        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }

        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var _stmt: OpaquePointer?
        let _sql = """
            SELECT f.id, f.term, f.definition, s.next_due_at, s.interval_days, s.ease_factor, s.last_reviewed_at
            FROM flashcards f
            LEFT JOIN flashcard_progress s ON f.id = s.flashcard_id AND s.user_id = ?
            WHERE f.set_id = ?
            """

        guard sqlite3_prepare_v2(
            _db,
            _sql,
            -1,
            &_stmt,
            nil
        ) == SQLITE_OK
        else
        {
            return _snapshots
        }

        sqlite3_bind_int64(
            _stmt,
            1,
            sqlite3_int64(userId)
        )
        sqlite3_bind_int64(
            _stmt,
            2,
            sqlite3_int64(setId)
        )

        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _flashcardId = Int(sqlite3_column_int64(_stmt, 0))
            let _termText = sqlite3_column_text(_stmt, 1)
            let _definitionText = sqlite3_column_text(_stmt, 2)
            let _nextDueAtText = sqlite3_column_text(_stmt, 3)
            let _nextDueAt =
                _nextDueAtText != nil
                ? ISO8601DateFormatter().date(
                    from: String(cString: _nextDueAtText!)
                )?.timeIntervalSince1970 ?? 0
                : 0

            let _intervalDays = sqlite3_column_double(_stmt, 4)
            let _easeFactor = sqlite3_column_double(_stmt, 5)
            let _lastReviewedText = sqlite3_column_text(_stmt, 6)
            let _lastReviewed =
                _lastReviewedText != nil
                ? ISO8601DateFormatter().date(
                    from: String(cString: _lastReviewedText!)
                )?.timeIntervalSince1970 ?? 0
                : 0

            // Populate flashcard ID cache
            if let _term = _termText, let _definition = _definitionText
            {
                let _termStr = String(cString: _term)
                let _definitionStr = String(cString: _definition)
                let _cacheKey = "\(_termStr)|\(_definitionStr)"
                flashcardIds[_cacheKey] = _flashcardId
            }

            _snapshots[_flashcardId] = Sm2Snapshot(
                nextDueAt: _nextDueAt,
                intervalDays: _intervalDays,
                easeFactor: _easeFactor,
                lastReviewed: _lastReviewed
            )
        }
        sqlite3_finalize(_stmt)
        return _snapshots
    }

    // maps SM-2 quality value from int to evaluation for scheduling
    private func evaluationFromQuality(_ q: Int) -> Evaluation
    {
        switch q
        {
        case 5: return Evaluation(score: .perfect)
        case 4: return Evaluation(score: .good)
        case 3: return Evaluation(score: .hard)
        case 2: return Evaluation(score: .nearMiss)
        default: return Evaluation(score: .blackout)
        }
    }

    // aborts a round, optionally persisting results if any progress was made
    func abortRound()
    {
        guard gameStarted,
              !gameEnded,
              !roundAborted,
              !hasPersistedThisRound  // Don't abort if already persisted successfully
        else
        {
            return
        }

        roundAborted = true
        timer?.invalidate()

        let _answered = orderedBatch.filter
        {
            $0.isCorrect != nil && $0.flashcardId != nil
        }
        let _cardsAnswered = _answered.count

        guard let _userId = sessionUserId,
              let _setId = sessionSetId,
              _cardsAnswered > 0
        else
        {
            return
        }

        DatabaseManager.databaseQueue.async
        {
            let _result = LadderSessionDao.shared.persistAbortedRound(
                userId: _userId,
                setId: _setId,
                level: self.currentLevel,
                cardsAnswered: _cardsAnswered,
                answeredCards: _answered
            )

            switch _result
            {
            case .success(_): break
            case .failure(_):
                break
            }
        }
    }

    #if DEBUG_MEMORY_LADDER
    // creates developer overlay metrics for this round with scoring/statistics details
    func collectDeveloperData() -> DeveloperOverlayData?
    {
        guard !orderedBatch.isEmpty
        else
        {
            return nil
        }

        let _cardInfo = orderedBatch.enumerated().map
        { (_index, _card) in
            let _flashcardId = _card.flashcardId  // Use cached flashcardId instead of querying DB
            let _predicted = predictedP(for: _card.flashcard)
            let _urgency = calculateUrgency(for: _card.flashcard, id: _flashcardId)
            let _gap = calculateGapToTarget(for: _card.flashcard, id: _flashcardId)
            let _stability = calculateStability(for: _card.flashcard, id: _flashcardId)
            let _novelty = calculateNovelty(for: _card.flashcard, id: _flashcardId)
            let _totalScore = calculateCardScore(for: _card.flashcard, id: _flashcardId).score

            return DeveloperOverlayData.CardDebugInfo(
                term: _card.flashcard.term,
                definition: _card.flashcard.definition,
                predictedP: _predicted,
                urgency: _urgency,
                gap: _gap,
                stability: _stability,
                novelty: _novelty,
                totalScore: _totalScore,
                orderInRound: _index + 1,
                difficulty: _card.difficulty
            )
        }

        let _scoringWeights = DeveloperOverlayData.ScoringWeights(
            urgency: scoringWeights.urgency,
            gap: scoringWeights.gap,
            stability: scoringWeights.stability,
            novelty: scoringWeights.novelty
        )

        let _promotionWeights = DeveloperOverlayData.PromotionWeights(
            accuracy: promotionWeights.accuracy,
            timing: promotionWeights.timing,
            consistency: promotionWeights.consistency
        )

        var _roundMetrics: DeveloperOverlayData.RoundMetrics? = nil
        if let _summary = roundSummary
        {
            _roundMetrics = DeveloperOverlayData.RoundMetrics(
                accuracy: _summary.accuracy,
                averageResponseTime: _summary.averageResponseTime,
                stdResponseTime: _summary.stdResponseTime,
                compositeScore: _summary.compositeScore,
                result: String(describing: _summary.result),
                cardsAnswered: _summary.cardsAnswered,
                cardsCorrect: _summary.cardsCorrect,
                timeBudget: _summary.timeBudget,
                promotionThreshold: 0.75,
                demotionThreshold: 0.6
            )
        }

        return DeveloperOverlayData(
            roundNumber: currentLevel,
            level: currentLevel,
            userTheta: userTheta,
            targetProbability: targetProbability,
            scoringWeights: _scoringWeights,
            promotionWeights: _promotionWeights,
            selectedCards: _cardInfo,
            roundMetrics: _roundMetrics,
            timestamp: ISO8601DateFormatter().string(from: Date())
        )
    }

    // outputs developer overlay data as a JSON string
    func exportDeveloperDataAsJson() -> String?
    {
        guard let _data = collectDeveloperData()
        else
        {
            return nil
        }

        do
        {
            let _encoder = JSONEncoder()
            _encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let _jsonData = try _encoder.encode(_data)
            return String(data: _jsonData, encoding: .utf8)
        }
        catch
        {
            return nil
        }
    }
    #endif

    // fully ends a session/game and ensures all state is cleanly exited
    func endGame()
    {
        gameEnded = true
        timer?.invalidate()
        endSession()
    }

    // resets all round/game state back to start
    func resetGame()
    {
        currentLevel = 1
        currentBatch = []
        orderedBatch = []
        currentCardIndex = 0
        showingFront = true
        timeRemaining = 0
        gameStarted = false
        gameEnded = false
        userAnswer = ""
        showAnswer = false
        isCorrect = false
        roundScore = 0
        showRoundResult = false
        roundResult = .hold
        roundSummary = nil
        totalMsBudget = 0
        effectiveBatchSize = 0
        isBackgrounded = false
        roundAborted = false
        timer?.invalidate()
    }

    // ends the memory ladder session and updates session/end in db
    func endSession()
    {
        if sessionStarted && !sessionEnded
        {
            GameSessionTracker.shared.endSession(
                userId: sessionUserId ?? 0,
                setId: sessionSetId ?? 0,
                mode: .memoryLadder
            )
            sessionEnded = true
        }

        if let _uid = sessionUserId,
           let _sid = sessionSetId
        {
            _ = LadderSessionDao.shared.endActiveSession(
                userId: _uid,
                setId: _sid
            )
        }
    }

    // resets all state and loads new set/session data for a deck
    func startSession(for set: FlashcardSet)
    {
        resetGame()
        loadGameData()
    }

    // predicts probability of user success on a card using Rasch
    func predictedP(theta: Double, d: Double) -> Double
    {
        let _raw = 1.0 / (1.0 + exp(-(theta - d)))
        return max(0.05, min(0.95, _raw))
    }

    // predicts probability of user success for a flashcard using cached value or 0
    func predictedP(for flashcard: Flashcard) -> Double
    {
        guard let _flashcardId = getCachedFlashcardId(for: flashcard)
        else
        {
            return predictedP(theta: userTheta, d: 0)
        }

        let _difficulty = cardDifficulty[_flashcardId] ?? 0
        return predictedP(theta: userTheta, d: _difficulty)
    }

    // gets the flashcard id from cache for the given card (no DB query)
    private func getCachedFlashcardId(for flashcard: Flashcard) -> Int?
    {
        let _cacheKey = "\(flashcard.term)|\(flashcard.definition)"
        return flashcardIds[_cacheKey]
    }

    // gets the flashcard id from the db for the given card in this set if it exists
    private func getFlashcardId(for flashcard: Flashcard) -> Int?
    {
        guard let _ = sessionUserId,
              let _setId = sessionSetId
        else
        {
            return nil
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return nil
        }

        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return nil
        }

        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }

        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var _stmt: OpaquePointer?
        let _findSql = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        guard sqlite3_prepare_v2(_db, _findSql, -1, &_stmt, nil) == SQLITE_OK
        else
        {
            return nil
        }

        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_setId))
        sqlite3_bind_text(_stmt, 2, (flashcard.term as NSString).utf8String, -1, sqliteTransient)
        sqlite3_bind_text(_stmt, 3, (flashcard.definition as NSString).utf8String, -1, sqliteTransient)

        var _flashcardId: Int? = nil
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            _flashcardId = Int(sqlite3_column_int64(_stmt, 0))
        }
        sqlite3_finalize(_stmt)
        return _flashcardId
    }

    private struct ScoredCard
    {
        let flashcard: Flashcard
        let score: Double
        let urgency: Double
        let gap: Double
        let stability: Double
        let novelty: Double
        let flashcardId: Int?
    }

    // scores each available card and picks those best fit for the round
    private func scoreAndSelectCardsWithFallback(requestedCount: Int) -> ([ScoredCard], Int)
    {
        var _scoredCards: [ScoredCard] = []
        for _flashcard in availableCards
        {
            let _flashcardId = getCachedFlashcardId(for: _flashcard)
            let _score = calculateCardScore(for: _flashcard, id: _flashcardId)
            _scoredCards.append(_score)
        }

        _scoredCards.sort { $0.score > $1.score }

        var _selected = Array(_scoredCards.prefix(requestedCount))
        var _effectiveCount = _selected.count

        if _selected.count < requestedCount
        {
            let _gapTolerances: [Double] = [0.1, 0.2, 0.3, 0.5, 1.0]
            for _tol in _gapTolerances
            {
                let _qualified = _scoredCards.filter
                {
                    let _p = predictedP(for: $0.flashcard)
                    let _gap = abs(_p - targetProbability)
                    return _gap <= _tol
                }
                if _qualified.count >= requestedCount
                {
                    _selected = Array(_qualified.prefix(requestedCount))
                    _effectiveCount = _selected.count
                    break
                }
            }
        }

        let _estimatedMs = Double(_selected.count) * currentLevelData.timeLimit * 1000
        if _estimatedMs > totalMsBudget
        {
            let _max = Int(totalMsBudget / (currentLevelData.timeLimit * 1000))
            if _max < _selected.count
            {
                _selected = Array(_selected.prefix(_max))
                _effectiveCount = _selected.count
            }
        }
        return (_selected, _effectiveCount)
    }

    // calculates a composite score for the flashcard based on learning priorities
    private func calculateCardScore(for flashcard: Flashcard, id: Int?) -> ScoredCard
    {
        let _urgency = calculateUrgency(for: flashcard, id: id)
        let _gap = calculateGapToTarget(for: flashcard, id: id)
        let _stability = calculateStability(for: flashcard, id: id)
        let _novelty = calculateNovelty(for: flashcard, id: id)

        let _score =
            scoringWeights.urgency * _urgency
            - scoringWeights.gap * _gap
            - scoringWeights.stability * _stability
            + scoringWeights.novelty * _novelty

        return ScoredCard(
            flashcard: flashcard,
            score: _score,
            urgency: _urgency,
            gap: _gap,
            stability: _stability,
            novelty: _novelty,
            flashcardId: id
        )
    }

    // returns card urgency based on when it should next be reviewed (SM2)
    private func calculateUrgency(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id,
              let _snapshot = sm2Snapshots[_id]
        else
        {
            return 0.5
        }

        let _now: Double = Date().timeIntervalSince1970
        let _due: Double = _snapshot.nextDueAt
        let _interval: Double = Double(_snapshot.intervalDays)

        if _due <= _now
        {
            let _over = (_now - _due) / (24.0 * 3600.0)
            return min(1.0, 0.5 + (_over / 7))
        }
        else
        {
            let _days = (_due - _now) / (24.0 * 3600.0)
            return max(0.0, 0.5 - (_days / _interval))
        }
    }

    // returns target gap from predicted probability to desired target
    private func calculateGapToTarget(for flashcard: Flashcard, id: Int?) -> Double
    {
        let _pred = predictedP(for: flashcard)
        return abs(_pred - targetProbability)
    }

    // returns a value representing retention stability for this card
    private func calculateStability(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id,
              let _snapshot = sm2Snapshots[_id]
        else
        {
            return 0
        }
        let _interval = _snapshot.intervalDays
        return min(1.0, _interval / 365.0)
    }

    // computes novelty (how long since last shown) for a card
    private func calculateNovelty(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id,
              let _snapshot = sm2Snapshots[_id]
        else
        {
            return 1.0
        }
        let _last = _snapshot.lastReviewed
        let _now = Date().timeIntervalSince1970
        let _days = (_now - _last) / (24 * 3600)
        return min(1.0, _days / 7.0)
    }

    // creates a round order for cards to optimise recall and difficulty throughout
    private func createOptimalSequence(from cards: [LadderCard]) -> [LadderCard]
    {
        guard !cards.isEmpty
        else
        {
            return []
        }

        let _total = cards.count
        let _firstCount = max(1, _total / 3)
        let _midCount = max(1, (_total - _firstCount) / 2)
        let _finalCount = _total - _firstCount - _midCount

        var _withProb: [(card: LadderCard, probability: Double)] = []

        for _card in cards
        {
            let _p = predictedP(for: _card.flashcard)
            _withProb.append((card: _card, probability: _p))
        }

        _withProb.sort
        {
            abs($0.probability - targetProbability) < abs($1.probability - targetProbability)
        }

        let _first = Array(_withProb.prefix(_firstCount))
        let _midStart = _firstCount
        let _midEnd = _midStart + _midCount
        let _middle = Array(_withProb[_midStart..<_midEnd])
        let _final = Array(_withProb.suffix(_finalCount))

        return _first.map { $0.card }
            + _middle.map { $0.card }
            + _final.map { $0.card }
    }

    // re-inserts incorrectly answered card at a future position for repetition
    private func handleRehabilitation(for card: LadderCard)
    {
        let _remaining = orderedBatch.count - currentCardIndex - 1
        guard _remaining >= 2
        else
        {
            return
        }

        var _rehabCard = card
        _rehabCard.responseTime = nil
        _rehabCard.isCorrect = nil
        _rehabCard.sm2Quality = nil

        let _insertIdx = min(currentCardIndex + 2, orderedBatch.count - 1)
        orderedBatch.removeLast()
        orderedBatch.insert(_rehabCard, at: _insertIdx)
    }

    // builds overall metrics for a round and determines promotion/demotion/hold
    private func calculateRoundSummary() -> RoundSummary
    {
        let _budget = currentLevelData.timeLimit
        let _answered = orderedBatch.filter { $0.isCorrect != nil }
        let _cardsAnswered = _answered.count
        let _cardsCorrect = _answered.filter { $0.isCorrect == true }.count

        let _accuracy = _cardsAnswered > 0
            ? Double(_cardsCorrect) / Double(_cardsAnswered)
            : 0

        let _times = _answered.compactMap { $0.responseTime }
        let _avg = _times.isEmpty
            ? 0
            : _times.reduce(0, +) / Double(_times.count)

        let _std: Double
        if _times.count <= 1
        {
            _std = 0
        }
        else
        {
            let _var = _times.map
            {
                pow($0 - _avg, 2)
            }.reduce(0, +) / Double(_times.count - 1)
            _std = sqrt(_var)
        }

        let _timingScore = 1 - (_avg / _budget)
        let _consistencyScore = 1 - (_std / _budget)
        let _composite = promotionWeights.accuracy * _accuracy
            + promotionWeights.timing * _timingScore
            + promotionWeights.consistency * _consistencyScore

        let _result: RoundResult
        if _accuracy >= 0.85 && _composite >= 0.75
        {
            _result = .promote
        }
        else if _accuracy <= 0.6
        {
            _result = .demote
        }
        else
        {
            _result = .hold
        }

        return RoundSummary(
            accuracy: _accuracy,
            averageResponseTime: _avg,
            stdResponseTime: _std,
            compositeScore: _composite,
            result: _result,
            cardsAnswered: _cardsAnswered,
            cardsCorrect: _cardsCorrect,
            timeBudget: _budget
        )
    }

    // maps correctness+speed to SM2 quality 5..2 only (for this mode)
    private func sm2Quality(correct: Bool, elapsedMs: Int, budgetMs: Int) -> Int
    {
        if correct
        {
            if elapsedMs <= budgetMs / 2
            {
                return 5
            }
            else if elapsedMs <= budgetMs
            {
                return 4
            }
            else
            {
                return 3
            }
        }
        else
        {
            return 2
        }
    }

}

// returns user database id for a given username
func dbUserId(for username: String, db: OpaquePointer?) -> Int?
{
    var _stmt: OpaquePointer?
    let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
    if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK
    {
        sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, sqliteTransient)
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _id = Int(sqlite3_column_int64(_stmt, 0))
            sqlite3_finalize(_stmt)
            return _id
        }
        sqlite3_finalize(_stmt)
    }
    return nil
}

// MARK: - Time-Adjusted Difficulty Calculation

/// Calculates time-adjusted difficulty using a sophisticated mathematical formula
/// that considers response time relative to available time without drastically changing base difficulty
/// 
/// - Parameters:
///   - sm2Quality: The SM2 quality score (1-5) where 5=perfect, 1=blackout
///   - responseTime: Time taken by user to answer (seconds)
///   - timeLimit: Total time available for the question (seconds)
/// - Returns: Adjusted difficulty value (1.0-5.0 scale where 5=easy, 1=hard)
private func calculateTimeAdjustedDifficulty(
    sm2Quality: Int,
    responseTime: TimeInterval,
    timeLimit: TimeInterval
) -> Double {
    // Handle edge cases
    guard timeLimit > 0, responseTime >= 0 else {
        return Double(sm2Quality)
    }
    
    // Use SM2 quality as base difficulty (1-5 scale)
    let baseDifficulty = Double(sm2Quality)
    
    // Calculate time ratio (0.0 = instant, 1.0 = used all time, >1.0 = overtime)
    let timeRatio = responseTime / timeLimit
    
    // Time adjustment factor (maximum 0.5 points on 1-5 scale)
    let maxAdjustment = 0.5
    let timeAdjustmentFactor = maxAdjustment
    
    // Sigmoid transformation for smooth, bounded adjustment
    // sigmoid(x) = 1 / (1 + exp(-8x)) where x = timeRatio - 0.5
    // This creates a smooth curve that:
    // - Gives negative adjustment for fast responses (timeRatio < 0.5)
    // - Gives positive adjustment for slow responses (timeRatio > 0.5)
    // - Is steep around 0.5 for responsiveness
    let sigmoidInput = 8.0 * (timeRatio - 0.5)
    let sigmoidValue = 1.0 / (1.0 + exp(-sigmoidInput))
    
    // Calculate time adjustment (-1.0 to +1.0, then scaled)
    let timeAdjustment = (sigmoidValue - 0.5) * 2.0  // Maps [0,1] to [-1,1]
    let scaledAdjustment = timeAdjustment * timeAdjustmentFactor
    
    // Apply adjustment to base difficulty
    let adjustedDifficulty = baseDifficulty + scaledAdjustment
    
    // Clamp to valid range [1.0, 5.0]
    return max(1.0, min(5.0, adjustedDifficulty))
}


