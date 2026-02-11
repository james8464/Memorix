import Foundation
import SQLite


// question selection logic

func selectTicTacToeQuestion(position: TicTacToePosition, board: [[TicTacToeCellState]], currentPlayer: TicTacToePlayer, questionSelector: TTTQuestionSelector, flashcardIdMapping: [String: Int], flashcardSM2Progress: [Int: SM2Snapshot], userTheta: Double, allFlashcards: [Flashcard], onSelected: @escaping (Flashcard, Bool) -> Void) //OBJECTIVE GM-5.1
{
    // calculate tactical score for this position
    let _tacticalScore = questionSelector.calculateTacticalScore(board: board, position: position, player: currentPlayer)

    // create flashcard-id tuples
    var _allCandidates: [(flashcard: Flashcard, flashcardId: Int)] = []
    for _flashcard in allFlashcards
    {
        if let _flashcardId = questionSelector.getFlashcardId(flashcard: _flashcard, mapping: flashcardIdMapping)
        {
            _allCandidates.append((flashcard: _flashcard, flashcardId: _flashcardId))
        }
    }


    // get remediation cards
    let _remediationCandidates = questionSelector.getRemediationCards(allCards: _allCandidates, sm2Data: flashcardSM2Progress)

    // determine question selection strategy
    let _selectedCandidate: (flashcard: Flashcard, flashcardId: Int)?
    let _wasRemediationRequired: Bool

    // high value squares require remediation first
    if _tacticalScore >= 2 && !_remediationCandidates.isEmpty
    {
        // remediation mode select from struggle cards
        _selectedCandidate = questionSelector.selectFlashcard(candidates: _remediationCandidates, sm2Data: flashcardSM2Progress, userTheta: userTheta, targetP: 0.55)
        _wasRemediationRequired = true
    }
    else
    {
        // normal adaptive selection based on tactical score
        let targetP = questionSelector.tacticalScoreToTargetP(tacticalScore: _tacticalScore)
        _selectedCandidate = questionSelector.selectFlashcard(candidates: _allCandidates, sm2Data: flashcardSM2Progress, userTheta: userTheta, targetP: targetP)
        _wasRemediationRequired = false
    }

    // fallback to random if adaptive selection fails
    if let candidate = _selectedCandidate
    {
        onSelected(candidate.flashcard, _wasRemediationRequired)
    }
    else
    {
        // try to get a random flashcard from the loaded set
        if !allFlashcards.isEmpty
        {
            let _randomIndex = Int.random(in: 0..<allFlashcards.count)
            onSelected(allFlashcards[_randomIndex], false)
        }
    }
}
