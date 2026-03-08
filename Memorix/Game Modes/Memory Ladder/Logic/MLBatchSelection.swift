import Foundation
import SwiftUI
import SQLite


extension MemoryLadder //OBJECTIVE GM-4.1
{
    // processes start game
    func startGame()
    {
        gameStarted = true
        generateNewBatch()
    }

    // processes generate new batch
    func generateNewBatch()
    {
        // clears anything left over from the last round
        resetRoundStateForNewBatch()

        let _level = currentLevelData
        let _requestedBatchSize = min(_level.batchSize, availableCards.count)

        if let _userId = sessionUserId,
           let _setId = sessionSetId
        {
            flashcardSM2Progress = prefetchSm2(for: _userId, setId: _setId)
        }

        // sets a simple time budget for the whole batch
        totalMsBudget = Double(_requestedBatchSize) * _level.timeLimit * 1000

        let (_selectedCards, _) = scoreAndSelectCardsWithFallback(requestedCount: _requestedBatchSize)

        // removes duplicate cards by flashcard id
        var _seenIds = Set<Int>()
        var _uniqueCards: [ScoredCard] = []
        for _card in _selectedCards
        {
            guard let _id = _card.flashcardId
            else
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
            _tempBatch.append(LadderCard(flashcard: _card.flashcard, difficulty: _level.difficulty, flashcardId: _card.flashcardId))
        }
        currentBatch = _tempBatch

        // keeps shared adaptive order for this batch
        orderedBatch = currentBatch

        currentCardIndex = 0
        showingFront = true
        roundAborted = false

        activateCurrentCard()
    }


    // resets round state for new batch
    private func resetRoundStateForNewBatch()
    {
        // clears any previous save or results state
        hasPersistedThisRound = false
        showResults = false
        showSaveError = false
        saveErrorMessage = ""

        roundSummary = nil
        roundResult = nil
        roundScore = 0.0

        selectedAnswerIndex = nil
        isAnswerCorrect = nil
        answerOptions = []

        timer?.invalidate()
        isTimerRunning = false
        timeRemaining = 0
        currentCardStartTime = nil
    }

    // processes prefetch sm 2
    private func prefetchSm2(for userId: Int, setId: Int) -> [Int: Any]
    {
        // stores a small snapshot for each flashcard id
        var _flashcardSM2Progress: [Int: Any] = [:]

        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return _flashcardSM2Progress
        }
        let _optionalDatabase = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase == nil {return _flashcardSM2Progress}
        guard let _database = _optionalDatabase
        else
        {
            return [:]
        }

        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // collects all flashcard ids for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=?;
            """

        if let _statement = try? _database.prepare(_getFlashcardIdsSQL, setId)
        {
            for _row in _statement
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

        // loads a progress row for each flashcard
        for _flashcardId in _flashcardIds
        {
            // loads the term and definition for this flashcard
            let _getFlashcardSQL =
                """
                SELECT id, term, definition
                FROM flashcards
                WHERE id=?
                LIMIT 1;
                """

            let _flashcardStatement = {
                do {
                    return Optional(try _database.prepare(_getFlashcardSQL, _flashcardId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _flashcardStatement?.makeIterator().next()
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

                let _term: String
                if let _value = _row[1] as? String
                {
                    _term = _value
                }
                else
                {
                    _term = ""
                }

                let _definition: String
                if let _value = _row[2] as? String
                {
                    _definition = _value
                }
                else
                {
                    _definition = ""
                }

                // sets defaults for cards with no progress row yet
                var _nextDueAt: Date? = nil
                var _intervalDays: Int = 0
                var _easeFactor: Double = 2.5
                var _streak: Int = 0
                var _avgDifficulty: Double = 2.5
                var _lastReviewedAt: Date? = nil

                let _getProgressSQL =
                    """
                    SELECT next_due_at, interval_days, ease_factor, streak, avg_difficulty, last_reviewed_at
                    FROM flashcard_progress
                    WHERE flashcard_id=? AND user_id=?
                    LIMIT 1;
                    """

                let _progressStatement = {
                    do {
                        return Optional(try _database.prepare(_getProgressSQL, _flashcardId, userId))
                    }
                    catch {
                        return nil
                    }
                }()
                if let _progressRow = _progressStatement?.makeIterator().next()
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

                    if let _value = _progressRow[3] as? Int64
                    {
                        _streak = Int(_value)
                    }
                    else if let _value = _progressRow[3] as? Int
                    {
                        _streak = _value
                    }

                    if let _value = _progressRow[4] as? Double
                    {
                        _avgDifficulty = _value
                    }
                    else if let _value = _progressRow[4] as? Int64
                    {
                        _avgDifficulty = Double(_value)
                    }
                    else if let _value = _progressRow[4] as? Int
                    {
                        _avgDifficulty = Double(_value)
                    }

                    if let _reviewedStr = _progressRow[5] as? String
                    {
                        _lastReviewedAt = parseISO8601(_reviewedStr)
                    }
                }

                // keeps a quick lookup for later scoring
                let _cacheKey = "\(_term)|\(_definition)"
                flashcardIds[_cacheKey] = _id

                // stores values needed to rank weaker cards first
                let _nextDueAtTime: Double
                if let _value = _nextDueAt?.timeIntervalSince1970
                {
                    _nextDueAtTime = _value
                }
                else
                {
                    _nextDueAtTime = 0
                }

                let _lastReviewedTime: Double
                if let _value = _lastReviewedAt?.timeIntervalSince1970
                {
                    _lastReviewedTime = _value
                }
                else
                {
                    _lastReviewedTime = 0
                }

                _flashcardSM2Progress[_id] = ["nextDueAt": _nextDueAtTime, "intervalDays": _intervalDays, "easeFactor": _easeFactor, "streak": _streak, "avgDifficulty": _avgDifficulty, "lastReviewed": _lastReviewedTime]
            }
        }

        return _flashcardSM2Progress
    }

    // parses iso 8601
    private func parseISO8601(_ s: String) -> Date?
    {
        let _fmt = ISO8601DateFormatter()
        return _fmt.date(from: s)
    }

    // predicts success chance from theta and difficulty
    func predictedSuccessProbability(theta: Double, d: Double) -> Double
    {
        // applies a logistic curve for the rasch model
        let _raw = 1.0 / (1.0 + exp(-(theta - d)))
        return max(0.05, min(0.95, _raw))
    }


    // predicts success chance for one flashcard
    func predictedSuccessProbability(for flashcard: Flashcard) -> Double
    {
        guard let _flashcardId = getCachedFlashcardId(for: flashcard)
        else
        {
            return predictedSuccessProbability(theta: userTheta, d: 0)
        }

        let _difficulty: Double
        if let _value = cardDifficulty[_flashcardId]
        {
            _difficulty = _value
        }
        else
        {
            _difficulty = 0
        }
        return predictedSuccessProbability(theta: userTheta, d: _difficulty)
    }

    // looks up cached flashcard id for scoring
    private func getCachedFlashcardId(for flashcard: Flashcard) -> Int?
    {
        let _cacheKey = "\(flashcard.term)|\(flashcard.definition)"
        return flashcardIds[_cacheKey]
    }

    // gets flashcard id
    private func getFlashcardId(for flashcard: Flashcard) -> Int?
    {
        guard let _ = sessionUserId
        else
        {
            return nil
        }
        guard let _setId = sessionSetId
        else
        {
            return nil
        }

        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return nil
        }
        let _optionalDatabase2 = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase2 == nil {return nil}
        guard let _database = _optionalDatabase2
        else
        {
            return nil
        }

        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        let _findSql =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=? AND term=? AND definition=?
            LIMIT 1;
            """

        let _findStatement = {
            do {
                return Optional(try _database.prepare(_findSql, _setId, flashcard.term, flashcard.definition))
            }
            catch {
                return nil
            }
        }()

        var _flashcardId: Int? = nil
        if let _row = _findStatement?.makeIterator().next()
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

    // converts cached sm2 snapshots to shared selector data
    private func adaptiveSm2DataForSelection() -> [Int: AdaptiveCardSelector.SM2FlashcardData]
    {
        var _adaptiveSm2Data: [Int: AdaptiveCardSelector.SM2FlashcardData] = [:]

        for (_flashcardId, _rawProgress) in flashcardSM2Progress
        {
            guard let _progress = _rawProgress as? [String: Any]
            else
            {
                continue
            }

            var _nextDueAt: Date? = nil
            if let _nextDueAtTime = _progress["nextDueAt"] as? Double, _nextDueAtTime > 0
            {
                _nextDueAt = Date(timeIntervalSince1970: _nextDueAtTime)
            }

            var _intervalDays: Double = 0.0
            if let _value = _progress["intervalDays"] as? Double
            {
                _intervalDays = _value
            }
            else if let _value = _progress["intervalDays"] as? Int
            {
                _intervalDays = Double(_value)
            }
            else if let _value = _progress["intervalDays"] as? Int64
            {
                _intervalDays = Double(_value)
            }

            var _easeFactor: Double = 2.5
            if let _value = _progress["easeFactor"] as? Double
            {
                _easeFactor = _value
            }
            else if let _value = _progress["easeFactor"] as? Int
            {
                _easeFactor = Double(_value)
            }
            else if let _value = _progress["easeFactor"] as? Int64
            {
                _easeFactor = Double(_value)
            }

            var _streak: Int = 0
            if let _value = _progress["streak"] as? Int
            {
                _streak = _value
            }
            else if let _value = _progress["streak"] as? Int64
            {
                _streak = Int(_value)
            }

            var _avgDifficulty: Double = 2.5
            if let _value = _progress["avgDifficulty"] as? Double
            {
                _avgDifficulty = _value
            }
            else if let _value = _progress["avgDifficulty"] as? Int
            {
                _avgDifficulty = Double(_value)
            }
            else if let _value = _progress["avgDifficulty"] as? Int64
            {
                _avgDifficulty = Double(_value)
            }

            let _adaptiveData = AdaptiveCardSelector.SM2FlashcardData(nextDueAt: _nextDueAt, intervalDays: _intervalDays, easeFactor: _easeFactor, streak: _streak, avgDifficulty: _avgDifficulty)
            _adaptiveSm2Data[_flashcardId] = _adaptiveData
        }

        return _adaptiveSm2Data
    }


    // processes score and select cards with fallback
    private func scoreAndSelectCardsWithFallback(requestedCount: Int) -> ([ScoredCard], Int) //OBJECTIVE GM-4.2
    {
        // rebuilds mapping from the current set for shared selector
        var _flashcardIdMapping: [String: Int] = [:]
        if let _setId = sessionSetId
        {
            _flashcardIdMapping = AdaptiveCardSelector.findFlashcardID(setId: _setId, flashcards: availableCards)
        }

        // orders cards by weakest sm2 progress first
        let _adaptiveProgress = adaptiveSm2DataForSelection()
        let _orderedCards = AdaptiveCardSelector.orderCards(flashcards: availableCards, flashcardIdMapping: _flashcardIdMapping, flashcardSM2Progress: _adaptiveProgress, targetDifficulty: 0.7)

        var _selected: [ScoredCard] = []
        let _limitedCards = Array(_orderedCards.prefix(requestedCount))
        for _flashcard in _limitedCards
        {
            let _flashcardId = getCachedFlashcardId(for: _flashcard)
            let _scoredCard = calculateCardScore(for: _flashcard, id: _flashcardId)
            _selected.append(_scoredCard)
        }

        var _effectiveCount = _selected.count

        // trims the selection if it cannot fit within the time budget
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

    // calculates card score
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

        return ScoredCard(flashcard: flashcard, score: _score, urgency: _urgency, gap: _gap, stability: _stability, novelty: _novelty, flashcardId: id)
    }

    // calculates urgency
    private func calculateUrgency(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id,
              let _progress = flashcardSM2Progress[_id]
        else
        {
            // treats unknown cards as middle urgency
            return 0.5
        }

        // reads basic due information from the snapshot
        let _now: Double = Date().timeIntervalSince1970
        let _due: Double
        if let _value = (_progress as? [String: Any])?["nextDueAt"] as? Double
        {
            _due = _value
        }
        else
        {
            _due = 0.0
        }

        let _interval: Double
        if let _value = (_progress as? [String: Any])?["intervalDays"] as? Double
        {
            _interval = _value
        }
        else
        {
            _interval = 0.0
        }

        if _due <= _now
        {
            // pushes urgency up when overdue
            let _over = (_now - _due) / (24.0 * 3600.0)
            return min(1.0, 0.5 + (_over / 7))
        }
        else
        {
            // lowers urgency when the due date is still ahead
            let _days = (_due - _now) / (24.0 * 3600.0)
            return max(0.0, 0.5 - (_days / _interval))
        }
    }

    // calculates gap to target
    private func calculateGapToTarget(for flashcard: Flashcard, id: Int?) -> Double
    {
        let _pred = predictedSuccessProbability(for: flashcard)
        return abs(_pred - targetProbability)
    }

    // calculates stability
    private func calculateStability(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id
        else
        {
            return 0
        }
        guard let _progress = flashcardSM2Progress[_id]
        else
        {
            return 0
        }

        // normalises interval days into a 0 to 1 score
        let _interval: Double
        if let _value = (_progress as? [String: Any])?["intervalDays"] as? Double
        {
            _interval = _value
        }
        else
        {
            _interval = 0.0
        }
        return min(1.0, _interval / 365.0)
    }

    // calculates novelty
    private func calculateNovelty(for flashcard: Flashcard, id: Int?) -> Double
    {
        guard let _id = id
        else
        {
            return 1.0
        }
        guard let _progress = flashcardSM2Progress[_id]
        else
        {
            return 1.0
        }

        // scores higher when it has not been seen recently
        let _last: Double
        if let _value = (_progress as? [String: Any])?["lastReviewed"] as? Double
        {
            _last = _value
        }
        else
        {
            _last = 0.0
        }
        let _now = Date().timeIntervalSince1970
        let _days = (_now - _last) / (24 * 3600)
        return min(1.0, _days / 7.0)
    }

    // creates optimal sequence
    private func createOptimalSequence(from cards: [LadderCard]) -> [LadderCard]
    {

        // splits the batch into three simple sections
        let _total = cards.count
        let _firstCount = max(1, _total / 3)
        let _midCount = max(1, (_total - _firstCount) / 2)
        let _finalCount = _total - _firstCount - _midCount

        // pairs each card with its predicted success probability
        var _withProb: [(card: LadderCard, probability: Double)] = []

        for _card in cards
        {
            let _p = predictedSuccessProbability(for: _card.flashcard)
            _withProb.append((card: _card, probability: _p))
        }

        // sorts by how close each card is to the target probability
        _withProb.sort
        {
            abs($0.probability - targetProbability) < abs($1.probability - targetProbability)
        }

        let _first = Array(_withProb.prefix(_firstCount))
        let _midStart = _firstCount
        let _midEnd = _midStart + _midCount
        let _middle = Array(_withProb[_midStart..<_midEnd])
        let _final = Array(_withProb.suffix(_finalCount))

        // rebuilds the list using the new order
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

}
