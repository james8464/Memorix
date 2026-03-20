import Foundation
import SQLite

// loads cards for tic tac toe
func loadTicTacToeCardsFromSet(setName: String) -> [Flashcard] //OBJECTIVE GM-5.1
{
    guard let _setURL = UserSession.getSetURL(for: setName)
    else
    {
        return []
    }

    let _cards = MarkupParser.loadFlashcardsFromJSON(fileURL: _setURL)
    var _allMediaPaths: [String] = []

    for _card in _cards
    {
        if let _termPath = _card.termMediaPath, !_termPath.isEmpty
        {
            _allMediaPaths.append(_termPath)
        }

        if let _definitionPath = _card.definitionMediaPath, !_definitionPath.isEmpty
        {
            _allMediaPaths.append(_definitionPath)
        }
    }

    MediaCache.shared.preloadMedia(paths: _allMediaPaths)

    return _cards
}

// gets one random flashcard
func getRandomTicTacToeFlashcard(setName: String) -> Flashcard?
{
    let _cards = loadTicTacToeCardsFromSet(setName: setName)

    if _cards.isEmpty
    {
        return nil
    }

    let _randomIndex = Int.random(in: 0..<_cards.count)
    return _cards[_randomIndex]
}


// question selection logic

func selectTicTacToeQuestion(position: TicTacToePosition, board: [[TicTacToeCellState]], currentPlayer: TicTacToePlayer, questionSelector: TTTQuestionSelector, flashcardIdMapping: [String: Int], flashcardSM2Progress: [Int: SM2Snapshot], userTheta: Double, allFlashcards: [Flashcard], excludedFlashcardIds: Set<Int> = [], onSelected: @escaping (Flashcard, Bool) -> Void) //OBJECTIVE GM-5.1
{
    _ = userTheta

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

    // choose candidate pool by board pressure
    let _selectedPool: [(flashcard: Flashcard, flashcardId: Int)]
    let _wasRemediationRequired: Bool

    // high value squares require remediation first
    if _tacticalScore >= 2 && !_remediationCandidates.isEmpty
    {
        _selectedPool = _remediationCandidates
        _wasRemediationRequired = true
    }
    else
    {
        _selectedPool = _allCandidates
        _wasRemediationRequired = false
    }

    // converts ttt snapshots into shared adaptive progress data
    var _adaptiveSm2Data: [Int: AdaptiveCardSelector.SM2FlashcardData] = [:]
    for (_flashcardId, _snapshot) in flashcardSM2Progress
    {
        _adaptiveSm2Data[_flashcardId] = AdaptiveCardSelector.SM2FlashcardData(nextDueAt: _snapshot.nextDueAt, intervalDays: Double(_snapshot.intervalDays), easeFactor: _snapshot.easeFactor, streak: 0, avgDifficulty: _snapshot.avgDifficulty)
    }

    // maps candidate tuples to flashcards for shared ordering
    var _candidateFlashcards: [Flashcard] = []
    for _candidate in _selectedPool
    {
        _candidateFlashcards.append(_candidate.flashcard)
    }

    let _selectedFlashcard = AdaptiveCardSelector.selectNextCard(flashcards: _candidateFlashcards, flashcardIdMapping: flashcardIdMapping, flashcardSM2Progress: _adaptiveSm2Data, excludedFlashcardIds: excludedFlashcardIds, targetDifficulty: 0.7)

    if let _flashcard = _selectedFlashcard
    {
        onSelected(_flashcard, _wasRemediationRequired)
        return
    }

    // fallback to random if adaptive selection fails
    var _fallbackCards: [Flashcard] = []
    for _flashcard in allFlashcards
    {
        if let _flashcardId = questionSelector.getFlashcardId(flashcard: _flashcard, mapping: flashcardIdMapping)
        {
            if excludedFlashcardIds.contains(_flashcardId)
            {
                continue
            }
        }
        _fallbackCards.append(_flashcard)
    }

    if let _fallbackCard = _fallbackCards.randomElement()
    {
        onSelected(_fallbackCard, false)
        return
    }
    if let _fallbackCard = allFlashcards.randomElement()
    {
        onSelected(_fallbackCard, false)
    }
}
