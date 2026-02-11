import Foundation
import SQLite

// session Commit Logic
func commitFlashcardReviewSession(cards: [(term: AttributedString, definition: AttributedString)], selections: [Score?], sessionStartTime: Date?, setName: String, onComplete: @escaping ([Score]) -> Void) //OBJECTIVE GM-1.1
{
    guard let _setURL = UserSession.getSetURL(for: setName)
    else
    {
        return
    }
    var _chosenScores: [Score] = []
    for _selection in selections
    {
        if let _score = _selection
        {
            _chosenScores.append(_score)
        }
    }
    DispatchQueue.global(qos: .userInitiated).async
    {
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return
        }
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
            return
        }
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // processes database user id
        func _databaseUserId(for _username: String, database: Connection?) -> Int?
        {
            return SetPersistence.databaseUserId(for: _username, database: database)
        }
        guard let _username = UserSession.currentUsername
        else
        {
            return
        }
        guard let _userId = _databaseUserId(for: _username, database: _database)
        else
        {
            return
        }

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
                return Optional(try _database.prepare(_setSQL, _userId, _setURL.path))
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
            guard let _score = selections[_index]
            else
            {
                continue
            }
            if !(_index < selections.count)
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
            let _findFlashSQL =
                """
                SELECT id
                FROM flashcards
                WHERE set_id=? AND term=? AND definition=?
                LIMIT 1;
                """

            let _findStatement = {
                do {
                    return Optional(try _database.prepare(_findFlashSQL, _setId, _plainTerm, _plainDef))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _findStatement?.makeIterator().next()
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

// if not found, create new flashcard
            if _flashcardId == 0
            {
                let _nextFlashIdOption = DatabaseManager.nextAvailableId(database: _database, table: "flashcards")
                let _nextFlashId: Int64
                if let _resolvedNextFlashId = _nextFlashIdOption
                {
                    _nextFlashId = _resolvedNextFlashId
                }
                else
                {
                    _nextFlashId = 1
                }
                let _insFlash =
                    """
                    INSERT INTO flashcards (id, set_id, term, definition)
                    VALUES (?,?,?,?);
                    """

                do
                {
                    try _database.run(_insFlash, _nextFlashId, _setId, _plainTerm, _plainDef)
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
                _scheduler.updateProgress(database: _database, for: Int(_flashcardId), userId: _userId, evaluation: Evaluation(score: _score))
            }
        }

        // save session summary
        let _startedISO: String
        if let _sessionStartTime = sessionStartTime
        {
            _startedISO = ISO8601DateFormatter().string(from: _sessionStartTime)
        }
        else
        {
            _startedISO = ISO8601DateFormatter().string(from: Date())
        }
        let _endedISO = ISO8601DateFormatter().string(from: Date())
        let _durationSec: Int?
        if let _sessionStart = sessionStartTime
        {
            _durationSec = Int(Date().timeIntervalSince(_sessionStart))
        }
        else
        {
            _durationSec = nil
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
        let _averageDifficulty: Double =
        {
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
        let _scheduledTomorrow = _reviewed
        _ = FRSessionDAO.shared.insertSessionWithConnection(database: _database, userId: _userId, setId: Int(_setId), startedAtISO: _startedISO, endedAtISO: _endedISO, durationSec: _durationSec, cardsReviewed: _reviewed, correct: _correct, incorrect: _incorrect, avgDifficulty: _averageDifficulty, scheduledTomorrow: _scheduledTomorrow)

         // end session tracking
        GameSessionTracker.shared.endSessionWithConnection(database: _database, userId: _userId, setId: Int(_setId), mode: GameMode.flashcard)

        DispatchQueue.main.async
        {
            onComplete(_chosenScores)
        }
    }
}
