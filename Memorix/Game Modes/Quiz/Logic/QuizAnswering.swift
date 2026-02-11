import Foundation
import SwiftUI
import SQLite


// answer handling
extension QuizViewModel
{
    // processes select option
    func selectOption(index: Int)
    {

        selectedAnswerIndex = index

        if let _question = currentQuestion
        {
            let _chosenAnswer = answerOptions[index]
            let _isCorrect = quizStripped(_chosenAnswer).trimmingCharacters(in: .whitespacesAndNewlines) == _question.plainDefinition

            isAnswerCorrect = _isCorrect

            // save the selection and correctness
            if currentQuestionIndex < userSelections.count
            {
                userSelections[currentQuestionIndex] = index
                answerCorrectness[currentQuestionIndex] = _isCorrect
            }

            // update score if correct
            if _isCorrect
            {
                score += 1
                Sound.correctAnswerQuiz()
            }
            else
            {
                Sound.wrongAnswerQuiz()
            }
        }
    }

    // handle typed answer submission
    func submitTypedAnswer() //OBJECTIVE GM-2.6, GM-2.8
    {

        // prevent multiple submissions

        if let _question = currentQuestion
        {
            let _userAnswerTrimmed = typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
            let _correctAnswerTrimmed = _question.plainDefinition

            // store for almost modal display
            userAnswer = _userAnswerTrimmed
            correctAnswer = _correctAnswerTrimmed

            // use semantic similarity for answer evaluation
            let _result = ManualEvaluator.evaluate(userAnswer: _userAnswerTrimmed, storedAnswers: [_correctAnswerTrimmed])
            matchResult = _result

            // handle different evaluation results
            switch _result.decision
            {
            case .correct:
                isAnswerCorrect = true

                // update score
                score += 1
                Sound.correctAnswerQuiz()

            case .almost:
                // show blocking modal for user to Accept/Reject
                isAnswerCorrect = nil
                almostModalProcessed = false
                return

            case .incorrect:
                isAnswerCorrect = false
                // reset AI verification when answer is marked incorrect
                aiVerificationResult = nil
                Sound.wrongAnswerQuiz()
            }

            // save the typed answer and correctness immediately
            if currentQuestionIndex < typedAnswers.count
            {
                typedAnswers[currentQuestionIndex] = typedAnswer
                answerCorrectness[currentQuestionIndex] = isAnswerCorrect
            }
        }
    }


    // almost correct modal
    func acceptAlmostAnswer() //OBJECTIVE GM-2.7
    {

        // treat as correct
        isAnswerCorrect = true
        score += 1
        almostModalProcessed = true

        // clear matchResult to prevent popup from showing on next question
        matchResult = nil
        userAnswer = ""
        correctAnswer = ""

        Sound.correctAnswerQuiz()

        // save the typed answer and correctness
        if currentQuestionIndex < typedAnswers.count
        {
            typedAnswers[currentQuestionIndex] = typedAnswer
            answerCorrectness[currentQuestionIndex] = true
        }
    }

    // processes reject almost answer
    func rejectAlmostAnswer() //OBJECTIVE GM-2.7
    {

        // treat as incorrect
        isAnswerCorrect = false
        almostModalProcessed = true

        // clear matchResult to prevent popup from showing on next question
        matchResult = nil
        userAnswer = ""
        correctAnswer = ""

        Sound.wrongAnswerQuiz()

        // save the typed answer and correctness
        if currentQuestionIndex < typedAnswers.count
        {
            typedAnswers[currentQuestionIndex] = typedAnswer
            answerCorrectness[currentQuestionIndex] = false
        }
    }
}
