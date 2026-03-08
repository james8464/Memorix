import Foundation
import SQLite

struct AdaptiveCardSelector //OBJECTIVE GM-2.2, GM-3.2, GM-5.2
{
    struct SM2FlashcardData
    {
        let nextDueAt: Date?
        let intervalDays: Double
        let easeFactor: Double
        let streak: Int
        let avgDifficulty: Double
    }

    struct scoredCard
    {
        let flashcard: Flashcard
        let score: Double
    }


    // converts sqlite values to double data type
    private static func doubleValue(_ value: Binding?) -> Double
    {
        // stored double
        if let _double = value as? Double {return _double}

        // stored int64
        if let _int64 = value as? Int64 {return Double(_int64)}

        return 0.0
    }

    // converts sqlite values to int data type
    private static func intValue(_ value: Binding?) -> Int
    {
        // stored int64
        if let _int64 = value as? Int64 {return Int(_int64)}

        return 0
    }


    // loads sm2 progress snapshot for each card in set
    static func getSM2FlashcardData(userId: Int, setId: Int) -> [Int: SM2FlashcardData]
    {
        var _flashcardSM2Progress: [Int: SM2FlashcardData] = [:]

        // exits early if database cannot open
        let _optionalDatabase = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        guard let _database = _optionalDatabase
        else
        {
            return [:]
        }

        // all the flashcard ids for the set
        let _flashcardIdSql =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=?;
            """

        // exits early if id query fails
        let _optionalFlashcardIdStatement = {
            do {
                return Optional(try _database.prepare(_flashcardIdSql, setId))
            }
            catch {
                return nil
            }
        }()
        if _optionalFlashcardIdStatement == nil {return _flashcardSM2Progress}
        guard let _flashcardIdStatement = _optionalFlashcardIdStatement
        else
        {
            return [:]
        }

        // parses due date strings
        let _dateFormatter = ISO8601DateFormatter()

        // progress for each flashcard id
        let _progressSql =
            """
            SELECT next_due_at, interval_days, ease_factor, streak, avg_difficulty
            FROM flashcard_progress
            WHERE flashcard_id=? AND user_id=?
            LIMIT 1;
            """

        for _row in _flashcardIdStatement
        {
            let _flashcardIdValue: Int64 = Int64(intValue(_row[0]))

            // loads a progress row
            guard let _progressRow = (try? _database.prepare(_progressSql, _flashcardIdValue, userId))?.makeIterator().next()
            else
            {
                // skips cards without progress row
                continue
            }

            let _flashcardId = Int(_flashcardIdValue)

            // parses due date if present
            var _nextDueAt: Date? = nil
            if let _dueString = _progressRow[0] as? String
            {
                _nextDueAt = _dateFormatter.date(from: _dueString)
            }

            // reads progress values with defaults
            let _intervalDays: Double = doubleValue(_progressRow[1])
            let _easeFactor: Double = doubleValue(_progressRow[2])
            let _streak: Int = intValue(_progressRow[3])
            let _averageDifficulty: Double = doubleValue(_progressRow[4])

            // stores progress for quick lookup
            _flashcardSM2Progress[_flashcardId] = SM2FlashcardData(nextDueAt: _nextDueAt, intervalDays: _intervalDays, easeFactor: _easeFactor, streak: _streak, avgDifficulty: _averageDifficulty)
        }

        return _flashcardSM2Progress
    }

    // maps flashcard text pairs to database ids
    static func findFlashcardID(setId: Int, flashcards: [Flashcard]) -> [String: Int]
    {
        // builds lookup table for flashcards table ids

        // mapping from term and definition to id
        var _mapping: [String: Int] = [:]

        // checks to see if the database exists
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            _ = error
        }
        // what happens if the database cant open
        let _optionalDatabase2 = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase2 == nil {return _mapping}
        guard let _database = _optionalDatabase2
        else
        {
            return [:]
        }

        // looks up row id for each card
        let _idSql =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=? AND term=? AND definition=?
            LIMIT 1;
            """

        for _flashcard in flashcards
        {
            // makes unique key for lookup
            let _term = _flashcard.plainTerm
            let _definition = _flashcard.plainDefinition

            let _key = "\(_term)|\(_definition)"

            // skips missing rows
            let _statement = {
                do {
                    return Optional(try _database.prepare(_idSql, setId, _term, _definition))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _statement?.makeIterator().next()
            {
                let _id = intValue(_row[0])
                if _id != 0
                {
                    _mapping[_key] = _id
                }
            }
        }

        return _mapping
    }


    // gets mapped flashcard id for one card
    static func getFlashcardId(flashcard: Flashcard, mapping: [String: Int]) -> Int?
    {
        // gets id for this flashcard (ie the id in the database in the flashcards table)
        let _lookupKey = "\(flashcard.plainTerm)|\(flashcard.plainDefinition)"
        return mapping[_lookupKey]
    }


    // scores and selects top cards for a round
    static func selectCards(flashcards: [Flashcard], flashcardIdMapping: [String: Int], flashcardSM2Progress: [Int: SM2FlashcardData], count: Int, targetDifficulty: Double = 0.7) -> [Flashcard]
    {
        // scores each flashcard
        var _scoredCards: [scoredCard] = []

        for _flashcard in flashcards
        {
            // finds stored id if available
            let _flashcardId = getFlashcardId(flashcard: _flashcard, mapping: flashcardIdMapping)

            // calculates selection score
            let _score = calculateScore(flashcard: _flashcard, flashcardId: _flashcardId, flashcardSM2Progress: flashcardSM2Progress, targetDifficulty: targetDifficulty)
            _scoredCards.append(_score)
        }

        // sorts scores highest to lowest
        if _scoredCards.count > 1
        {
            // selection sort for predictable ordering
            var _outerIndex = 0
            while _outerIndex < _scoredCards.count
            {
                // finds best item for this slot
                var _bestIndex = _outerIndex
                var _innerIndex = _outerIndex + 1
                while _innerIndex < _scoredCards.count
                {
                    if _scoredCards[_innerIndex].score > _scoredCards[_bestIndex].score
                    {
                        _bestIndex = _innerIndex
                    }
                    _innerIndex += 1
                }
                if _bestIndex != _outerIndex
                {
                    // swaps into place
                    let _swap = _scoredCards[_outerIndex]
                    _scoredCards[_outerIndex] = _scoredCards[_bestIndex]
                    _scoredCards[_bestIndex] = _swap
                }
                _outerIndex += 1
            }
        }

        // returns requested count
        var _selected: [Flashcard] = []
        var _countIndex = 0
        while _countIndex < _scoredCards.count && _countIndex < count
        {
            // keeps cards in sorted order
            _selected.append(_scoredCards[_countIndex].flashcard)
            _countIndex += 1
        }
        return _selected
    }

    // returns one shared adaptive order for any game mode
    static func orderCards(flashcards: [Flashcard], flashcardIdMapping: [String: Int], flashcardSM2Progress: [Int: SM2FlashcardData], targetDifficulty: Double = 0.7) -> [Flashcard]
    {
        return selectCards(flashcards: flashcards, flashcardIdMapping: flashcardIdMapping, flashcardSM2Progress: flashcardSM2Progress, count: flashcards.count, targetDifficulty: targetDifficulty)
    }

    // picks next card while avoiding recent repeats
    static func selectNextCard(flashcards: [Flashcard], flashcardIdMapping: [String: Int], flashcardSM2Progress: [Int: SM2FlashcardData], excludedFlashcardIds: Set<Int> = [], targetDifficulty: Double = 0.7) -> Flashcard?
    {
        let _orderedCards = orderCards(flashcards: flashcards, flashcardIdMapping: flashcardIdMapping, flashcardSM2Progress: flashcardSM2Progress, targetDifficulty: targetDifficulty)
        if _orderedCards.isEmpty
        {
            return nil
        }

        for _flashcard in _orderedCards
        {
            let _optionalFlashcardId = getFlashcardId(flashcard: _flashcard, mapping: flashcardIdMapping)
            if let _flashcardId = _optionalFlashcardId
            {
                if !excludedFlashcardIds.contains(_flashcardId)
                {
                    return _flashcard
                }
            }
            else
            {
                return _flashcard
            }
        }

        return _orderedCards[0]
    }


    // calculates urgency from due date and interval
    private static func calculateUrgency(progress: SM2FlashcardData?) -> Double
    {
        guard let _progress = progress
        else
        {
            return 0.5
        }

        // compares due date with now
        let _now = Date()
        guard let _due = _progress.nextDueAt
        else
        {
            // no due date, treat as due now
            return 1.0
        }

        // increases urgency when overdue
        if _due <= _now
        {
            // overdue scaling by days
            let _overdue = _now.timeIntervalSince(_due)
            let _daysOverdue = _overdue / (24.0 * 3600.0)
            return min(1.0, 0.5 + (_daysOverdue / 7.0))
        }
        else
        {
            // reduces urgency when time left
            let _daysUntil = _due.timeIntervalSince(_now) / (24.0 * 3600.0)
            let _interval = _progress.intervalDays
            return max(0.0, 0.5 - (_daysUntil / max(_interval, 1.0)))
        }
    }


    // calculates gap from target difficulty
    private static func calculateGap(progress: SM2FlashcardData?, targetDifficulty: Double) -> Double
    {
        // no progress row = default gap
        guard let _progress = progress
        else
        {
            return abs(0.5 - targetDifficulty)
        }

        // compares progress difficulty to target
        let _current = _progress.avgDifficulty / 5.0
        return abs(_current - targetDifficulty)
    }


    // estimates stability from ease and streak
    private static func calculateStability(progress: SM2FlashcardData?) -> Double
    {
        guard let _progress = progress
        else
        {
            return 0.0
        }

        // determines the ease factor
        let _easeNormalised = (_progress.easeFactor - 1.3) / (2.5 - 1.3)

        // determines streak length
        let _streakNormalised = min(1.0, Double(_progress.streak) / 10.0)
        return (_easeNormalised + _streakNormalised) / 2.0
    }

    // combines urgency gap and stability into one score
    private static func calculateScore(flashcard: Flashcard, flashcardId: Int?, flashcardSM2Progress: [Int: SM2FlashcardData], targetDifficulty: Double) -> scoredCard
    {
        // finds progress row (if available)
        var _progress: SM2FlashcardData? = nil
        if let _id = flashcardId
        {
            _progress = flashcardSM2Progress[_id]
        }

        // each factor of the score
        let _urgency = calculateUrgency(progress: _progress)
        let _gap = calculateGap(progress: _progress, targetDifficulty: targetDifficulty)
        let _stability = calculateStability(progress: _progress)

        // makes one final score
        let _score = (_urgency * 0.5) - (_gap * 0.3) - (_stability * 0.2)

        return scoredCard(flashcard: flashcard, score: _score)
    }
}
