import Foundation
import SQLite

// answer evaluation logic

func evaluateTicTacToeAnswer(userAnswer: String, question: Flashcard, position: TicTacToePosition, board: [[TicTacToeCellState]], currentPlayer: TicTacToePlayer, questionSelector: TTTQuestionSelector, flashcardIdMapping: [String: Int], flashcardSM2Progress: [Int: SM2Snapshot], userTheta: Double, wasRemediationRequired: Bool, responseTime: TimeInterval, gameMode: TicTacToeGameMode, onResult: @escaping (EvaluationResult, TTTMove?, Bool) -> Void)
{
    let _userAnswerTrimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
    let _correctAnswer = question.plainDefinition


    // use semantic similarity for answer evaluation
    let _result = ManualEvaluator.evaluate(userAnswer: _userAnswerTrimmed, storedAnswers: [_correctAnswer])

    // get flashcard ID for tracking
    let _flashcardId = questionSelector.getFlashcardId(flashcard: question, mapping: flashcardIdMapping)

    // calculate tactical score for this position
    let _tacticalScore = questionSelector.calculateTacticalScore(board: board, position: position, player: currentPlayer)

    // track answered question for database updates
    let _shouldTrackQuestion = (gameMode == .playerVsComputer) ||
        (gameMode == .playerVsPlayer && currentPlayer == .x)

    var move: TTTMove? = nil
    if _shouldTrackQuestion
    {
        let isCorrect = _result.decision == .correct
        move = TTTMove(position: position, flashcardId: _flashcardId, isCorrect: isCorrect, responseTime: responseTime, tacticalScore: _tacticalScore, predictedP: _flashcardId.flatMap { flashcardSM2Progress[$0] }.map { questionSelector.predictedProbability(theta: userTheta, difficulty: $0.avgDifficulty) }, targetP: wasRemediationRequired ? 0.55 : questionSelector.tacticalScoreToTargetP(tacticalScore: _tacticalScore))
    }


    onResult(_result, move, _shouldTrackQuestion)
}

// creates tttmove for almost answer
func createTTTMoveForAlmostAnswer(question: Flashcard, position: TicTacToePosition, board: [[TicTacToeCellState]], currentPlayer: TicTacToePlayer, questionSelector: TTTQuestionSelector, flashcardIdMapping: [String: Int], flashcardSM2Progress: [Int: SM2Snapshot], userTheta: Double, wasRemediationRequired: Bool, responseTime: TimeInterval, gameMode: TicTacToeGameMode, isAccepted: Bool) -> (move: TTTMove?, shouldTrack: Bool)
{
    // get flashcard ID for tracking
    let _flashcardId = questionSelector.getFlashcardId(flashcard: question, mapping: flashcardIdMapping)

    // calculate tactical score for this position
    let _tacticalScore = questionSelector.calculateTacticalScore(board: board, position: position, player: currentPlayer)

    let move = TTTMove(position: position, flashcardId: _flashcardId, isCorrect: isAccepted, responseTime: responseTime, tacticalScore: _tacticalScore, predictedP: _flashcardId.flatMap { flashcardSM2Progress[$0] }.map { questionSelector.predictedProbability(theta: userTheta, difficulty: $0.avgDifficulty) }, targetP: wasRemediationRequired ? 0.55 : questionSelector.tacticalScoreToTargetP(tacticalScore: _tacticalScore))

    return (move, true)
}
