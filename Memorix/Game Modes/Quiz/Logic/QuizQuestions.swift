import Foundation
import SwiftUI
import SQLite

// question flow
extension QuizViewModel
{
    // processes prepare questions
    func prepareQuestions() //OBJECTIVE GM-2.1, GM-2.2, GM-2.5
    {
        let _availableCards = session.cards

        if _availableCards.isEmpty
        {
            questionOrder = []
            userSelections = []
            answerCorrectness = []
            optionsForEachQuestion = []
            return
        }

        // uses shared adaptive ordering when session ids are ready
        var _orderedCards = _availableCards
        if let _userId = userId, setId > 0
        {
            let _setId = Int(setId)
            let _flashcardIdMapping = AdaptiveCardSelector.findFlashcardID(setId: _setId, flashcards: _availableCards)
            let _flashcardSM2Progress = AdaptiveCardSelector.getSM2FlashcardData(userId: _userId, setId: _setId)
            let _adaptiveCards = AdaptiveCardSelector.orderCards(flashcards: _availableCards, flashcardIdMapping: _flashcardIdMapping, flashcardSM2Progress: _flashcardSM2Progress, targetDifficulty: 0.7)
            if !_adaptiveCards.isEmpty
            {
                _orderedCards = _adaptiveCards
            }
        }
        questionOrder = _orderedCards

        // preload all media for selected questions
        var _allMediaPaths: [String] = []
        for _card in _orderedCards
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

        userSelections = Array(repeating: nil, count: questionOrder.count)
        answerCorrectness = Array(repeating: nil, count: questionOrder.count)
        optionsForEachQuestion = Array(repeating: nil, count: questionOrder.count)
        typedAnswers = Array(repeating: "", count: questionOrder.count)
    }

    // load the current question and create answer options
    func loadCurrentQuestion() //OBJECTIVE GM-2.3, GM-2.4
    {
        if questionOrder.isEmpty {return}

        guard currentQuestionIndex < questionOrder.count else
        {
            finishQuiz()
            return
        }


        let _question = questionOrder[currentQuestionIndex]
        currentQuestion = _question

        // determine answer mode for this question
        let _shouldUseTyped: Bool
        if session.allowTypedAnswers && session.allowMultipleChoice
        {
            // both are allowed, randomly choose between them
            _shouldUseTyped = Bool.random()
        }
        else if session.allowTypedAnswers
        {
            // only typed answers allowed
            _shouldUseTyped = true
        }
        else if session.allowMultipleChoice
        {
            // only multiple choice allowed
            _shouldUseTyped = false
        }
        else
        {
            // neither allowed (shouldn't happen, but fallback to typed)
            _shouldUseTyped = true
        }
        isTypedAnswerMode = _shouldUseTyped

        // restore previous selection if going back to a question
        if currentQuestionIndex < userSelections.count
        {
            if isTypedAnswerMode
            {
                typedAnswer = typedAnswers[currentQuestionIndex]
                selectedAnswerIndex = nil
            }
            else
            {
                selectedAnswerIndex = userSelections[currentQuestionIndex]
                typedAnswer = ""
            }
            isAnswerCorrect = answerCorrectness[currentQuestionIndex]
            // clear matchResult for already answered questions
            if answerCorrectness[currentQuestionIndex] != nil
            {
                matchResult = nil
                almostModalProcessed = true
            }
        }
        else
        {
            selectedAnswerIndex = nil
            // don't reset isAnswerCorrect for new questions - let it persist until user moves forward
            typedAnswer = ""
            // clear matchResult for new questions
            matchResult = nil
            almostModalProcessed = false
        }

        // use cached options or create new ones (only for multiple choice)
        if !isTypedAnswerMode
        {
            if currentQuestionIndex < optionsForEachQuestion.count,
               let _cachedOptions = optionsForEachQuestion[currentQuestionIndex]
            {
                answerOptions = _cachedOptions
            }
            else
            {
                let _allCards = session.cards
                let _correctAnswer = _question.plainDefinition

                // get wrong answers (distractors)
                var _wrongAnswers: [String] = []
                for _card in _allCards
                {
                    let _optional = _card.definition
                    let _clean = quizStripped(_optional).trimmingCharacters(in: .whitespacesAndNewlines)
                    if _clean != _correctAnswer
                    {
                        _wrongAnswers.append(_optional)
                    }
                }
                _wrongAnswers.shuffle()

                // create four options: 3 wrong + 1 correct
                var _fourOptions = Array(_wrongAnswers.prefix(3))
                _fourOptions.append(_question.definition)
                _fourOptions.shuffle()

                answerOptions = _fourOptions

                // cache the options
                if currentQuestionIndex < optionsForEachQuestion.count
                {
                    optionsForEachQuestion[currentQuestionIndex] = _fourOptions
                }
            }
        }
        else
        {
            answerOptions = []
        }
    }
}
