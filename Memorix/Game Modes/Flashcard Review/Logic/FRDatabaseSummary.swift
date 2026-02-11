import Foundation
import SQLite

// computes session summary from database
func computeSessionSummaryFromDatabase(userId: Int, setId: Int, onComplete: @escaping (Int, Double, Double, Int) -> Void) //OBJECTIVE GM-1.1
{
    var _totalReviewed: Int = 0
    var _correctReviewed: Int = 0
    var _averageDifficulty: Double = 0.0
    var _tomorrowCount: Int = 0

    do
    {
        _ = try DatabaseManager.checkIfDatabaseExists()
    }
    catch
    {
        DispatchQueue.main.async
        {
            onComplete(0, 0.0, 0.0, 0)
        }
        return
    }
    guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
    {
        DispatchQueue.main.async
        {
            onComplete(0, 0.0, 0.0, 0)
        }
        return
    }
    do {
        _ = try _database.run("PRAGMA foreign_keys = ON;")
    }
    catch {
        _ = error
    }
    let _aggSQL =
        """
        SELECT total_attempts, correct_attempts, avg_difficulty
        FROM set_progress
        WHERE user_id=? AND set_id=?
        LIMIT 1;
        """

    let _aggStatement = {
        do {
            return Optional(try _database.prepare(_aggSQL, userId, setId))
        }
        catch {
            return nil
        }
    }()
    if let _row = _aggStatement?.makeIterator().next()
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

        if let _average = _row[2] as? Double
        {
            _averageDifficulty = _average
        }
        else if let _average = _row[2] as? Int64
        {
            _averageDifficulty = Double(_average)
        }
        else if let _average = _row[2] as? Int
        {
            _averageDifficulty = Double(_average)
        }
    }

// get all flashcard IDs for this set
    var _flashcardIds: [Int64] = []
    let _getFlashcardIdsSQL =
        """
        SELECT id
        FROM flashcards
        WHERE set_id=?;
        """

    if let _statement = try? _database.prepare(_getFlashcardIdsSQL, setId)
    {
        for _row in _statement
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

// count cards due tomorrow
    let _tomorrowDateOption = Calendar.current.date(byAdding: .day, value: 1, to: Date())
    let _tomorrowDate: Date
    if let _resolvedTomorrowDate = _tomorrowDateOption
    {
        _tomorrowDate = _resolvedTomorrowDate
    }
    else
    {
        _tomorrowDate = Date()
    }
    let _tomorrowStr = ISO8601DateFormatter().string(from: _tomorrowDate)
    let _tomorrowDateOnly = String(_tomorrowStr.prefix(10))


    for _flashcardId in _flashcardIds
    {
        let _getDueSQL =
            """
            SELECT next_due_at
            FROM flashcard_progress
            WHERE user_id=? AND flashcard_id=?
            LIMIT 1;
            """

        let _dueStatement = {
            do {
                return Optional(try _database.prepare(_getDueSQL, userId, _flashcardId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _dueStatement?.makeIterator().next()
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

    let _percent: Double
    if _totalReviewed > 0
    {
        _percent = Double(_correctReviewed) / Double(_totalReviewed)
    }
    else
    {
        _percent = 0.0
    }

    DispatchQueue.main.async
    {
        onComplete(_totalReviewed, _percent, _averageDifficulty, _tomorrowCount)
    }
}
