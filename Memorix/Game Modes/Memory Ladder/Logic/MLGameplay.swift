import Foundation
import SwiftUI
import SQLite

extension MemoryLadder //OBJECTIVE GM-4.1
{
    // processes activate current card
    func activateCurrentCard()
    {
        timeRemaining = currentLevelData.timeLimit
        currentCardStartTime = Date()
        startTimer()
        generateAnswerOptions()
    }

    // generates multiple choice options for the current card
    private func generateAnswerOptions() //OBJECTIVE GM-4.3
    {
        guard let _currentCard = currentCard
        else
        {
            return
        }

        let _correctAnswer = _currentCard.flashcard.definition

        // collects possible wrong answers from the rest of the set
        var _wrongAnswers: [String] = []
        for _card in allAvailableCards
        {
            if _card.definition != _correctAnswer
            {
                _wrongAnswers.append(_card.definition)
            }
        }

        _wrongAnswers.shuffle()

        // builds four options from three wrong answers and the correct one
        var _fourOptions = Array(_wrongAnswers.prefix(3))
        _fourOptions.append(_correctAnswer)
        _fourOptions.shuffle()

        answerOptions = _fourOptions
        selectedAnswerIndex = nil
        isAnswerCorrect = nil
    }

    // starts the countdown timer
    func startTimer()
    {
        scheduleRoundTimer()
    }


    // resumes the countdown timer
    func resumeTimer()
    {
        scheduleRoundTimer()
    }

    // schedules the round timer for the current card
    private func scheduleRoundTimer() //OBJECTIVE GM-4.4
    {
        timer?.invalidate()
        isTimerRunning = false

        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true)
        {
            _ in
            if self.timeRemaining > 0
            {
                self.timeRemaining = max(0, self.timeRemaining - 0.5)
            }
            else
            {
                guard let _currentCard = self.currentCard
                else
                {
                    return
                }
                if !(_currentCard.isCorrect == nil)
                {
                    return
                }
                self.submitAnswer(isCorrect: false)
            }
        }

        isTimerRunning = true
    }

    // processes handle background
    func handleBackground() //OBJECTIVE GM-4.8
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

    // processes an answer and moves to the next card
    func submitAnswer(isCorrect: Bool? = nil)
    {
        guard let _card = currentCard
        else
        {
            return
        }

        timer?.invalidate()
        isTimerRunning = false

        // measures how long the user had this card for
        var _responseTime: TimeInterval = 0.0
        if let _startTime = currentCardStartTime
        {
            _responseTime = Date().timeIntervalSince(_startTime)
        }

        let _correct: Bool
        if let _value = isCorrect
        {
            _correct = _value
        }
        else
        {
            _correct = false
        }

        let _budgetMs = Int(currentLevelData.timeLimit * 1000)
        let _elapsedMs = Int(_responseTime * 1000)
        let _quality = sm2Quality(correct: _correct, elapsedMs: _elapsedMs, budgetMs: _budgetMs)

        var _currentCard = orderedBatch[currentCardIndex]

        // updates the difficulty using both speed and correctness
        let _adjustedDifficulty = calculateTimeAdjustedDifficulty(sm2Quality: _quality, responseTime: _responseTime, timeLimit: currentLevelData.timeLimit)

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
            // clears multiple choice state for the results screen
            selectedAnswerIndex = nil
            isAnswerCorrect = nil
            answerOptions = []

            // plays the end of round sound
            Sound.memoryLadderRoundComplete()

            // ends the round and saves it to the database
            Task
            {
                await endRound()
            }
        }
    }

    // handles a multiple choice tap
    func selectAnswerOption(index: Int)
    {

        selectedAnswerIndex = index

        guard let _currentCard = currentCard
        else
        {
            return
        }

        let _chosenAnswer = answerOptions[index]
        let _isCorrect = _chosenAnswer == _currentCard.flashcard.definition

        isAnswerCorrect = _isCorrect

        // auto advances after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3)
        {
            self.submitAnswer(isCorrect: _isCorrect)
            // clears selection state for the next tap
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

        if _totalCount > 0
        {
            roundScore = Double(_correctCount) / Double(_totalCount)
        }
        else
        {
            roundScore = 0
        }
    }


    // ends the round then decides the result regarding the next level
    func endRound() async //OBJECTIVE GM-4.5
    {
        let _summary = calculateRoundSummary()
        roundSummary = _summary
        roundResult = _summary.result
        let _levelUsed = currentLevel

        // promotes or demotes based on the round result
        if _summary.result == .promote
        {
            if currentLevel < LadderLevel.levels.count
            {
                currentLevel += 1
            }
        }
        else if _summary.result == .demote
        {
            if currentLevel > 1
            {
                currentLevel -= 1
            }
        }

        await persistRoundTransactionally(summary: _summary, levelUsed: _levelUsed)
    }


    // save round data
    func persistRoundTransactionally(summary: RoundSummary, levelUsed: Int) async
    {
        // prevent duplicate saves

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
                let _result = LadderSessionDao.shared.persistRoundTransactionally(userId: _userId, setId: _setId, level: levelUsed, summary: summary, cards: self.orderedBatch)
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
                // hides results when the save fails
            }
        }
    }


    // retries saving the last round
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

        await persistRoundTransactionally(summary: _summary, levelUsed: currentLevel)
    }


    // processes abort round
    func abortRound()
    {
        // avoids saving twice or aborting a finished session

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

        guard let _userId = sessionUserId
        else
        {
            return
        }
        guard let _setId = sessionSetId
        else
        {
            return
        }
        if !(_cardsAnswered > 0)
        {
            return
        }

        DatabaseManager.databaseQueue.async
        {
            _ = LadderSessionDao.shared.persistAbortedRound(userId: _userId, setId: _setId, level: self.currentLevel, cardsAnswered: _cardsAnswered, answeredCards: _answered)
        }
    }

    // processes handle rehabilitation
    private func handleRehabilitation(for card: LadderCard)
    {
        var _rehabCard = card
        _rehabCard.responseTime = nil
        _rehabCard.isCorrect = nil
        _rehabCard.sm2Quality = nil

        let _insertIdx = min(currentCardIndex + 2, orderedBatch.count - 1)
        orderedBatch.removeLast()
        orderedBatch.insert(_rehabCard, at: _insertIdx)
    }

    // calculates round summary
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

        let _accuracy: Double
        if _cardsAnswered > 0
        {
            _accuracy = Double(_cardsCorrect) / Double(_cardsAnswered)
        }
        else
        {
            _accuracy = 0
        }

        var _times: [Double] = []
        for _card in _answered
        {
            if let _time = _card.responseTime
            {
                _times.append(_time)
            }
        }
        var _sumTimes = 0.0
        for _time in _times
        {
            _sumTimes += _time
        }

        let _average: Double
        if _times.isEmpty
        {
            _average = 0
        }
        else
        {
            _average = _sumTimes / Double(_times.count)
        }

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
                _sumSquares += pow(_time - _average, 2)
            }
            let _variance = _sumSquares / Double(_times.count - 1)
            _std = sqrt(_variance)
        }

        let _timingScore = 1 - (_average / _budget)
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


        return RoundSummary(accuracy: _accuracy, averageResponseTime: _average, stdResponseTime: _std, compositeScore: _composite, result: _result, cardsAnswered: _cardsAnswered, cardsCorrect: _cardsCorrect, timeBudget: _budget)
    }

    // maps a result to an sm2 quality score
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


    // adjusts difficulty using answer speed
    func calculateTimeAdjustedDifficulty(sm2Quality: Int, responseTime: TimeInterval, timeLimit: TimeInterval) -> Double
    {

        // uses sm2 quality as the base difficulty
        let _baseDifficulty = Double(sm2Quality)

        // compares the response time to the time limit
        let _timeRatio = responseTime / timeLimit

        // limits how much speed can adjust the score
        let _maxAdjustment = 0.5

        //  linear adjustment
        let _timeAdjustment = -_maxAdjustment * _timeRatio

        // applies the adjustment to the base score
        let _adjustedDifficulty = _baseDifficulty + _timeAdjustment

        return max(1.0, min(5.0, _adjustedDifficulty))
    }

}
