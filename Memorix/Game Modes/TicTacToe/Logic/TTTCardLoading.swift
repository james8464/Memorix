import Foundation
import SQLite


// card loading logic
func loadTicTacToeCardsFromSet(setName: String) -> [Flashcard] //OBJECTIVE GM-5.1
{
    guard let _setURL = UserSession.getSetURL(for: setName)
    else
    {
        return []
    }
    let _cards = MarkupParser.loadFlashcardsFromJSON(fileURL: _setURL)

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

    return _cards
}


// gets a random flashcard from the set
func getRandomTicTacToeFlashcard(setName: String) -> Flashcard?
{
    let _cards = loadTicTacToeCardsFromSet(setName: setName)
    let _randomIndex = Int.random(in: 0..<_cards.count)
    return _cards[_randomIndex]
}
