import Foundation
import SQLite

// MARK: - Navigation Logic

// check previous navigation
func canNavigateToPrevious(currentIndex: Int, cardCount: Int) -> Bool
{
    return cardCount > 0 && currentIndex > 0
}

// check next navigation
func canNavigateToNext(currentIndex: Int, cardCount: Int, isCurrentCardSelected: Bool) -> Bool
{
    return cardCount > 0 && isCurrentCardSelected
}

// calculate next card index
func calculateNextCardIndex(currentIndex: Int, cardCount: Int) -> Int?
{
    guard cardCount > 0, currentIndex < cardCount - 1 else
    {
        return nil
    }
    return currentIndex + 1
}

// calculate previous card index
func calculatePreviousCardIndex(currentIndex: Int) -> Int?
{
    guard currentIndex > 0 else
    {
        return nil
    }
    return currentIndex - 1
}

// check all cards scored
func areAllCardsScored(selections: [Score?]) -> Bool
{
    return selections.allSatisfy { $0 != nil }
}

// check last card
func isLastCard(currentIndex: Int, cardCount: Int) -> Bool
{
    return cardCount > 0 && currentIndex == cardCount - 1
}

// MARK: - Score Selection Logic

// select score for card
func selectScoreForCard(score: Score, at index: Int, selections: inout [Score?], cardCount: Int)
{
    guard cardCount > 0, index >= 0, index < cardCount else
    {
        return
    }
    if selections.count != cardCount
    {
        selections = Array(repeating: nil, count: cardCount)
    }
    guard selections.indices.contains(index) else
    {
        return
    }
    selections[index] = score
}

// MARK: - Session Summary Logic

// calculate session summary
func calculateSessionSummary(scores: [Score]) -> (totalReviewed: Int, percentCorrect: Double, averageDifficulty: Double, scheduledTomorrow: Int)
{
    let _totalReviewed = scores.count
    var _correctCount = 0
    for _score in scores
    {
        if _score == .good || _score == .perfect || _score == .hard
        {
            _correctCount += 1
        }
    }
    let _percentCorrect = _totalReviewed > 0 ? Double(_correctCount) / Double(_totalReviewed) : 0.0
    
    // calculate average difficulty
    let _avgDiff: Double
    if _totalReviewed > 0
    {
        var _diffSum = 0.0
        for _score in scores
        {
            switch _score
            {
            case .perfect:
                _diffSum += 5.0
            case .good:
                _diffSum += 4.0
            case .hard:
                _diffSum += 3.0
            case .blackout:
                _diffSum += 1.0
            case .nearMiss:
                _diffSum += 2.0
            }
        }
        _avgDiff = _diffSum / Double(_totalReviewed)
    }
    else
    {
        _avgDiff = 0.0
    }
    
    // count scheduled for tomorrow 
    let _tomorrowCount = _totalReviewed  // all cards scheduled
    
    return (
        totalReviewed: _totalReviewed,
        percentCorrect: _percentCorrect,
        averageDifficulty: _avgDiff,
        scheduledTomorrow: _tomorrowCount
    )
}

// MARK: - Progress Update Logic

// update flashcard progress
func updateFlashcardProgress(
    flashcard: (term: String, definition: String),
    quality: Int,
    setName: String
)
{
    guard let _root = UserSession.getCurrentUserRoot() else
    {
        return
    }
    let _plainTerm = MarkupParser.stripMarkup(flashcard.term)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    let _plainDef = MarkupParser.stripMarkup(flashcard.definition)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !_plainTerm.isEmpty, !_plainDef.isEmpty else
    {
        return
    }
    guard let _setURL = AllSetsActions.findSetFileURL(named: setName, under: _root) else
    {
        return
    }

    DispatchQueue.global(qos: .userInitiated).async
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        _ = try? _db.run("PRAGMA foreign_keys = ON;")

        // resolve user id
        guard let _username = UserSession.currentUsername,
              let _userId = SetPersistence.dbUserId(for: _username, db: _db) else
        {
            return
        }
        
        var _setId: Int64 = 0
        let _setSQL = "SELECT id\nFROM flashcard_sets\nWHERE user_id=? AND file_path=?\nLIMIT 1;"
        let _setStmt = try? _db.prepare(_setSQL, _userId, _setURL.path)
        if let _row = _setStmt?.makeIterator().next()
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
        guard _setId != 0 else
        {
            return
        }

        var _flashcardId: Int64 = 0
        let _findFlashSQL = "SELECT id\nFROM flashcards\nWHERE set_id=? AND term=? AND definition=?\nLIMIT 1;"
        let _findStmt = try? _db.prepare(_findFlashSQL, _setId, _plainTerm, _plainDef)
        if let _row = _findStmt?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _flashcardId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _flashcardId = Int64(_id)
            }
        }
        
        if _flashcardId == 0
        {
            let _nextFlashId = DatabaseManager.nextAvailableId(db: _db, table: "flashcards") ?? 1
            let _insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            do
            {
                try _db.run(_insFlash, _nextFlashId, _setId, _plainTerm, _plainDef)
                _flashcardId = Int64(_nextFlashId)
            }
            catch
            {
                return
            }
        }
        guard _flashcardId != 0 else
        {
            return
        }

        // update progress
        DatabaseOperations.updateFlashcardProgress(
            userId: Int64(_userId),
            flashcardId: _flashcardId,
            quality: quality
        )
    }
}

// MARK: - Session Commit Logic

// commit session results
func commitFlashcardReviewSession(
    cards: [(term: AttributedString, definition: AttributedString)],
    selections: [Score?],
    sessionStartTime: Date?,
    setName: String,
    onComplete: @escaping ([Score]) -> Void
)
{
    guard !cards.isEmpty else
    {
        return
    }
    guard let _setURL = UserSession.getSetURL(for: setName) else
    {
        return
    }
    let _chosenScores: [Score] = selections.compactMap { $0 }
    DispatchQueue.global(qos: .userInitiated).async
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        _ = try? _db.run("PRAGMA foreign_keys = ON;")

        func _dbUserId(for _username: String, db: Connection?) -> Int?
        {
            return SetPersistence.dbUserId(for: _username, db: db)
        }
        guard let _username = UserSession.currentUsername,
              let _userId = _dbUserId(for: _username, db: _db) else
        {
            return
        }

        var _setId: Int64 = 0
        let _setSQL = "SELECT id\nFROM flashcard_sets\nWHERE user_id=? AND file_path=?\nLIMIT 1;"
        let _setStmt = try? _db.prepare(_setSQL, _userId, _setURL.path)
        if let _row = _setStmt?.makeIterator().next()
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
        guard _setId != 0 else
        {
            return
        }

        if let _start = sessionStartTime
        {
            let _dur = Date().timeIntervalSince(_start)
            print("[FlashcardReview] Committing session. user=\(_userId) set=\(Int(_setId)) duration=\(String(format: "%.2f", _dur))s")
        }
        else
        {
            print("[FlashcardReview] Committing session. user=\(_userId) set=\(Int(_setId)) duration=unknown (no sessionStartTime)")
        }

        let _scheduler = SM2Scheduler()
        for (_index, _pair) in cards.enumerated()
        {
            guard _index < selections.count, let _score = selections[_index] else
            {
                continue
            }
            let _rawTerm = String(_pair.term.characters)
            let _rawDef = String(_pair.definition.characters)
            let _plainTerm = MarkupParser.stripMarkup(_rawTerm).trimmingCharacters(in: .whitespacesAndNewlines)
            let _plainDef = MarkupParser.stripMarkup(_rawDef).trimmingCharacters(in: .whitespacesAndNewlines)
            if _plainTerm.isEmpty || _plainDef.isEmpty
            {
                continue
            }

            var _flashcardId: Int64 = 0

            // find existing flashcard
            let _findFlashSQL = "SELECT id\nFROM flashcards\nWHERE set_id=? AND term=? AND definition=?\nLIMIT 1;"
            let _findStmt = try? _db.prepare(_findFlashSQL, _setId, _plainTerm, _plainDef)
            if let _row = _findStmt?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _flashcardId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardId = Int64(_id)
                }
            }

// if not found, create new flashcard.
            if _flashcardId == 0
            {
                let _nextFlashId = DatabaseManager.nextAvailableId(db: _db, table: "flashcards") ?? 1
                let _insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
                do
                {
                    try _db.run(_insFlash, _nextFlashId, _setId, _plainTerm, _plainDef)
                    _flashcardId = Int64(_nextFlashId)
                }
                catch
                {
                    // continue without flashcard ID
                }
            }

            // update progress
            if _flashcardId != 0
            {
                _scheduler.updateProgressWithConnection(
                    db: _db,
                    for: Int(_flashcardId),
                    userId: _userId,
                    evaluation: Evaluation(score: _score)
                )
            }
        }

        // save session summary
        let _startedISO = sessionStartTime.map
        {
            ISO8601DateFormatter().string(from: $0)
        } ?? ISO8601DateFormatter().string(from: Date())
        let _endedISO = ISO8601DateFormatter().string(from: Date())
        let _durationSec = sessionStartTime.map
        {
            Int(Date().timeIntervalSince($0))
        }
        let _reviewed = _chosenScores.count
        var _correct = 0
        for _score in _chosenScores
        {
            if _score == .perfect || _score == .good || _score == .hard
            {
                _correct += 1
            }
        }
        let _incorrect = _reviewed - _correct
        // average difficulty
        let _avgDifficulty: Double =
        {
            guard _reviewed > 0 else
            {
                return 0.0
            }
            var _sum = 0.0
            for _s in _chosenScores
            {
                switch _s
                {
                case .perfect:
                    _sum += 5.0
                case .good:
                    _sum += 4.0
                case .hard:
                    _sum += 3.0
                case .nearMiss:
                    _sum += 2.0
                case .blackout:
                    _sum += 1.0
                }
            }
            return _sum / Double(_reviewed)
        }()
        let _scheduledTomorrow = _reviewed // per summary assumptions
        FRSessionDAO.shared.insertSessionWithConnection(
            db: _db,
            userId: _userId,
            setId: Int(_setId),
            startedAtISO: _startedISO,
            endedAtISO: _endedISO,
            durationSec: _durationSec,
            cardsReviewed: _reviewed,
            correct: _correct,
            incorrect: _incorrect,
            avgDifficulty: _avgDifficulty,
            scheduledTomorrow: _scheduledTomorrow
        )

         // end session tracking
        GameSessionTracker.shared.endSessionWithConnection(
            db: _db,
            userId: _userId,
            setId: Int(_setId),
            mode: GameMode.flashcard
        )

        DispatchQueue.main.async
        {
            onComplete(_chosenScores)
        }
    }
}

// MARK: - Summary Computation Logic

// compute session summary
func computeSessionSummaryFromDatabase(userId: Int, setId: Int, onComplete: @escaping (Int, Double, Double, Int) -> Void)
{
    var _totalReviewed: Int = 0
    var _correctReviewed: Int = 0
    var _avgDifficulty: Double = 0.0
    var _tomorrowCount: Int = 0

    do
    {
        _ = try DatabaseManager.ensureDatabaseExists()
    }
    catch
    {
        DispatchQueue.main.async
        {
            onComplete(0, 0.0, 0.0, 0)
        }
        return
    }
    guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
    {
        DispatchQueue.main.async
        {
            onComplete(0, 0.0, 0.0, 0)
        }
        return
    }
    _ = try? _db.run("PRAGMA foreign_keys = ON;")

    let _aggSQL = "SELECT total_attempts, correct_attempts, avg_difficulty\nFROM set_progress\nWHERE user_id=? AND set_id=?\nLIMIT 1;"
    let _aggStmt = try? _db.prepare(_aggSQL, userId, setId)
    if let _row = _aggStmt?.makeIterator().next()
    {
        if let _total = _row[0] as? Int64
        {
            _totalReviewed = Int(_total)
        }
        else if let _total = _row[0] as? Int
        {
            _totalReviewed = _total
        }
        
        if let _correct = _row[1] as? Int64
        {
            _correctReviewed = Int(_correct)
        }
        else if let _correct = _row[1] as? Int
        {
            _correctReviewed = _correct
        }
        
        if let _avg = _row[2] as? Double
        {
            _avgDifficulty = _avg
        }
        else if let _avg = _row[2] as? Int64
        {
            _avgDifficulty = Double(_avg)
        }
        else if let _avg = _row[2] as? Int
        {
            _avgDifficulty = Double(_avg)
        }
    }

// get all flashcard IDs for this set
    var _flashcardIds: [Int64] = []
    let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
    if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId)
    {
        for _row in _stmt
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
    
// count cards due tomorrow.
    let _tomorrowDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    let _tomorrowStr = ISO8601DateFormatter().string(from: _tomorrowDate)
    let _tomorrowDateOnly = String(_tomorrowStr.prefix(10))
    
    for _flashcardId in _flashcardIds
    {
        let _getDueSQL = "SELECT next_due_at\nFROM flashcard_progress\nWHERE user_id=? AND flashcard_id=?\nLIMIT 1;"
        let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
        if let _row = _dueStmt?.makeIterator().next()
        {
            if let _dueAt = _row[0] as? String
            {
                let _dueDateOnly = String(_dueAt.prefix(10))
                if _dueDateOnly == _tomorrowDateOnly
                {
                    _tomorrowCount += 1
                }
            }
        }
    }

    let _percent = _totalReviewed > 0
        ? (Double(_correctReviewed) / Double(_totalReviewed))
        : 0.0

    DispatchQueue.main.async
    {
        onComplete(_totalReviewed, _percent, _avgDifficulty, _tomorrowCount)
    }
}

// MARK: - Card Loading Logic

// load review cards
func loadFlashcardReviewCards(
    setName: String,
    sessionUserId: Int?,
    sessionSetId: Int?,
    isReviewMode: Bool,
    onCardsLoaded: @escaping (
        _ cards: [(term: AttributedString, definition: AttributedString)],
        _ cardMedia: [(termPath: String?, defPath: String?)],
        _ sessionUserId: Int?,
        _ sessionSetId: Int?,
        _ sessionStarted: Bool
    ) -> Void
)
{
    // helper function
    func finishEmpty()
    {
        onCardsLoaded([], [], nil, nil, false)
    }

    guard let _setURL = UserSession.getSetURL(for: setName) else
    {
        finishEmpty()
        return
    }

    DispatchQueue.global(qos: .userInitiated).async
    {
        // return empty if database fails
        if (try? DatabaseManager.ensureDatabaseExists()) == nil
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
        
        if let _db = try? Connection(DatabaseManager.databaseURL.path)
        {
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            guard let _username = UserSession.currentUsername else
            {
                DispatchQueue.main.async
                {
                    onCardsLoaded(
                        [],
                        [],
                        nil,
                        nil,
                        false
                    )
                }
                return
            }
            if let _uid = SetPersistence.dbUserId(for: _username, db: _db)
            {
                var _setId: Int64 = 0
                let _setSQL = "SELECT id\nFROM flashcard_sets\nWHERE user_id=? AND file_path=?\nLIMIT 1;"
                let _setStmt = try? _db.prepare(_setSQL, _uid, _setURL.path)
                if let _row = _setStmt?.makeIterator().next()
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
                    GameSessionTracker.shared.startSession(
                        userId: _uid,
                        setId: Int(_setId),
                        mode: GameMode.flashcard
                    )
                    _finalUserId = _uid
                    _finalSetId = Int(_setId)
                    _sessionStarted = true
                    print("[FlashcardReview] Session started for user=\(_uid) set=\(Int(_setId)) at \(ISO8601DateFormatter().string(from: Date()))")
                }
                else if _setId != 0
                {
                    _finalUserId = _uid
                    _finalSetId = Int(_setId)
                }
            }
        }

        let _loaded = MarkupParser.loadFlashcardsWithMarkupAndMedia(fileURL: _setURL)
        
         // convert to flashcard objects
        var _flashcardsForSelection: [Flashcard] = []
        for _tuple in _loaded
        {
            _flashcardsForSelection.append(Flashcard(
                term: String(_tuple.term.characters),
                definition: String(_tuple.definition.characters),
                termMediaPath: _tuple.termMediaPath,
                definitionMediaPath: _tuple.definitionMediaPath
            ))
        }
        
        // order cards adaptively
        var _orderedCards = _loaded
        if let _uid = _finalUserId, let _setId = _finalSetId, _setId != 0
        {
            let _flashcardIdMapping = AdaptiveCardSelector.createFlashcardIdMapping(
                userId: _uid,
                setId: _setId,
                flashcards: _flashcardsForSelection
            )
            let _sm2Snapshots = AdaptiveCardSelector.prefetchSM2Data(
                userId: _uid,
                setId: _setId
            )
            
            // select cards by urgency
            let _selectedFlashcards = AdaptiveCardSelector.selectCards(
                flashcards: _flashcardsForSelection,
                flashcardIdMapping: _flashcardIdMapping,
                sm2Snapshots: _sm2Snapshots,
                count: _flashcardsForSelection.count,
                targetDifficulty: 0.7
            )
            
            // create a mapping from Flashcard to original tuple for preserving formatting
            var _originalTuplesByContent: [String: (term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)] = [:]
            for _tuple in _loaded
            {
                let _key = "\(String(_tuple.term.characters))|\(String(_tuple.definition.characters))"
                _originalTuplesByContent[_key] = _tuple
            }
            
            // convert selected Flashcard objects back to tuples, preserving original formatting
            _orderedCards = _selectedFlashcards.compactMap { flashcard in
                let _key = "\(flashcard.plainTerm)|\(flashcard.plainDefinition)"
                if let _original = _originalTuplesByContent[_key]
                {
                    return _original
                }
                // fallback: create new AttributedString from plain text (no formatting)
                return (
                    term: AttributedString(flashcard.term),
                    definition: AttributedString(flashcard.definition),
                    termMediaPath: flashcard.termMediaPath,
                    definitionMediaPath: flashcard.definitionMediaPath
                )
            }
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
            onCardsLoaded(
                _cardTerms,
                _cardMedia,
                _finalUserId,
                _finalSetId,
                _sessionStarted
            )
        }
    }
}
