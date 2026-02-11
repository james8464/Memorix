import Foundation
import SQLite


// card Loading Logic
func loadFlashcardReviewCards(setName: String, sessionUserId: Int?, sessionSetId: Int?, isReviewMode: Bool, onCardsLoaded: @escaping (_ cards: [(term: AttributedString, definition: AttributedString)], _ cardMedia: [(termPath: String?, defPath: String?)], _ sessionUserId: Int?, _ sessionSetId: Int?, _ sessionStarted: Bool) -> Void) //OBJECTIVE GM-1.1
{
    // helper for empty return
    func finishEmpty()
    {
        onCardsLoaded([], [], nil, nil, false)
    }

    guard let _setURL = UserSession.getSetURL(for: setName)
    else
    {
        finishEmpty()
        return
    }


    DispatchQueue.global(qos: .userInitiated).async
    {
        // return empty if database fails
        if (try? DatabaseManager.checkIfDatabaseExists()) == nil
        {
            DispatchQueue.main.async
            {
                finishEmpty()
            }
            return
        }


        var _finalUserId: Int? = sessionUserId
        var _finalSetId: Int? = sessionSetId
        var _sessionStarted = false

        if let _database = try? Connection(DatabaseManager.databaseURL.path)
        {
            do {
                _ = try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                _ = error
            }
            guard let _username = UserSession.currentUsername
            else
            {
                DispatchQueue.main.async
                {
                    onCardsLoaded([], [], nil, nil, false)
                }
                return
            }


            if let _userID = SetPersistence.databaseUserId(for: _username, database: _database)
            {
                var _setId: Int64 = 0
                let _setSQL =
                    """
                    SELECT id
                    FROM flashcard_sets
                    WHERE user_id=? AND file_path=?
                    LIMIT 1;
                    """

                let _setStatement = {
                    do {
                        return Optional(try _database.prepare(_setSQL, _userID, _setURL.path))
                    }
                    catch {
                        return nil
                    }
                }()
                if let _row = _setStatement?.makeIterator().next()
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

                if _setId != 0 && isReviewMode && _finalUserId == nil
                {
                    GameSessionTracker.shared.startSession(userId: _userID, setId: Int(_setId), mode: GameMode.flashcard)
                    _finalUserId = _userID
                    _finalSetId = Int(_setId)
                    _sessionStarted = true
                    print("[FlashcardReview] Session started for user=\(_userID) set=\(Int(_setId)) at \(ISO8601DateFormatter().string(from: Date()))")
                }
                else if _setId != 0
                {
                    _finalUserId = _userID
                    _finalSetId = Int(_setId)
                }
            }
        }

        let _loaded = MarkupParser.loadFlashcardsWithMarkupAndMedia(fileURL: _setURL)

        // convert to flashcard objects
        var _flashcardsForSelection: [Flashcard] = []
        for _tuple in _loaded
        {
            _flashcardsForSelection.append(Flashcard(term: String(_tuple.term.characters), definition: String(_tuple.definition.characters), termMediaPath: _tuple.termMediaPath, definitionMediaPath: _tuple.definitionMediaPath))
        }

        // order cards adaptively
        var _orderedCards = _loaded
        if let _userID = _finalUserId, let _setId = _finalSetId, _setId != 0
        {
            let _flashcardIdMapping = AdaptiveCardSelector.findFlashcardID(setId: _setId, flashcards: _flashcardsForSelection)
            let _flashcardSM2Progress = AdaptiveCardSelector.getSM2FlashcardData(userId: _userID, setId: _setId)

            // select cards by urgency
            let _selectedFlashcards = AdaptiveCardSelector.selectCards(flashcards: _flashcardsForSelection, flashcardIdMapping: _flashcardIdMapping, flashcardSM2Progress: _flashcardSM2Progress, count: _flashcardsForSelection.count, targetDifficulty: 0.7)

            // map Flashcard -> original tuple
            var _originalTuplesByContent: [String: (term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)] = [:]
            for _tuple in _loaded
            {
                let _key = "\(String(_tuple.term.characters))|\(String(_tuple.definition.characters))"
                _originalTuplesByContent[_key] = _tuple
            }

            // convert selected cards back to tuples
            var _convertedCards: [(term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)] = []
            for _flashcard in _selectedFlashcards
            {
                let _key = "\(_flashcard.plainTerm)|\(_flashcard.plainDefinition)"
                if let _original = _originalTuplesByContent[_key]
                {
                    _convertedCards.append(_original)
                }
                else
                {
                    _convertedCards.append((term: AttributedString(_flashcard.term), definition: AttributedString(_flashcard.definition), termMediaPath: _flashcard.termMediaPath, definitionMediaPath: _flashcard.definitionMediaPath))
                }
            }
            _orderedCards = _convertedCards
        }


        // collect media paths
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

        // preload all media
        MediaCache.shared.preloadMedia(paths: _allMediaPaths)

        DispatchQueue.main.async
        {
            var _cardTerms: [(AttributedString, AttributedString)] = []
            var _cardMedia: [(String?, String?)] = []
            for _card in _orderedCards
            {
                _cardTerms.append((_card.term, _card.definition))
                _cardMedia.append((_card.termMediaPath, _card.definitionMediaPath))
            }
            onCardsLoaded(_cardTerms, _cardMedia, _finalUserId, _finalSetId, _sessionStarted)
        }
    }
}
