import Foundation
import SwiftUI
import SQLite

extension MemoryLadder //OBJECTIVE GM-4.1
{
    // updates set progress
    func updateSetProgress()
    {
        guard let _userId = sessionUserId
        else
        {
            return
        }
        guard let _setId = sessionSetId
        else
        {
            return
        }

        // opens the database so the stats can be updated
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
        // updates overall accuracy and difficulty for the set
        updateSetProgressStats(userId: _userId, setId: _setId, database: _database)

        // updates the average time taken for this mode
        let _averageTimeTaken = calculateAverageTimeTaken()
        updateUserSetProgress(userId: _userId, setId: _setId, avgTimeTaken: _averageTimeTaken, database: _database)
    }


    // updates set progress statistics
    private func updateSetProgressStats(userId: Int, setId: Int, database: Connection?)
    {
        guard let _database = database
        else
        {
            return
        }

        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0

        // gets all flashcard ids for this set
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

        // totals attempts and difficulty across the set
        var _totalSum: Int64 = 0
        var _correctSum: Int64 = 0
        var _difficultySum: Double = 0.0
        var _difficultyCount: Int64 = 0

        for _flashcardId in _flashcardIds
        {
            let _getProgressSQL =
                """
                SELECT total_attempts, correct_attempts, avg_difficulty
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1;
                """

            let _progressStatement = {
                do {
                    return Optional(try _database.prepare(_getProgressSQL, userId, _flashcardId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _progressStatement?.makeIterator().next()
            {
                var _attempts: Int64 = 0
                if let _a = _row[0] as? Int64
                {
                    _attempts = _a
                }
                else if let _a = _row[0] as? Int
                {
                    _attempts = Int64(_a)
                }

                var _correct: Int64 = 0
                if let _c = _row[1] as? Int64
                {
                    _correct = _c
                }
                else if let _c = _row[1] as? Int
                {
                    _correct = Int64(_c)
                }

                var _difficulty: Double = 0.0
                if let _d = _row[2] as? Double
                {
                    _difficulty = _d
                }
                else if let _d = _row[2] as? Int64
                {
                    _difficulty = Double(_d)
                }
                else if let _d = _row[2] as? Int
                {
                    _difficulty = Double(_d)
                }

                _totalSum += _attempts
                _correctSum += _correct
                if _difficulty > 0.0
                {
                    _difficultySum += _difficulty
                    _difficultyCount += 1
                }
            }
        }

        _setTotalAttempts = _totalSum
        _setCorrectAttempts = _correctSum
        if _difficultyCount > 0
        {
            _setAvgDifficulty = _difficultySum / Double(_difficultyCount)
        }
        else
        {
            _setAvgDifficulty = 0.0
        }

        // counts how many cards are due right now
        var _dueToday: Int64 = 0
        let _now = ISO8601DateFormatter().string(from: Date())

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
                    if _dueAt <= _now
                    {
                        _dueToday += 1
                    }
                }
                else
                {
                    // null means the card is due
                    _dueToday += 1
                }
            }
            else
            {
                // no progress record means card is due
                _dueToday += 1
            }
        }

        // does a simple upsert into set_progress
        let _checkExistsSQL =
            """
            SELECT id
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """

        let _checkStatement = {
            do {
                return Optional(try _database.prepare(_checkExistsSQL, userId, setId))
            }
            catch {
                return nil
            }
        }()
        let _setProgressExists = (_checkStatement?.makeIterator().next() != nil)

        if _setProgressExists
        {
            // update existing record
            let _updateSQL =
                """
                UPDATE set_progress
                SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                WHERE user_id=? AND set_id=?;
                """

            do {
                _ = try _database.run(_updateSQL, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, setId)
            }
            catch {
                _ = error
            }
        }
        else
        {
            // insert new record
            let _insertSQL =
                """
                INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                VALUES (?,?,?,?,?,?,?);
                """

            do {
                _ = try _database.run(_insertSQL, userId, setId, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
            }
            catch {
                _ = error
            }
        }
    }

    // updates the user set progress row for memory ladder
    private func updateUserSetProgress(userId: Int, setId: Int, avgTimeTaken: Double, database: Connection?)
    {
        guard let _database = database
        else
        {
            return
        }

        // counts how many sessions exist for this set
        let _countSQL =
            """
            SELECT COUNT(*)
            FROM ladder_sessions
            WHERE user_id=? AND set_id=?;
            """

        var _actualSessionsCount = 0

        let _countStatement = {
            do {
                return Optional(try _database.prepare(_countSQL, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _countStatement?.makeIterator().next()
        {
            if let _count = _row[0] as? Int64
            {
                _actualSessionsCount = Int(_count)
            }
            else if let _count = _row[0] as? Int
            {
                _actualSessionsCount = _count
            }
        }

        let _selectSQL =
            """
            SELECT avg_time_taken_ML
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """

        var _existingAvgTimeTaken = 0.0
        var _existingRecordFound = false

        let _selectStatement = {
            do {
                return Optional(try _database.prepare(_selectSQL, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _selectStatement?.makeIterator().next()
        {
            if let _average = _row[0] as? Double
            {
                _existingAvgTimeTaken = _average
                _existingRecordFound = true
            }
            else if let _average = _row[0] as? Int64
            {
                _existingAvgTimeTaken = Double(_average)
                _existingRecordFound = true
            }
            else if let _average = _row[0] as? Int
            {
                _existingAvgTimeTaken = Double(_average)
                _existingRecordFound = true
            }
        }

        let _newAvgTimeTaken: Double

        if _existingRecordFound && _actualSessionsCount > 1
        {
            _newAvgTimeTaken = (_existingAvgTimeTaken * Double(_actualSessionsCount - 1) + avgTimeTaken) / Double(_actualSessionsCount)
        }
        else
        {
            _newAvgTimeTaken = avgTimeTaken
        }


        let _now = ISO8601DateFormatter().string(from: Date())

        if _existingRecordFound
        {
            // update existing record
            let _updateSQL =
                """
                UPDATE set_progress
                SET avg_time_taken_ML=?, sessions_count_ML=?, last_reviewed_at=?
                WHERE user_id=? AND set_id=?;
                """

            do {
                _ = try _database.run(_updateSQL, _newAvgTimeTaken, _actualSessionsCount, _now, userId, setId)
            }
            catch {
                _ = error
            }
        }
        else
        {
            // insert new record
            let _insertSQL =
                """
                INSERT INTO set_progress (user_id, set_id, avg_time_taken_ML, sessions_count_ML, last_reviewed_at)
                VALUES (?, ?, ?, ?, ?);
                """

            do {
                _ = try _database.run(_insertSQL, userId, setId, _newAvgTimeTaken, _actualSessionsCount, _now)
            }
            catch {
                _ = error
            }
        }
    }


    // calculates the average response time for the last batch
    private func calculateAverageTimeTaken() -> Double
    {
        var _totalTime = 0.0
        var _timeCount = 0
        for _card in orderedBatch
        {
            if let _time = _card.responseTime
            {
                _totalTime += _time
                _timeCount += 1
            }
        }
        return _totalTime / Double(_timeCount)
    }

}
