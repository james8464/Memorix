// humanised

import Foundation
import SwiftUI
import SQLite3

fileprivate let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension MemoryLadder
{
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

        guard let _setUrl = AllSetsActions.findSetFileURL(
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
            
            // preload all media for cards
            var _allMediaPaths: [String] = []
            for _card in _cards
            {
                if let _termPath = _card.termMediaPath, !_termPath.isEmpty
                {
                    _allMediaPaths.append(_termPath)
                }
                if let _defPath = _card.definitionMediaPath, !_defPath.isEmpty
                {
                    _allMediaPaths.append(_defPath)
                }
            }
            MediaCache.shared.preloadMedia(paths: _allMediaPaths)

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
                        self.sessionUserId = _userId
                        self.sessionSetId = Int(_setId)
                        self.sessionEnded = false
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

    // mark start of a memory ladder game
    func startGame()
    {
        gameStarted = true
        generateNewBatch()
    }

    // start a new batch of cards for a round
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

        // deduplicate cards by flashcard ID to prevent duplicate cards in batch
        var _seenIds = Set<Int>()
        let _uniqueCards = _selectedCards.filter
        {
            _card in
            guard let _id = _card.flashcardId else
            {
                return true
            }
            if _seenIds.contains(_id)
            {
                return false
            }
            _seenIds.insert(_id)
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

        // final assertion to catch any remaining duplicates
        let _ids = orderedBatch.compactMap
        {
            $0.flashcardId
        }
        let _uniqueIds = Set(_ids)
        if _ids.count != _uniqueIds.count
        {
            // duplicate card IDs found in orderedBatch
        }

        currentCardIndex = 0
        showingFront = true
        roundAborted = false

        activateCurrentCard()
    }

    // activate timer for the currently displayed card
    private func activateCurrentCard()
    {
        timeRemaining = currentLevelData.timeLimit
        currentCardStartTime = Date()
        startTimer()
        generateAnswerOptions()
    }
    
    // generate 4 answer options for the current card (Quiz-style)
    private func generateAnswerOptions()
    {
        guard let _currentCard = currentCard else
        {
            return
        }
        
        let _correctAnswer = _currentCard.flashcard.definition
        
        // get all available definitions as wrong answers
        var _wrongAnswers = allAvailableCards
            .map
            {
                $0.definition
            }
            .filter
            {
                $0 != _correctAnswer
            }
        
        _wrongAnswers.shuffle()
        
        // create four options: 3 wrong + 1 correct
        var _fourOptions = Array(_wrongAnswers.prefix(3))
        _fourOptions.append(_correctAnswer)
        _fourOptions.shuffle()
        
        answerOptions = _fourOptions
        selectedAnswerIndex = nil
        isAnswerCorrect = nil
    }

    // start the countdown timer for user input on the current card
    func startTimer()
    {
        timer?.invalidate()
        isTimerRunning = false

        timer = Timer.scheduledTimer(
            withTimeInterval: 0.5,
            repeats: true
        )
        {
            _ in
            if self.timeRemaining > 0
            {
                self.timeRemaining = max(0, self.timeRemaining - 0.5)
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

    // resume the countdown timer after a pause without resetting remaining time
    func resumeTimer()
    {
        timer?.invalidate()
        isTimerRunning = false

        timer = Timer.scheduledTimer(
            withTimeInterval: 0.5,
            repeats: true
        )
        {
            _ in
            if self.timeRemaining > 0
            {
                self.timeRemaining = max(0, self.timeRemaining - 0.5)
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

    // process answer input from user and move to next card or end round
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

        let _correct = isCorrect ?? false

        let _budgetMs = Int(currentLevelData.timeLimit * 1000)
        let _elapsedMs = Int(_responseTime * 1000)
        let _quality = sm2Quality(
            correct: _correct,
            elapsedMs: _elapsedMs,
            budgetMs: _budgetMs
        )

        var _currentCard = orderedBatch[currentCardIndex]

        // calculate time-adjusted difficulty based on SM2 quality score
        let _adjustedDifficulty = calculateTimeAdjustedDifficulty(
            sm2Quality: _quality,
            responseTime: _responseTime,
            timeLimit: currentLevelData.timeLimit
        )
        
        _currentCard.isCorrect = _correct
        _currentCard.responseTime = _responseTime
        _currentCard.sm2Quality = _quality
        _currentCard.difficulty = _adjustedDifficulty
        orderedBatch[currentCardIndex] = _currentCard

        // play sound based on answer correctness
        if _correct
        {
            Sound.memoryLadderCorrect()
        }
        else
        {
            Sound.memoryLadderWrong()
        }

        if !_correct
        {
            handleRehabilitation(for: _card)
        }

        updateRoundScore()

        if currentCardIndex < orderedBatch.count - 1
        {
            currentCardIndex += 1
            showingFront = true
            activateCurrentCard()
        }
        else
        {
            // clear answer state before ending round
            selectedAnswerIndex = nil
            isAnswerCorrect = nil
            answerOptions = []
            
            // play round complete sound
            Sound.memoryLadderRoundComplete()
            
            // end round and persist data - results will show only on successful save
            Task
            {
                await endRound()
            }
        }
    }
    
    // handle multiple choice answer selection (Quiz-style)
    func selectAnswerOption(index: Int)
    {
        guard selectedAnswerIndex == nil else
        {
            return
        }
        
        selectedAnswerIndex = index
        
        guard let _currentCard = currentCard else
        {
            return
        }
        
        let _chosenAnswer = answerOptions[index]
        let _isCorrect = _chosenAnswer == _currentCard.flashcard.definition
        
        isAnswerCorrect = _isCorrect
        
        // auto-advance after 0.3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3)
        {
            self.submitAnswer(isCorrect: _isCorrect)
            // reset state after submission to ensure clean round ending
            self.selectedAnswerIndex = nil
            self.isAnswerCorrect = nil
        }
    }

    // update the numeric score for the current batch/round
    func updateRoundScore()
    {
        let _correctCount = orderedBatch.filter
        {
            $0.isCorrect == true
        }
        .count

        let _totalCount = orderedBatch.count

        roundScore = _totalCount > 0
            ? Double(_correctCount) / Double(_totalCount)
            : 0
    }

    // finalise a round and process promotion/demotion logic
    func endRound() async
    {
        let _summary = calculateRoundSummary()
        roundSummary = _summary
        roundResult = _summary.result
        let _levelUsed = currentLevel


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
        default:
            break
        }

        await persistRoundTransactionally(
            summary: _summary,
            levelUsed: _levelUsed
        )
    }

    // persist all round data in a single atomic database transaction
    func persistRoundTransactionally(summary: RoundSummary, levelUsed: Int) async
    {
        // guard against duplicate persistence
        guard !hasPersistedThisRound else
        {
            return
        }
        
        guard let _userId = sessionUserId,
              let _setId = sessionSetId
        else
        {
            await MainActor.run
            {
                self.saveErrorMessage = "Missing user or set ID"
                self.showSaveError = true
                self.hasPersistedThisRound = false
            }
            return
        }

        // call DAO synchronously on background queue
        let _result = await withCheckedContinuation
        {
            _continuation in
            DatabaseManager.databaseQueue.async
            {
                let _result = LadderSessionDao.shared.persistRoundTransactionally(
                    userId: _userId,
                    setId: _setId,
                    level: levelUsed,
                    summary: summary,
                    cards: self.orderedBatch
                )
                _continuation.resume(returning: _result)
            }
        }

        await MainActor.run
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
                // don't show results on database failure - user should retry
            }
        }
    }

    // retry saving the round data after a failed attempt
    func retrySaveRound() async
    {
        guard let _summary = roundSummary
        else
        {
            await MainActor.run
            {
                self.saveErrorMessage = "Cannot retry: missing round data"
                self.showSaveError = true
            }
            return
        }

        await persistRoundTransactionally(
            summary: _summary,
            levelUsed: currentLevel
        )
    }


    struct Sm2Snapshot
    {
        let nextDueAt: Double
        let intervalDays: Double
        let easeFactor: Double
        let lastReviewed: Double
    }

    // load and return SM-2 progress data for a user and flashcard set
    private func prefetchSm2(for userId: Int, setId: Int) -> [Int: Any]
    {
        var _snapshots: [Int: Any] = [:]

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

            // populate flashcard ID cache
            if let _term = _termText, let _definition = _definitionText
            {
                let _termStr = String(cString: _term)
                let _definitionStr = String(cString: _definition)
                let _cacheKey = "\(_termStr)|\(_definitionStr)"
                flashcardIds[_cacheKey] = _flashcardId
            }

            _snapshots[_flashcardId] =
                [
                    "nextDueAt": _nextDueAt,
                    "intervalDays": _intervalDays,
                    "easeFactor": _easeFactor,
                    "lastReviewed": _lastReviewed
                ]
        }
        sqlite3_finalize(_stmt)
        return _snapshots
    }

    // map SM-2 quality value from int to evaluation for scheduling
    private func evaluationFromQuality(_ q: Int) -> Evaluation
    {
        switch q
        {
        case 5:
            return Evaluation(score: .perfect)
        case 4:
            return Evaluation(score: .good)
        case 3:
            return Evaluation(score: .hard)
        case 2:
            return Evaluation(score: .nearMiss)
        default:
            return Evaluation(score: .blackout)
        }
    }

    // abort a round, optionally persisting results if any progress was made
    func abortRound()
    {
        guard gameStarted,
              !gameEnded,
              !roundAborted,
              !hasPersistedThisRound  // don't abort if already persisted successfully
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
            case .success(_):
                break
            case .failure(_):
                break
            }
        }
    }


    // fully end a session/game and ensure all state is cleanly exited
    func endGame()
    {
        gameEnded = true
        timer?.invalidate()
        endSession()
    }

    // reset all round/game state back to start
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
        isCorrect = false
        roundScore = 0
        roundResult = .hold
        roundSummary = nil
        totalMsBudget = 0
        effectiveBatchSize = 0
        isBackgrounded = false
        roundAborted = false
        timer?.invalidate()
    }

    // end the memory ladder session and update session/end in db
    func endSession()
    {
        guard !sessionEnded else
        {
            return
        }
        guard let _uid = sessionUserId, let _sid = sessionSetId else
        {
            return
        }
        
        sessionEnded = true
        
        // open database connection
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // end the session in the database first (sets ended_at)
        // only proceed if session was actually ended
        guard LadderSessionDao.shared.endActiveSessionWithConnection(
            db: _db,
            userId: _uid,
            setId: _sid
        ) != nil else
        {
            // no active session to end - user likely exited without starting
            return
        }
        
        // then call GameSessionTracker which will check achievements
        GameSessionTracker.shared.endSessionWithConnection(
            db: _db,
            userId: _uid,
            setId: _sid,
            mode: .memoryLadder
        )
    }

    // reset all state and load new set/session data for a deck
    func startSession(for set: FlashcardSet)
    {
        resetGame()
        loadGameData()
    }

    // predict probability of user success on a card using Rasch
    func predictedP(theta: Double, d: Double) -> Double
    {
        let _raw = 1.0 / (1.0 + exp(-(theta - d)))
        return max(0.05, min(0.95, _raw))
    }

    // predict probability of user success for a flashcard using cached value or 0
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

    // get the flashcard id from cache for the given card (no DB query)
    private func getCachedFlashcardId(for flashcard: Flashcard) -> Int?
    {
        let _cacheKey = "\(flashcard.term)|\(flashcard.definition)"
        return flashcardIds[_cacheKey]
    }

    // get the flashcard id from the db for the given card in this set if it exists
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

    struct ScoredCard
    {
        let flashcard: Flashcard
        let score: Double
        let urgency: Double
        let gap: Double
        let stability: Double
        let novelty: Double
        let flashcardId: Int?
    }

    // score each available card and pick those best fit for the round
    private func scoreAndSelectCardsWithFallback(requestedCount: Int) -> ([ScoredCard], Int)
    {
        var _scoredCards: [ScoredCard] = []
        for _flashcard in availableCards
        {
            let _flashcardId = getCachedFlashcardId(for: _flashcard)
            let _score = calculateCardScore(for: _flashcard, id: _flashcardId)
            _scoredCards.append(_score)
        }

        _scoredCards.sort
        {
            $0.score > $1.score
        }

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

    // calculate a composite score for the flashcard based on learning priorities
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

    // return card urgency based on when it should next be reviewed (SM2)
    private func calculateUrgency(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id,
              let _snapshot = sm2Snapshots[_id]
        else
        {
            return 0.5
        }

        let _now: Double = Date().timeIntervalSince1970
        let _due: Double = (_snapshot as? [String: Any])?["nextDueAt"] as? Double ?? 0.0
        let _interval: Double = (_snapshot as? [String: Any])?["intervalDays"] as? Double ?? 0.0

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

    // return target gap from predicted probability to desired target
    private func calculateGapToTarget(for flashcard: Flashcard, id: Int?) -> Double
    {
        let _pred = predictedP(for: flashcard)
        return abs(_pred - targetProbability)
    }

    // return a value representing retention stability for this card
    private func calculateStability(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id,
              let _snapshot = sm2Snapshots[_id]
        else
        {
            return 0
        }
        let _interval = (_snapshot as? [String: Any])?["intervalDays"] as? Double ?? 0.0
        return min(1.0, _interval / 365.0)
    }

    // compute novelty (how long since last shown) for a card
    private func calculateNovelty(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id,
              let _snapshot = sm2Snapshots[_id]
        else
        {
            return 1.0
        }
        let _last = (_snapshot as? [String: Any])?["lastReviewed"] as? Double ?? 0.0
        let _now = Date().timeIntervalSince1970
        let _days = (_now - _last) / (24 * 3600)
        return min(1.0, _days / 7.0)
    }

    // create a round order for cards to optimise recall and difficulty throughout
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

        return _first.map
        {
            $0.card
        }
            + _middle.map
        {
            $0.card
        }
            + _final.map
        {
            $0.card
        }
    }

    // re-insert incorrectly answered card at a future position for repetition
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

    // build overall metrics for a round and determine promotion/demotion/hold
    private func calculateRoundSummary() -> RoundSummary
    {
        let _budget = currentLevelData.timeLimit
        let _answered = orderedBatch.filter
        {
            $0.isCorrect != nil
        }
        let _cardsAnswered = _answered.count
        let _cardsCorrect = _answered.filter
        {
            $0.isCorrect == true
        }
        .count

        let _accuracy = _cardsAnswered > 0
            ? Double(_cardsCorrect) / Double(_cardsAnswered)
            : 0

        let _times = _answered.compactMap
        {
            $0.responseTime
        }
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
            }
            .reduce(0, +) / Double(_times.count - 1)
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

    // map correctness+speed to SM2 quality 5..2 only (for this mode)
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

// return user database id for a given username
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



