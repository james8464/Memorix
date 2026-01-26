import Foundation
import SwiftUI
import SQLite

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

            guard let _db = try? Connection(DatabaseManager.databaseURL.path)
            else
            {
                return
            }

            _ = try? _db.run("PRAGMA foreign_keys = ON;")

            if let _userId = SetPersistence.dbUserId(
                for: _username,
                db: _db
            )
            {
                var _setId: Int64 = 0
                let _setSql =
                    """
                    SELECT id
                    FROM flashcard_sets
                    WHERE user_id=? AND file_path=?
                    LIMIT 1;
                    """

                let _setStmt = try? _db.prepare(_setSql, _userId, _setUrl.path)
                if let _row = _setStmt?.makeIterator().next()
                {
                    if let _id = _row[0] as? Int64
                    {
                        _setId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _setId = Int64(_id)
                    }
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

    // start memory ladder game
    func startGame()
    {
        gameStarted = true
        generateNewBatch()
    }

    // start new batch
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

        // remove duplicate cards
        var _seenIds = Set<Int>()
        var _uniqueCards: [ScoredCard] = []
        for _card in _selectedCards
        {
            guard let _id = _card.flashcardId else
            {
                _uniqueCards.append(_card)
                continue
            }
            if !_seenIds.contains(_id)
            {
                _seenIds.insert(_id)
                _uniqueCards.append(_card)
            }
        }

        effectiveBatchSize = _uniqueCards.count

        var _tempBatch: [LadderCard] = []
        for _card in _uniqueCards
        {
            _tempBatch.append(LadderCard(
                flashcard: _card.flashcard,
                difficulty: _level.difficulty,
                flashcardId: _card.flashcardId
            ))
        }
        currentBatch = _tempBatch

        orderedBatch = createOptimalSequence(
            from: currentBatch
        )

        // check for duplicates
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

    // activate card timer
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
        
        // get wrong answers
        var _wrongAnswers: [String] = []
        for _card in allAvailableCards
        {
            if _card.definition != _correctAnswer
            {
                _wrongAnswers.append(_card.definition)
            }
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

    // start countdown timer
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

    // resume countdown timer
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

    // pause timer on background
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

    // process answer input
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

        // play sound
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
            // clear answer state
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
    
    // handle answer selection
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
        
        // auto-advance
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3)
        {
            self.submitAnswer(isCorrect: _isCorrect)
            // reset state
            self.selectedAnswerIndex = nil
            self.isAnswerCorrect = nil
        }
    }

    // update the numeric score for the current batch/round
    func updateRoundScore()
    {
        var _correctCount = 0
        for _card in orderedBatch
        {
            if _card.isCorrect == true
            {
                _correctCount += 1
            }
        }

        let _totalCount = orderedBatch.count

        roundScore = _totalCount > 0
            ? Double(_correctCount) / Double(_totalCount)
            : 0
    }

    // finalize round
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

    // save round data
    func persistRoundTransactionally(summary: RoundSummary, levelUsed: Int) async
    {
        // prevent duplicate saves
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
                self.roundsCompleted += 1
                self.showResults = true
            case .failure(let _error):
                self.saveErrorMessage = _error.message
                self.showSaveError = true
                self.hasPersistedThisRound = false
                // don't show results on database failure - user should retry
            }
        }
    }

    // retry save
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

        guard let _db = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return _snapshots
        }

        _ = try? _db.run("PRAGMA foreign_keys = ON;")

        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
        if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId)
        {
            for _row in _stmt
            {
                if let _id = _row[0] as? Int64
                {
                    _flashcardIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardIds.append(Int64(_id))
                }
            }
        }

        // get flashcard details and progress for each
        for _flashcardId in _flashcardIds
        {
            // get flashcard details
            let _getFlashcardSQL = "SELECT id, term, definition\nFROM flashcards\nWHERE id=?\nLIMIT 1;"
            let _flashcardStmt = try? _db.prepare(_getFlashcardSQL, _flashcardId)
            if let _row = _flashcardStmt?.makeIterator().next()
            {
                var _id = 0
                if let _flashcardId = _row[0] as? Int64
                {
                    _id = Int(_flashcardId)
                }
                else if let _flashcardId = _row[0] as? Int
                {
                    _id = _flashcardId
                }
                
                let _term = _row[1] as? String ?? ""
                let _definition = _row[2] as? String ?? ""

                // get progress for this flashcard
                var _nextDueAt: Date? = nil
                var _intervalDays: Int = 0
                var _easeFactor: Double = 2.5
                var _lastReviewedAt: Date? = nil
                
                let _getProgressSQL =
                    """
                    SELECT next_due_at, interval_days, ease_factor, last_reviewed_at
                    FROM flashcard_progress
                    WHERE flashcard_id=? AND user_id=?
                    LIMIT 1;
                    """
                let _progressStmt = try? _db.prepare(_getProgressSQL, _flashcardId, userId)
                if let _progressRow = _progressStmt?.makeIterator().next()
                {
                    if let _dueStr = _progressRow[0] as? String
                    {
                        _nextDueAt = parseISO8601(_dueStr)
                    }
                    
                    if let _interval = _progressRow[1] as? Int64
                    {
                        _intervalDays = Int(_interval)
                    }
                    else if let _interval = _progressRow[1] as? Int
                    {
                        _intervalDays = _interval
                    }
                    
                    if let _ease = _progressRow[2] as? Double
                    {
                        _easeFactor = _ease
                    }
                    else if let _ease = _progressRow[2] as? Int64
                    {
                        _easeFactor = Double(_ease)
                    }
                    else if let _ease = _progressRow[2] as? Int
                    {
                        _easeFactor = Double(_ease)
                    }
                    
                    if let _reviewedStr = _progressRow[3] as? String
                    {
                        _lastReviewedAt = parseISO8601(_reviewedStr)
                    }
                }
                
                // populate flashcard ID cache
                let _cacheKey = "\(_term)|\(_definition)"
                flashcardIds[_cacheKey] = _id
                
                // build snapshot dictionary
                let _nextDueAtTime = _nextDueAt?.timeIntervalSince1970 ?? 0
                let _lastReviewedTime = _lastReviewedAt?.timeIntervalSince1970 ?? 0
                
                _snapshots[_id] = [
                    "nextDueAt": _nextDueAtTime,
                    "intervalDays": _intervalDays,
                    "easeFactor": _easeFactor,
                    "lastReviewed": _lastReviewedTime
                ]
            }
        }
        
        return _snapshots
    }
    
    private func parseISO8601(_ s: String) -> Date?
    {
        let _fmt = ISO8601DateFormatter()
        return _fmt.date(from: s)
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

        var _cardsAnswered = 0
        var _answered: [LadderCard] = []
        for _card in orderedBatch
        {
            if _card.isCorrect != nil && _card.flashcardId != nil
            {
                _answered.append(_card)
                _cardsAnswered += 1
            }
        }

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

    // end session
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
        
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // record session if rounds completed
        if roundsCompleted == 0
        {
            // no rounds completed - delete empty session instead of recording it
            _ = LadderSessionDao.shared.deleteEmptySessionWithConnection(
                db: _db,
                userId: _uid,
                setId: _sid
            )
            return
        }
        
         // end session in database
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

    // predict success probability
    func predictedP(theta: Double, d: Double) -> Double
    {
        let _raw = 1.0 / (1.0 + exp(-(theta - d)))
        return max(0.05, min(0.95, _raw))
    }

    // predict success probability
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

    // get cached flashcard id
    private func getCachedFlashcardId(for flashcard: Flashcard) -> Int?
    {
        let _cacheKey = "\(flashcard.term)|\(flashcard.definition)"
        return flashcardIds[_cacheKey]
    }

    // get flashcard id from db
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

        guard let _db = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            return nil
        }

        _ = try? _db.run("PRAGMA foreign_keys = ON;")

        let _findSql =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=? AND term=? AND definition=?
            LIMIT 1;
            """
        let _findStmt = try? _db.prepare(_findSql, _setId, flashcard.term, flashcard.definition)
        
        var _flashcardId: Int? = nil
        if let _row = _findStmt?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _flashcardId = Int(_id)
            }
            else if let _id = _row[0] as? Int
            {
                _flashcardId = _id
            }
        }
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
                var _qualified: [ScoredCard] = []
                for _card in _scoredCards
                {
                    let _p = predictedP(for: _card.flashcard)
                    let _gap = abs(_p - targetProbability)
                    if _gap <= _tol
                    {
                        _qualified.append(_card)
                    }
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

    // calculate card score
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

    // calculate card urgency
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

    // calculate gap to target
    private func calculateGapToTarget(for flashcard: Flashcard, id: Int?) -> Double
    {
        let _pred = predictedP(for: flashcard)
        return abs(_pred - targetProbability)
    }

    // calculate retention stability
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

        var _result: [LadderCard] = []
        for _item in _first
        {
            _result.append(_item.card)
        }
        for _item in _middle
        {
            _result.append(_item.card)
        }
        for _item in _final
        {
            _result.append(_item.card)
        }
        return _result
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

    // calculate round summary
    private func calculateRoundSummary() -> RoundSummary
    {
        let _budget = currentLevelData.timeLimit
        var _answered: [LadderCard] = []
        var _cardsCorrect = 0
        for _card in orderedBatch
        {
            if _card.isCorrect != nil
            {
                _answered.append(_card)
                if _card.isCorrect == true
                {
                    _cardsCorrect += 1
                }
            }
        }
        let _cardsAnswered = _answered.count

        let _accuracy = _cardsAnswered > 0
            ? Double(_cardsCorrect) / Double(_cardsAnswered)
            : 0

        var _times: [Double] = []
        for _card in _answered
        {
            if let _time = _card.responseTime
            {
                _times.append(_time)
            }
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
            var _sumSquares = 0.0
            for _time in _times
            {
                _sumSquares += pow(_time - _avg, 2)
            }
            let _var = _sumSquares / Double(_times.count - 1)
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

    // map to SM2 quality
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
    
    // MARK: - Database Updates
    
    // update set-level progress statistics
    func updateSetProgress()
    {
        guard let _userId = sessionUserId,
              let _setId = sessionSetId else
        {
            return
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // update set progress
        updateSetProgressStats(userId: _userId, setId: _setId, db: _db)
        
        // update average time taken
        let _avgTimeTaken = calculateAverageTimeTaken()
        updateUserSetProgress(userId: _userId, setId: _setId, avgTimeTaken: _avgTimeTaken, db: _db)
    }
    
     // update set progress statistics
    private func updateSetProgressStats(userId: Int, setId: Int, db: Connection?)
    {
        guard let _db = db else
        {
            return
        }
        
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        
        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
        if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId)
        {
            for _row in _stmt
            {
                if let _id = _row[0] as? Int64
                {
                    _flashcardIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardIds.append(Int64(_id))
                }
            }
        }

        // calculate totals for each flashcard
        var _totalSum: Int64 = 0
        var _correctSum: Int64 = 0
        var _difficultySum: Double = 0.0
        var _difficultyCount: Int64 = 0
        
        for _flashcardId in _flashcardIds
        {
            let _getProgressSQL =
                """
                SELECT total_attempts, correct_attempts, avg_difficulty
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1;
                """
            let _progressStmt = try? _db.prepare(_getProgressSQL, userId, _flashcardId)
            if let _row = _progressStmt?.makeIterator().next()
            {
                var _attempts: Int64 = 0
                if let _a = _row[0] as? Int64
                {
                    _attempts = _a
                }
                else if let _a = _row[0] as? Int
                {
                    _attempts = Int64(_a)
                }
                
                var _correct: Int64 = 0
                if let _c = _row[1] as? Int64
                {
                    _correct = _c
                }
                else if let _c = _row[1] as? Int
                {
                    _correct = Int64(_c)
                }
                
                var _difficulty: Double = 0.0
                if let _d = _row[2] as? Double
                {
                    _difficulty = _d
                }
                else if let _d = _row[2] as? Int64
                {
                    _difficulty = Double(_d)
                }
                else if let _d = _row[2] as? Int
                {
                    _difficulty = Double(_d)
                }
                
                _totalSum += _attempts
                _correctSum += _correct
                if _difficulty > 0.0
                {
                    _difficultySum += _difficulty
                    _difficultyCount += 1
                }
            }
        }
        
        _setTotalAttempts = _totalSum
        _setCorrectAttempts = _correctSum
        if _difficultyCount > 0
        {
            _setAvgDifficulty = _difficultySum / Double(_difficultyCount)
        }
        else
        {
            _setAvgDifficulty = 0.0
        }

        // calculate due cards for this set
        var _dueToday: Int64 = 0
        let _now = ISO8601DateFormatter().string(from: Date())
        
        for _flashcardId in _flashcardIds
        {
            let _getDueSQL =
                """
                SELECT next_due_at
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1;
                """
            let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
            if let _row = _dueStmt?.makeIterator().next()
            {
                if let _dueAt = _row[0] as? String
                {
                    if _dueAt <= _now
                    {
                        _dueToday += 1
                    }
                }
                else
                {
                    // NULL means card is due
                    _dueToday += 1
                }
            }
            else
            {
                // no progress record means card is due
                _dueToday += 1
            }
        }

        // simple upsert for set_progress - check if exists first
        let _checkExistsSQL =
            """
            SELECT id
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """
        let _checkStmt = try? _db.prepare(_checkExistsSQL, userId, setId)
        let _setProgressExists = (_checkStmt?.makeIterator().next() != nil)
        
        if _setProgressExists
        {
            // update existing record
            let _updateSQL =
                """
                UPDATE set_progress
                SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                WHERE user_id=? AND set_id=?;
                """
            _ = try? _db.run(_updateSQL, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, setId)
        }
        else
        {
            // insert new record
            let _insertSQL =
                """
                INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                VALUES (?,?,?,?,?,?,?);
                """
            _ = try? _db.run(_insertSQL, userId, setId, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
        }
    }
    
     // update user set progress
    private func updateUserSetProgress(userId: Int, setId: Int, avgTimeTaken: Double, db: Connection?)
    {
        guard let _db = db else
        {
            return
        }

        // count actual sessions from ladder_sessions table
        let _countSQL =
            """
            SELECT COUNT(*)
            FROM ladder_sessions
            WHERE user_id=? AND set_id=?;
            """
        var _actualSessionsCount = 0
        
        let _countStmt = try? _db.prepare(_countSQL, userId, setId)
        if let _row = _countStmt?.makeIterator().next()
        {
            if let _count = _row[0] as? Int64
            {
                _actualSessionsCount = Int(_count)
            }
            else if let _count = _row[0] as? Int
            {
                _actualSessionsCount = _count
            }
        }
        
        let _selectSQL =
            """
            SELECT avg_time_taken_ML
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """
        var _existingAvgTimeTaken = 0.0
        var _existingRecordFound = false
        
        let _selectStmt = try? _db.prepare(_selectSQL, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            if let _avg = _row[0] as? Double
            {
                _existingAvgTimeTaken = _avg
                _existingRecordFound = true
            }
            else if let _avg = _row[0] as? Int64
            {
                _existingAvgTimeTaken = Double(_avg)
                _existingRecordFound = true
            }
            else if let _avg = _row[0] as? Int
            {
                _existingAvgTimeTaken = Double(_avg)
                _existingRecordFound = true
            }
        }
        
        let _newAvgTimeTaken: Double
        
        if _existingRecordFound && _actualSessionsCount > 1
        {
            _newAvgTimeTaken = (_existingAvgTimeTaken * Double(_actualSessionsCount - 1) + avgTimeTaken) / Double(_actualSessionsCount)
        }
        else
        {
            _newAvgTimeTaken = avgTimeTaken
        }
        
        let _now = ISO8601DateFormatter().string(from: Date())
        
        if _existingRecordFound
        {
            // update existing record
            let _updateSQL =
                """
                UPDATE set_progress
                SET avg_time_taken_ML=?, sessions_count_ML=?, last_reviewed_at=?
                WHERE user_id=? AND set_id=?;
                """
            _ = try? _db.run(_updateSQL, _newAvgTimeTaken, _actualSessionsCount, _now, userId, setId)
        }
        else
        {
            // insert new record
            let _insertSQL =
                """
                INSERT INTO set_progress (user_id, set_id, avg_time_taken_ML, sessions_count_ML, last_reviewed_at)
                VALUES (?, ?, ?, ?, ?);
                """
            _ = try? _db.run(_insertSQL, userId, setId, _newAvgTimeTaken, _actualSessionsCount, _now)
        }
    }
    
    // calculate average time
    private func calculateAverageTimeTaken() -> Double
    {
        var _responseTimes: [Double] = []
        var _totalTime = 0.0
        for _card in orderedBatch
        {
            if let _time = _card.responseTime
            {
                _responseTimes.append(_time)
                _totalTime += _time
            }
        }
        guard !_responseTimes.isEmpty else
        {
            return 0.0
        }
        return _totalTime / Double(_responseTimes.count)
    }
    
    // MARK: - Time-Adjusted Difficulty Calculation
    
     // calculate time-adjusted difficulty
    func calculateTimeAdjustedDifficulty(
        sm2Quality: Int,
        responseTime: TimeInterval,
        timeLimit: TimeInterval
    ) -> Double
    {
        // handle edge cases
        guard timeLimit > 0, responseTime >= 0 else
        {
            return Double(sm2Quality)
        }
        
        // use SM2 quality as base difficulty (1-5 scale)
        let _baseDifficulty = Double(sm2Quality)
        
        // calculate time ratio
        let _timeRatio = responseTime / timeLimit
        
        // time adjustment factor
        let _maxAdjustment = 0.5
        
         // linear time adjustment
        let _timeAdjustment = -_maxAdjustment * _timeRatio
        
        // apply adjustment
        let _adjustedDifficulty = _baseDifficulty + _timeAdjustment
        
        // clamp to valid range
        return max(1.0, min(5.0, _adjustedDifficulty))
    }

}



