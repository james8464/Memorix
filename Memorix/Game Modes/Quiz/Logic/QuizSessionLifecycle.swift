import Foundation
import SwiftUI
import SQLite


// navigation
extension QuizViewModel //OBJECTIVE GM-2.1
{
    // processes go forward
    func goForward()
    {
        if isTypedAnswerMode
        {
            // must have submitted an answer before advancing
        }
        else
        {
        }

        // reset answer state before moving to next question
        isAnswerCorrect = nil
        // clear matchResult and related state to prevent popup from showing on next question
        matchResult = nil
        userAnswer = ""
        correctAnswer = ""
        almostModalProcessed = false

        currentQuestionIndex += 1

        if currentQuestionIndex >= questionOrder.count
        {
            finishQuiz()
            return
        }

        loadCurrentQuestion()
    }


    // move to the previous question
    func goBack()
    {

        currentQuestionIndex -= 1
        loadCurrentQuestion()
    }

    // session management

    private func commitSession()
    {

        // resolve userId and setId
        var _resolvedUserId: Int = 0
        if let _value = userId
        {
            _resolvedUserId = _value
        }
        var _resolvedSetId: Int64 = setId
        if _resolvedUserId == 0 || _resolvedSetId == 0
        {
            if let _username = UserSession.currentUsername
            {
                do {
                    _ = try DatabaseManager.checkIfDatabaseExists()
                }
                catch {
                    _ = error
                }
                let _optionalDatabase = {
                    do {
                        return Optional(try Connection(DatabaseManager.databaseURL.path))
                    }
                    catch {
                        return nil
                    }
                }()
                if _optionalDatabase == nil
                {
                    return
                }
                guard let _database = _optionalDatabase
                else
                {
                    return
                }
                do {
                    _ = try _database.run("PRAGMA foreign_keys = ON;")
                }
                catch {
                    _ = error
                }
                let userSQL =
                    """
                    SELECT id
                    FROM users
                    WHERE username = ?
                    LIMIT 1;
                    """

                let _userStatement = {
                    do {
                        return Optional(try _database.prepare(userSQL, _username))
                    }
                    catch {
                        return nil
                    }
                }()
                if let _row = _userStatement?.makeIterator().next()
                {
                    if let _id = _row[0] as? Int64
                    {
                        _resolvedUserId = Int(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _resolvedUserId = _id
                    }
                }
                if _resolvedUserId != 0 && _resolvedSetId == 0
                {
                    if let _setURL = UserSession.getSetURL(for: session.setName)
                    {
                        let setSQL =
                            """
                            SELECT id
                            FROM flashcard_sets
                            WHERE user_id = ? AND file_path = ?
                            LIMIT 1;
                            """

                        let _setStatement = {
                            do {
                                return Optional(try _database.prepare(setSQL, _resolvedUserId, _setURL.path))
                            }
                            catch {
                                return nil
                            }
                        }()
                        if let _row = _setStatement?.makeIterator().next()
                        {
                            if let _id = _row[0] as? Int64
                            {
                                _resolvedSetId = _id
                            }
                            else if let _id = _row[0] as? Int
                            {
                                _resolvedSetId = Int64(_id)
                            }
                        }
                    }
                    if _resolvedSetId == 0
                    {
                        let byNameSQL =
                            """
                            SELECT id
                            FROM flashcard_sets
                            WHERE user_id = ? AND name = ?
                            LIMIT 1;
                            """

                        let _byNameStatement = {
                            do {
                                return Optional(try _database.prepare(byNameSQL, _resolvedUserId, self.session.setName))
                            }
                            catch {
                                return nil
                            }
                        }()
                        if let _row = _byNameStatement?.makeIterator().next()
                        {
                            if let _id = _row[0] as? Int64
                            {
                                _resolvedSetId = _id
                            }
                            else if let _id = _row[0] as? Int
                            {
                                _resolvedSetId = Int64(_id)
                            }
                        }
                    }
                }
            }
        }

        let _optionalDatabase2 = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase2 == nil
        {
            return
        }
        guard let _database = _optionalDatabase2
        else
        {
            return
        }
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        for (_questionIndex, _question) in questionOrder.enumerated()
        {
            var _processed = false

            // check for typed answer
            if _questionIndex < typedAnswers.count && !typedAnswers[_questionIndex].isEmpty
            {
                let _isCorrect: Bool
                if _questionIndex < answerCorrectness.count
                {
                    if let _value = answerCorrectness[_questionIndex]
                    {
                        _isCorrect = _value
                    }
                    else
                    {
                        _isCorrect = false
                    }
                }
                else
                {
                    _isCorrect = false
                }
                let _score: Score
                if _isCorrect
                {
                    _score = .good
                }
                else
                {
                    _score = .blackout
                }

                if let _flashcardId = ensureFlashcardId(for: _question)
                {
                    let _evaluation = Evaluation(score: _score)
                    scheduler.updateProgress(database: _database, for: Int(_flashcardId), userId: _resolvedUserId, evaluation: _evaluation)
                    _processed = true
                }
            }

            // check for multiple choice selection
            if !_processed && _questionIndex < userSelections.count,
               let _selectedIndex = userSelections[_questionIndex]
            {
                let _options: [String]?
                if _questionIndex < optionsForEachQuestion.count
                {
                    _options = optionsForEachQuestion[_questionIndex]
                }
                else
                {
                    _options = nil
                }

                let _selectedAnswer: String?
                if let _options = _options, _options.indices.contains(_selectedIndex)
                {
                    _selectedAnswer = _options[_selectedIndex]
                }
                else
                {
                    _selectedAnswer = nil
                }

                let _isCorrect: Bool
                if let _selectedAnswer = _selectedAnswer
                {
                    _isCorrect = quizStripped(_selectedAnswer).trimmingCharacters(in: .whitespacesAndNewlines) == _question.plainDefinition
                }
                else
                {
                    _isCorrect = false
                }

                let _score: Score
                if _isCorrect
                {
                    _score = .good
                }
                else
                {
                    _score = .blackout
                }

                if let _flashcardId = ensureFlashcardId(for: _question)
                {
                    let _evaluation = Evaluation(score: _score)
                    scheduler.updateProgress(database: _database, for: Int(_flashcardId), userId: _resolvedUserId, evaluation: _evaluation)
                }
            }
        }


        if !sessionEnded
        {
            let _startedISO = ISO8601DateFormatter().string(from: sessionStartTime)
            let _endedISO = ISO8601DateFormatter().string(from: Date())
            let _durationSec = Int(Date().timeIntervalSince(sessionStartTime))

            let _totalQuestions = questionOrder.count
            var _correctCount = 0
            for _value in answerCorrectness
            {
                if _value == true
                {
                    _correctCount += 1
                }
            }
            var _typedCount = 0
            for _text in typedAnswers
            {
                if !_text.isEmpty
                {
                    _typedCount += 1
                }
            }
            var _usedMC = false
            for _sel in userSelections
            {
                if _sel != nil
                {
                    _usedMC = true
                }
            }
            let _usedTyped = _typedCount > 0
            let _mode: String
            if _usedMC && _usedTyped
            {
                _mode = "mixed"
            }
            else if _usedTyped
            {
                _mode = "typed"
            }
            else
            {
                _mode = "multiple_choice"
            }
            let _almostAccepted = 0

	            _ = QuizSessionDAO.shared.insertSessionWithConnection(database: _database, userId: _resolvedUserId, setId: Int(_resolvedSetId), startedAtISO: _startedISO, endedAtISO: _endedISO, durationSec: _durationSec, questionsTotal: _totalQuestions, questionsCorrect: _correctCount, mode: _mode, almostAccepted: _almostAccepted, typedAnswers: _typedCount)

            GameSessionTracker.shared.endSessionWithConnection(database: _database, userId: _resolvedUserId, setId: Int(_resolvedSetId), mode: GameMode.quiz)
            sessionEnded = true
        }
    }


    // mark the quiz as finished and show results
    func finishQuiz()
    {
        commitSession()

        showSummary = true
        showBasicSummary()

        Sound.flashcardReviewComplete()
    }

    // summary management

    private func loadAndPresentSummary()
    {
        guard let _userId = userId, setId != 0 else
        {
            showBasicSummary()
            return
        }

        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            showBasicSummary()
            return
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            showBasicSummary()
            return
        }
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        var _totalAttempts: Int = 0
        var _correctAttempts: Int = 0
        var _averageDifficulty: Double = 0.0
        var _sessionsCountQuiz: Int = 0
        var _averageTimeTakenQuiz: Double = 0.0

        let _sql =
            """
            SELECT total_attempts, correct_attempts, avg_difficulty, sessions_count_quiz, avg_time_taken_quiz
            FROM set_progress
            WHERE user_id = ? AND set_id = ?
            LIMIT 1;
            """

        let _statement = {
            do {
                return Optional(try _database.prepare(_sql, _userId, self.setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _statement?.makeIterator().next()
        {
            if let _total = _row[0] as? Int64
            {
                _totalAttempts = Int(_total)
            }
            else if let _total = _row[0] as? Int
            {
                _totalAttempts = _total
            }

            if let _correct = _row[1] as? Int64
            {
                _correctAttempts = Int(_correct)
            }
            else if let _correct = _row[1] as? Int
            {
                _correctAttempts = _correct
            }


            if let _diff = _row[2] as? Double
            {
                _averageDifficulty = _diff
            }
            else if let _diff = _row[2] as? Int64
            {
                _averageDifficulty = Double(_diff)
            }
            else if let _diff = _row[2] as? Int
            {
                _averageDifficulty = Double(_diff)
            }


            if let _sessions = _row[3] as? Int64
            {
                _sessionsCountQuiz = Int(_sessions)
            }
            else if let _sessions = _row[3] as? Int
            {
                _sessionsCountQuiz = _sessions
            }


            if let _average = _row[4] as? Double
            {
                _averageTimeTakenQuiz = _average
            }
            else if let _average = _row[4] as? Int64
            {
                _averageTimeTakenQuiz = Double(_average)
            }
            else if let _average = _row[4] as? Int
            {
                _averageTimeTakenQuiz = Double(_average)
            }
        }

        let _percentCorrect: Double
        if _totalAttempts > 0
        {
            _percentCorrect = Double(_correctAttempts) / Double(_totalAttempts)
        }
        else
        {
            _percentCorrect = 0.0
        }

        DispatchQueue.main.async
        {
            self.summaryData = QuizSummary(totalReviewed: _totalAttempts, percentCorrect: _percentCorrect, averageDifficulty: _averageDifficulty, sessionsCountQuiz: _sessionsCountQuiz, avgTimeTakenQuiz: _averageTimeTakenQuiz)
            self.showSummary = true
        }
    }

    // processes show basic summary
    private func showBasicSummary()
    {
        DispatchQueue.main.async
        {
            let _totalReviewed = min(self.session.totalQuestions, self.currentQuestionIndex)
            let _percentCorrect: Double
            if self.currentQuestionIndex > 0
            {
                _percentCorrect = Double(self.score) / Double(_totalReviewed)
            }
            else
            {
                _percentCorrect = 0.0
            }

            // estimate average difficulty from answers
            let _averageDifficulty: Double
            if _totalReviewed > 0
            {
                _averageDifficulty = (Double(self.score) * 4.0 + Double(_totalReviewed - self.score) * 1.0) / Double(_totalReviewed)
            }
            else
            {
                _averageDifficulty = 0.0
            }

            // count cards scheduled for tomorrow (all cards with correct answers get 1-day interval)
            let _scheduledTomorrow = self.score

            self.summaryData = QuizSummary(totalReviewed: _totalReviewed, percentCorrect: _percentCorrect, averageDifficulty: _averageDifficulty, sessionsCountQuiz: _scheduledTomorrow, avgTimeTakenQuiz: 0.0)
            self.showSummary = true
        }
    }
}
