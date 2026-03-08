import Foundation
import SQLite

enum LadderPersistenceError: Error
{
    case databaseError(String)
    var message: String
    {
        switch self
        {
        case .databaseError(let _message):
            return _message
        }
    }
}

final class LadderSessionDao
{
    static let shared = LadderSessionDao()
    // constructor
    private init()
    {
    }

    // create session
    func startSession(userId: Int, setId: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            // open the database
            guard let _database = {
                do {
                    return Optional(try Connection(DatabaseManager.databaseURL.path))
                }
                catch {
                    return nil
                }
            }()
            else
            {
                return
            }
            // enable foreign keys
            do {
                _ = try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                _ = error
            }
            // find an active session
            let _sqlSelect =
                """
                SELECT id
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NULL
                LIMIT 1;
                """

            var _existingId: Int64 = 0
            let _selectStatement = {
                do {
                    return Optional(try _database.prepare(_sqlSelect, userId, setId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _selectStatement?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _existingId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _existingId = Int64(_id)
                }
            }
            if _existingId != 0 {return}

            // insert a new session
            let _nextIdOption = DatabaseManager.nextAvailableId(database: _database, table: "ladder_sessions")
            let _nextId: Int64
            if let _value = _nextIdOption
            {
                _nextId = _value
            }
            else
            {
                _nextId = 1
            }
            let _sqlInsert =
                """
                INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score)
                VALUES (?, ?, ?, ?, 0, 1, 0.0);
                """

            let _now = ISO8601DateFormatter().string(from: Date())
            do {
                _ = try _database.run(_sqlInsert, _nextId, userId, setId, _now)
            }
            catch {
                _ = error
            }
        }
    }

    // update session stats
    func recordRound(userId: Int, setId: Int, currentLevel: Int, roundScore: Double)
    {
        DatabaseManager.databaseQueue.async
        {
            // open the database
            guard let _database = {
                do {
                    return Optional(try Connection(DatabaseManager.databaseURL.path))
                }
                catch {
                    return nil
                }
            }()
            else
            {
                return
            }
            // enable foreign keys
            do {
                _ = try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                _ = error
            }
            // find an active session
            let _sqlSelect =
                """
                SELECT id, total_rounds, highest_level_reached, total_score
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NULL
                LIMIT 1;
                """

            var _rowId: Int64 = 0
            var _totalRounds = 0
            var _highestLevel = 1
            var _totalScore = 0.0
            let _selectStatement = {
                do {
                    return Optional(try _database.prepare(_sqlSelect, userId, setId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _selectStatement?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _rowId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _rowId = Int64(_id)
                }

                if let _rounds = _row[1] as? Int64
                {
                    _totalRounds = Int(_rounds)
                }
                else if let _rounds = _row[1] as? Int
                {
                    _totalRounds = _rounds
                }


                if let _level = _row[2] as? Int64
                {
                    _highestLevel = Int(_level)
                }
                else if let _level = _row[2] as? Int
                {
                    _highestLevel = _level
                }

                if let _score = _row[3] as? Double
                {
                    _totalScore = _score
                }
                else if let _score = _row[3] as? Int64
                {
                    _totalScore = Double(_score)
                }
                else if let _score = _row[3] as? Int
                {
                    _totalScore = Double(_score)
                }
            }
            if _rowId == 0 {return}
            let _newRounds = _totalRounds + 1
            let _newHighest = max(_highestLevel, currentLevel)
            let _newScore = _totalScore + roundScore

            // update session totals
            let _sqlUpdate =
                """
                UPDATE ladder_sessions
                SET total_rounds=?, highest_level_reached=?, total_score=?
                WHERE id=?;
                """

            do {
                _ = try _database.run(_sqlUpdate, _newRounds, _newHighest, _newScore, _rowId)
            }
            catch {
                _ = error
            }
        }
    }

    // insert round result
    func insertRound(userId: Int, setId: Int, level: Int, accuracy: Double, avgResponseTime: Double, cardsAnswered: Int, cardsCorrect: Int, result: String)
    {
        DatabaseManager.databaseQueue.async
        {
            // open the database
            guard let _database = {
                do {
                    return Optional(try Connection(DatabaseManager.databaseURL.path))
                }
                catch {
                    return nil
                }
            }()
            else
            {
                return
            }
            // enable foreign keys
            do {
                _ = try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                _ = error
            }
            // find an active session
            let _sqlSelect =
                """
                SELECT id
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NULL
                LIMIT 1;
                """

            var _sessionId: Int64 = 0
            let _selectStatement = {
                do {
                    return Optional(try _database.prepare(_sqlSelect, userId, setId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _selectStatement?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _sessionId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _sessionId = Int64(_id)
                }
            }
            if _sessionId == 0 {return}

            // insert the round
            let _nextIdOption = DatabaseManager.nextAvailableId(database: _database, table: "ladder_rounds")
            let _nextId: Int64
            if let _value = _nextIdOption
            {
                _nextId = _value
            }
            else
            {
                _nextId = 1
            }
            let _sqlInsert =
                """
                INSERT INTO ladder_rounds ( id, session_id, level, ended_at, accuracy, avg_response_time_seconds, cards_answered, cards_correct, result )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
                """

            let _now = ISO8601DateFormatter().string(from: Date())
            do {
                _ = try _database.run(_sqlInsert, _nextId, _sessionId, level, _now, accuracy, avgResponseTime, cardsAnswered, cardsCorrect, result)
            }
            catch {
                _ = error
            }
        }
    }

    // end active session
    func endActiveSessionWithConnection(database: Connection?, userId: Int, setId: Int) -> Int64?
    {
        guard let _database = database
        else
        {
            return nil
        }
        // enable foreign keys
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // find an active session
        let _sqlSelect =
            """
            SELECT id
            FROM ladder_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        var _rowId: Int64 = 0
        let _selectStatement = {
            do {
                return Optional(try _database.prepare(_sqlSelect, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _selectStatement?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _rowId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _rowId = Int64(_id)
            }
        }
        else
        {
            return nil
        }
        if _rowId == 0 {return nil}

        // mark session as ended
        let _sqlUpdate =
            """
            UPDATE ladder_sessions
            SET ended_at=?
            WHERE id=?;
            """

        let _now = ISO8601DateFormatter().string(from: Date())
        do
        {
            _ = try _database.run(_sqlUpdate, _now, _rowId)
        }
        catch
        {
            _ = error
        }
        return _rowId
    }

    // delete empty session
    func deleteEmptySessionWithConnection(database: Connection?, userId: Int, setId: Int) -> Bool
    {
        guard let _database = database
        else
        {
            return false
        }
        // enable foreign keys
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // find an active session with zero rounds
        let _sqlSelect =
            """
            SELECT id, total_rounds
            FROM ladder_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        var _rowId: Int64 = 0
        var _totalRounds: Int = 0

        let _selectStatement = {
            do {
                return Optional(try _database.prepare(_sqlSelect, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _selectStatement?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _rowId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _rowId = Int64(_id)
            }

            if let _rounds = _row[1] as? Int64
            {
                _totalRounds = Int(_rounds)
            }
            else if let _rounds = _row[1] as? Int
            {
                _totalRounds = _rounds
            }
        }

        // check empty session
        if _rowId == 0 || _totalRounds > 0 {return false}

        // delete the empty session
        let _sqlDelete =
            """
            DELETE FROM ladder_sessions
            WHERE id=?;
            """

        do
        {
            _ = try _database.run(_sqlDelete, _rowId)
        }
        catch
        {
            _ = error
        }
        return _database.changes > 0
    }


    // processes end active session
    func endActiveSession(userId: Int, setId: Int) -> Int64?
    {
        // open the database
        guard let _database = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        else
        {
            return nil
        }
        // enable foreign keys
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // find an active session
        let _sqlSelect =
            """
            SELECT id
            FROM ladder_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        var _rowId: Int64 = 0
        let _selectStatement = {
            do {
                return Optional(try _database.prepare(_sqlSelect, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _selectStatement?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _rowId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _rowId = Int64(_id)
            }
        }
        else
        {
            return nil
        }
        if _rowId == 0 {return nil}

        // mark session as ended
        let _sqlUpdate =
            """
            UPDATE ladder_sessions
            SET ended_at=?
            WHERE id=?;
            """

        let _now = ISO8601DateFormatter().string(from: Date())
        do
        {
            _ = try _database.run(_sqlUpdate, _now, _rowId)
        }
        catch
        {
            _ = error
        }
        return _rowId
    }


    // close session
    func endSession(userId: Int, setId: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            // open the database
            guard let _database = {
                do {
                    return Optional(try Connection(DatabaseManager.databaseURL.path))
                }
                catch {
                    return nil
                }
            }()
            else
            {
                return
            }
            // enable foreign keys
            do {
                _ = try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                _ = error
            }
            // find an active session
            let _sqlSelect =
                """
                SELECT id
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NULL
                LIMIT 1;
                """

            var _rowId: Int64 = 0
            let _selectStatement = {
                do {
                    return Optional(try _database.prepare(_sqlSelect, userId, setId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _selectStatement?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _rowId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _rowId = Int64(_id)
                }
            }
            if _rowId == 0 {return}

            // mark session as ended
            let _sqlUpdate =
                """
                UPDATE ladder_sessions
                SET ended_at=?
                WHERE id=?;
                """

            let _now = ISO8601DateFormatter().string(from: Date())
            do {
                _ = try _database.run(_sqlUpdate, _now, _rowId)
            }
            catch {
                _ = error
            }
        }
    }

    // saves one round and all related records together
    func persistRoundTransactionally(userId: Int, setId: Int, level: Int, summary: RoundSummary, cards: [LadderCard]) -> Swift.Result<(Int64, Int64), LadderPersistenceError>
    {

        // opens the database connection used for the transaction
        guard let _database = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        else
        {
            let _message = "failed to open database"
            return .failure(.databaseError(_message))
        }

        // enables foreign keys for this connection
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // processes rollback
        func rollback(_message: String) -> Swift.Result<(Int64, Int64), LadderPersistenceError>
        {
            do {
                _ = try _database.run("ROLLBACK;")
            }
            catch {
                _ = error
            }
            return .failure(.databaseError(_message))
        }

        // find an active session
        var _sessionId: Int64 = 0
        let _sqlSelect =
            """
            SELECT id, total_rounds, highest_level_reached, total_score
            FROM ladder_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        let _selectStatement = {
            do {
                return Optional(try _database.prepare(_sqlSelect, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _selectStatement?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _sessionId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _sessionId = Int64(_id)
            }
        }


        if _sessionId == 0
        {
            let _resolvedNextIdOption = DatabaseManager.nextAvailableId(database: _database, table: "ladder_sessions")
            let _resolvedNextId: Int64
            if let _value = _resolvedNextIdOption
            {
                _resolvedNextId = _value
            }
            else
            {
                _resolvedNextId = 1
            }
            let _sqlInsert =
                """
                INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score)
                VALUES (?, ?, ?, ?, 0, 1, 0.0);
                """

            let _now = ISO8601DateFormatter().string(from: Date())
            do
            {
                _ = try _database.run(_sqlInsert, _resolvedNextId, userId, setId, _now)
            }
            catch
            {
                return rollback(_message: "failed to insert session")
            }
            _sessionId = _resolvedNextId
        }

        // update session totals
        let _sqlUpdate =
            """
            UPDATE ladder_sessions
            SET total_rounds = total_rounds + 1, highest_level_reached = MAX(highest_level_reached, ?), total_score = total_score + ?
            WHERE id = ?;
            """
        do
        {
            _ = try _database.run(_sqlUpdate, level, summary.compositeScore, _sessionId)
        }
        catch
        {
            return rollback(_message: "failed to update session totals")
        }

        // insert the round
        let _resolvedRoundIdOption = DatabaseManager.nextAvailableId(database: _database, table: "ladder_rounds")
        let _resolvedRoundId: Int64
        if let _value = _resolvedRoundIdOption
        {
            _resolvedRoundId = _value
        }
        else
        {
            _resolvedRoundId = 1
        }
        let _sqlRoundInsert =
            """
            INSERT INTO ladder_rounds ( id, session_id, level, ended_at, accuracy, avg_response_time_seconds, cards_answered, cards_correct, result )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
            """

        var _roundId: Int64 = 0
        let _now = ISO8601DateFormatter().string(from: Date())
        _roundId = _resolvedRoundId
        var _answeredCards: [LadderCard] = []
        for _card in cards
        {
            if _card.isCorrect != nil
            {
                _answeredCards.append(_card)
            }
        }
        // insert the round items
        let _sqlItemInsert =
            """
            INSERT INTO ladder_round_items ( id, round_id, flashcard_id, response_time_seconds, is_correct, difficulty, sm2_quality_q )
            VALUES (?, ?, ?, ?, ?, ?, ?);
            """
        let _sqlFindFlashcardId =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=? AND term=? AND definition=?
            LIMIT 1;
            """
        do
        {
            _ = try _database.run(_sqlRoundInsert, _roundId, _sessionId, level, _now, summary.accuracy, summary.averageResponseTime, summary.cardsAnswered, summary.cardsCorrect, summary.result.databaseValue)
        }
        catch
        {
            return rollback(_message: "failed to insert round")
        }

        let _scheduler = SM2Scheduler()

        // process each answered card: SM2 update first, then insert round item
        for _card in _answeredCards
        {
            // resolves the flashcard id
            var _resolvedFlashcardId = _card.flashcardId

            if _resolvedFlashcardId == nil
            {
                let _findStatement = {
                    do {
                        return Optional(try _database.prepare(_sqlFindFlashcardId, setId, _card.flashcard.term, _card.flashcard.definition))
                    }
                    catch {
                        return nil
                    }
                }()
                if let _row = _findStatement?.makeIterator().next()
                {
                    if let _id = _row[0] as? Int64
                    {
                        _resolvedFlashcardId = Int(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _resolvedFlashcardId = _id
                    }
                }
            }

            if _resolvedFlashcardId == nil
            {
                let _findStatement = {
                    do {
                        return Optional(try _database.prepare(_sqlFindFlashcardId, setId, _card.flashcard.plainTerm, _card.flashcard.plainDefinition))
                    }
                    catch {
                        return nil
                    }
                }()
                if let _row = _findStatement?.makeIterator().next()
                {
                    if let _id = _row[0] as? Int64
                    {
                        _resolvedFlashcardId = Int(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _resolvedFlashcardId = _id
                    }
                }
            }

            guard let _flashcardId = _resolvedFlashcardId
            else
            {
                continue
            }

            // reads the quality value
            var _q = 0
            if let _storedQuality = _card.sm2Quality
            {
                _q = _storedQuality
            }

            // map q to evaluation
            let _eval: Evaluation
            switch _q
            {
            case 5:
                _eval = Evaluation(score: .perfect)
            case 4:
                _eval = Evaluation(score: .good)
            case 3:
                _eval = Evaluation(score: .hard)
            case 2:
                _eval = Evaluation(score: .nearMiss)
            case 1:
                _eval = Evaluation(score: .blackout)
            default:
                _eval = Evaluation(score: .blackout)
            }


            // update progress
            _scheduler.updateProgress(database: _database, for: _flashcardId, userId: userId, evaluation: _eval, skipSetProgressUpdate: true, skipDifficultyUpdate: true)

            // checks for required card data
            guard let _isCorrect = _card.isCorrect
            else
            {
                continue
            }
            guard let _responseTime = _card.responseTime
            else
            {
                continue
            }
            guard let _sm2Quality = _card.sm2Quality
            else
            {
                continue
            }
            let _resolvedItemIdOption = DatabaseManager.nextAvailableId(database: _database, table: "ladder_round_items")
            let _resolvedItemId: Int64
            if let _value = _resolvedItemIdOption
            {
                _resolvedItemId = _value
            }
            else
            {
                _resolvedItemId = 1
            }
            var _isCorrectValue = 0
            if _isCorrect
            {
                _isCorrectValue = 1
            }

            // updates difficulty for later selection
            updateFlashcardProgressDifficulty(database: _database, flashcardId: _flashcardId, userId: userId, timeAdjustedDifficulty: _card.difficulty)
            do
            {
                _ = try _database.run(_sqlItemInsert, _resolvedItemId, _roundId, _flashcardId, _responseTime, _isCorrectValue, _card.difficulty, _sm2Quality)
            }
            catch
            {
                return rollback(_message: "failed to insert round item")
            }
        }
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        var _dueToday: Int64 = 0

        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=?;
            """

        guard let _statement = {
            do {
                return Optional(try _database.prepare(_getFlashcardIdsSQL, setId))
            }
            catch {
                return nil
            }
        }()
        else
        {
            let _message = "failed to prepare flashcard lookup"
            return .failure(.databaseError(_message))
        }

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


        // calculate totals for each flashcard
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

        // calculate due cards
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
                    // nULL means card is due
                    _dueToday += 1
                }
            }
            else
            {
                // no progress record means card is due
                _dueToday += 1
            }
        }


        // check if set_progress exists
        var _setProgressExists = false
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
        _setProgressExists = (_checkStatement?.makeIterator().next() != nil)

        if _setProgressExists
        {
            // update set progress
            let _updateSQL =
                """
                UPDATE set_progress
                SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                WHERE user_id=? AND set_id=?;
                """
            do
            {
                _ = try _database.run(_updateSQL, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, setId)
            }
            catch
            {
                return rollback(_message: "failed to update set_progress")
            }

        }
        else
        {
            // update set progress
            let _insertSQL =
                """
                INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                VALUES (?,?,?,?,?,?,?);
                """
            do
            {
                _ = try _database.run(_insertSQL, userId, setId, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
            }
            catch
            {
                return rollback(_message: "failed to insert set_progress")
            }

        }

        // get current theta for calibration
        var _currentTheta: Double = 0.0
        let _sqlTheta =
            """
            SELECT user_theta
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """

        let _thetaStatement = {
            do {
                return Optional(try _database.prepare(_sqlTheta, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _thetaStatement?.makeIterator().next()
        {
            if let _theta = _row[0] as? Double
            {
                _currentTheta = _theta
            }
            else if let _theta = _row[0] as? Int64
            {
                _currentTheta = Double(_theta)
            }
            else if let _theta = _row[0] as? Int
            {
                _currentTheta = Double(_theta)
            }
        }

        if !updateUserTheta(database: _database, userId: userId, setId: setId, cards: _answeredCards, currentTheta: _currentTheta) {return rollback(_message: "failed to update user_theta")}

        return .success((sessionId: _sessionId, roundId: _roundId))
    }

    // predicts success chance from theta and difficulty (rasch model prediction)
    private static func predictedProbability(theta: Double, difficulty: Double) -> Double
    {
        let _raw = 1.0 / (1.0 + exp(-(theta - difficulty)))
        return max(0.05, min(0.95, _raw))
    }

    // updates stored theta using round performance
    private func updateUserTheta(database: Connection?, userId: Int, setId: Int, cards: [LadderCard], currentTheta: Double = 0.0) -> Bool
    {
        // see if there is a active database connection
        guard let _database = database
        else
        {
            return false
        }

        // collect signed errors from answered cards
        var _errorSum = 0.0
        var _errorCount = 0

        for _card in cards
        {
            // skip unanswered flashcards
            guard let _isCorrect = _card.isCorrect
            else
            {
                continue
            }

            // predicts probability with rasch model
            let _predicted = LadderSessionDao.predictedProbability(theta: currentTheta, difficulty: _card.difficulty)

            var _actual = 0.0
            if _isCorrect
            {
                _actual = 1.0
            }
            _errorSum += (_actual - _predicted)
            _errorCount += 1
        }

        // keeps theta unchanged if no cards are answered
        if _errorCount == 0 {return true}

        //  mean error for the round
        let _meanError = _errorSum / Double(_errorCount)

        // reads prev theta from set_progress
        let _sqlSelect =
            """
            SELECT user_theta
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """
        let _selectStatement: Statement
        do
        {
            _selectStatement = try _database.prepare(_sqlSelect, userId, setId)
        }
        catch
        {
            return false
        }
        guard let _row = _selectStatement.makeIterator().next()
        else
        {
            return false
        }

        // converts stored theta into double
        var _oldTheta: Double = 0.0
        if let _theta = _row[0] as? Double
        {
            _oldTheta = _theta
        }
        else if let _theta = _row[0] as? Int64
        {
            _oldTheta = Double(_theta)
        }
        else if let _theta = _row[0] as? Int
        {
            _oldTheta = Double(_theta)
        }

        // moves theta slightly toward mean error
        let _lambda = 0.5
        var _newTheta = _oldTheta * (1 - _lambda) + _meanError * _lambda
        _newTheta = max(-3.0, min(3.0, _newTheta))

        // writes updated theta into set_progress
        let _sqlUpdate =
            """
            UPDATE set_progress
            SET user_theta=?
            WHERE user_id=? AND set_id=?;
            """
        return (try? _database.run(_sqlUpdate, _newTheta, userId, setId)) != nil
    }

    // insert aborted round
    func persistAbortedRound(userId: Int, setId: Int, level: Int, cardsAnswered: Int, answeredCards: [LadderCard]) -> Swift.Result<Int64, LadderPersistenceError>
    {

        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            let _message = "failed to open database"
            return .failure(.databaseError(_message))
        }
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // processes rollback
        func rollback(_message: String) -> Swift.Result<Int64, LadderPersistenceError>
        {
            do {
                _ = try _database.run("ROLLBACK;")
            }
            catch {
                _ = error
            }
            return .failure(.databaseError(_message))
        }

        var _sessionId: Int64 = 0
        let _sqlSelect =
            """
            SELECT id
            FROM ladder_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NULL
            LIMIT 1;
            """

        let _selectStatement = {
            do {
                return Optional(try _database.prepare(_sqlSelect, userId, setId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _selectStatement?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _sessionId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _sessionId = Int64(_id)
            }
        }
        else
        {
            let _message = "failed to query session"
            return rollback(_message: _message)
        }


        if _sessionId == 0
        {
            let _nextIdOption = DatabaseManager.nextAvailableId(database: _database, table: "ladder_sessions")
            let _nextId: Int64
            if let _value = _nextIdOption
            {
                _nextId = _value
            }
            else
            {
                _nextId = 1
            }
            let _sqlInsert =
                """
                INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score)
                VALUES (?, ?, ?, ?, 0, 1, 0.0);
                """

            let _now = ISO8601DateFormatter().string(from: Date())
            do
            {
                _ = try _database.run(_sqlInsert, _nextId, userId, setId, _now)
            }
            catch
            {
                return rollback(_message: "failed to insert session")
            }
            _sessionId = Int64(_nextId)
        }


        let _nextRoundIdOption = DatabaseManager.nextAvailableId(database: _database, table: "ladder_rounds")
        let _nextRoundId: Int64
        if let _value = _nextRoundIdOption
        {
            _nextRoundId = _value
        }
        else
        {
            _nextRoundId = 1
        }
        let _sqlInsertRound =
            """
            INSERT INTO ladder_rounds ( id, session_id, level, ended_at, accuracy, avg_response_time_seconds, cards_answered, cards_correct, result )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
            """

        var _roundId: Int64 = 0
        var _correctCount = 0
        for _card in answeredCards
        {
            if _card.isCorrect == true
            {
                _correctCount += 1
            }
        }
        let _accuracy: Double
        if cardsAnswered > 0
        {
            _accuracy = Double(_correctCount) / Double(cardsAnswered)
        }
        else
        {
            _accuracy = 0.0
        }
        var _totalTime = 0.0
        var _timeCount = 0
        for _card in answeredCards
        {
            if let _time = _card.responseTime
            {
                _totalTime += _time
                _timeCount += 1
            }
        }
        let _averageResponseTime: Double
        if _timeCount == 0
        {
            _averageResponseTime = 0.0
        }
        else
        {
            _averageResponseTime = _totalTime / Double(_timeCount)
        }
        let _now = ISO8601DateFormatter().string(from: Date())
        _roundId = Int64(_nextRoundId)

        let _sqlInsertItem =
            """
            INSERT INTO ladder_round_items ( id, round_id, flashcard_id, response_time_seconds, is_correct, difficulty, sm2_quality_q )
            VALUES (?, ?, ?, ?, ?, ?, ?);
            """
        do
        {
            _ = try _database.run(_sqlInsertRound, _roundId, _sessionId, level, _now, _accuracy, _averageResponseTime, cardsAnswered, _correctCount, "aborted")
        }
        catch
        {
            return rollback(_message: "failed to insert round")
        }

        for card in answeredCards
        {
            guard let _flashcardId = card.flashcardId
            else
            {
                continue
            }
            guard let _isCorrect = card.isCorrect
            else
            {
                continue
            }
            guard let _responseTime = card.responseTime
            else
            {
                continue
            }
            guard let _sm2Quality = card.sm2Quality
            else
            {
                continue
            }
            let _nextItemIdOption = DatabaseManager.nextAvailableId(database: _database, table: "ladder_round_items")
            let _nextItemId: Int64
            if let _value = _nextItemIdOption
            {
                _nextItemId = _value
            }
            else
            {
                _nextItemId = 1
            }
            var _isCorrectValue = 0
            if _isCorrect
            {
                _isCorrectValue = 1
            }
            do
            {
                _ = try _database.run(_sqlInsertItem, _nextItemId, _roundId, _flashcardId, _responseTime, _isCorrectValue, card.difficulty, _sm2Quality)
            }
            catch
            {
                return rollback(_message: "failed to insert round item")
            }
        }


        return .success(_roundId)
    }


    // update difficulty
    private func updateFlashcardProgressDifficulty(database: Connection?, flashcardId: Int, userId: Int, timeAdjustedDifficulty: Double)
    {
        guard let _database = database
        else
        {
            return
        }

        // get current avg_difficulty to calculate simple average
        let _selectSQL =
            """
            SELECT avg_difficulty
            FROM flashcard_progress
            WHERE user_id=? AND flashcard_id=?
            LIMIT 1;
            """

        var _existingDifficulty: Double = 0.0
        var _recordExists = false

        let _selectStatement = {
            do {
                return Optional(try _database.prepare(_selectSQL, userId, flashcardId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _selectStatement?.makeIterator().next()
        {
            if let _diff = _row[0] as? Double
            {
                _existingDifficulty = _diff
                _recordExists = true
            }
            else if let _diff = _row[0] as? Int64
            {
                _existingDifficulty = Double(_diff)
                _recordExists = true
            }
            else if let _diff = _row[0] as? Int
            {
                _existingDifficulty = Double(_diff)
                _recordExists = true
            }
        }

        let _newDifficulty: Double
        if _recordExists && _existingDifficulty > 0.0
        {
            // ema for difficulty
            let _alpha: Double = 0.3
            _newDifficulty = _alpha * timeAdjustedDifficulty + (1.0 - _alpha) * _existingDifficulty
        }
        else
        {
            // first attempt - use time-adjusted difficulty directly
            _newDifficulty = timeAdjustedDifficulty
        }

        // update the avg_difficulty field only
        let _updateSQL =
            """
            UPDATE flashcard_progress
            SET avg_difficulty=?
            WHERE user_id=? AND flashcard_id=?;
            """

        do {
            _ = try _database.run(_updateSQL, _newDifficulty, userId, flashcardId)
        }
        catch {
            _ = error
        }
    }

    // analytics queries

    // get comprehensive analytics data for Memory Ladder sessions
    func getAnalyticsData(userId: Int, setId: Int) -> MLAnalyticsData?
    {

        // open the database
        guard let _database = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        else
        {
            return nil
        }

        // enable foreign keys
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // get aggregated stats
        let _statsSQL: String
        if setId == 0
        {
            _statsSQL =
                """
                SELECT COUNT(*) as total_sessions, SUM(total_rounds) as total_rounds, MAX(highest_level_reached) as highest_level, AVG(CAST(highest_level_reached AS REAL)) as avg_level, SUM(total_score) as total_score, AVG(total_score) as avg_score
                FROM ladder_sessions
                WHERE user_id=? AND ended_at IS NOT NULL;
                """

        }
        else
        {
            _statsSQL =
                """
                SELECT COUNT(*) as total_sessions, SUM(total_rounds) as total_rounds, MAX(highest_level_reached) as highest_level, AVG(CAST(highest_level_reached AS REAL)) as avg_level, SUM(total_score) as total_score, AVG(total_score) as avg_score
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
                """

        }

        var _totalSessions: Int = 0
        var _totalRounds: Int = 0
        var _highestLevel: Int = 0
        var _averageLevel: Double = 0.0
        var _totalScore: Double = 0.0
        var _averageScore: Double = 0.0

        // return recent sessions
        if setId == 0
        {
            let _statement = {
                do {
                    return Optional(try _database.prepare(_statsSQL, userId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _statement?.makeIterator().next()
            {
                if let _total = _row[0] as? Int64
                {
                    _totalSessions = Int(_total)
                }
                else if let _total = _row[0] as? Int
                {
                    _totalSessions = _total
                }

                if let _rounds = _row[1] as? Int64
                {
                    _totalRounds = Int(_rounds)
                }
                else if let _rounds = _row[1] as? Int
                {
                    _totalRounds = _rounds
                }

                if let _level = _row[2] as? Int64
                {
                    _highestLevel = Int(_level)
                }
                else if let _level = _row[2] as? Int
                {
                    _highestLevel = _level
                }

                if let _average = _row[3] as? Double
                {
                    _averageLevel = _average
                }
                else if let _average = _row[3] as? Int64
                {
                    _averageLevel = Double(_average)
                }
                else if let _average = _row[3] as? Int
                {
                    _averageLevel = Double(_average)
                }

                if let _score = _row[4] as? Double
                {
                    _totalScore = _score
                }
                else if let _score = _row[4] as? Int64
                {
                    _totalScore = Double(_score)
                }
                else if let _score = _row[4] as? Int
                {
                    _totalScore = Double(_score)
                }

                if let _average = _row[5] as? Double
                {
                    _averageScore = _average
                }
                else if let _average = _row[5] as? Int64
                {
                    _averageScore = Double(_average)
                }
                else if let _average = _row[5] as? Int
                {
                    _averageScore = Double(_average)
                }
            }
        }
        else
        {
            let _statement = {
                do {
                    return Optional(try _database.prepare(_statsSQL, userId, setId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _statement?.makeIterator().next()
            {
                if let _total = _row[0] as? Int64
                {
                    _totalSessions = Int(_total)
                }
                else if let _total = _row[0] as? Int
                {
                    _totalSessions = _total
                }

                if let _rounds = _row[1] as? Int64
                {
                    _totalRounds = Int(_rounds)
                }
                else if let _rounds = _row[1] as? Int
                {
                    _totalRounds = _rounds
                }

                if let _level = _row[2] as? Int64
                {
                    _highestLevel = Int(_level)
                }
                else if let _level = _row[2] as? Int
                {
                    _highestLevel = _level
                }

                if let _average = _row[3] as? Double
                {
                    _averageLevel = _average
                }
                else if let _average = _row[3] as? Int64
                {
                    _averageLevel = Double(_average)
                }
                else if let _average = _row[3] as? Int
                {
                    _averageLevel = Double(_average)
                }

                if let _score = _row[4] as? Double
                {
                    _totalScore = _score
                }
                else if let _score = _row[4] as? Int64
                {
                    _totalScore = Double(_score)
                }
                else if let _score = _row[4] as? Int
                {
                    _totalScore = Double(_score)
                }


                if let _average = _row[5] as? Double
                {
                    _averageScore = _average
                }
                else if let _average = _row[5] as? Int64
                {
                    _averageScore = Double(_average)
                }
                else if let _average = _row[5] as? Int
                {
                    _averageScore = Double(_average)
                }
            }
        }

        // get recent sessions (setId == 0 means "All Sets")
        let _recentSessionsSQL: String
        if setId == 0
        {
            _recentSessionsSQL =
                """
                SELECT id, total_rounds, highest_level_reached, total_score, started_at, ended_at
                FROM ladder_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC
                LIMIT 10;
                """

        }
        else
        {
            _recentSessionsSQL =
                """
                SELECT id, total_rounds, highest_level_reached, total_score, started_at, ended_at
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC
                LIMIT 10;
                """

        }

        var _recentSessions: [MLSessionSummary] = []

        // return recent sessions
        if setId == 0
        {
            if let _statement = try? _database.prepare(_recentSessionsSQL, userId)
            {
                for _row in _statement
                {
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }

                    var _rounds = 0
                    if let _r = _row[1] as? Int64
                    {
                        _rounds = Int(_r)
                    }
                    else if let _r = _row[1] as? Int
                    {
                        _rounds = _r
                    }

                    var _level = 0
                    if let _l = _row[2] as? Int64
                    {
                        _level = Int(_l)
                    }
                    else if let _l = _row[2] as? Int
                    {
                        _level = _l
                    }


                    var _score = 0.0
                    if let _s = _row[3] as? Double
                    {
                        _score = _s
                    }
                    else if let _s = _row[3] as? Int64
                    {
                        _score = Double(_s)
                    }
                    else if let _s = _row[3] as? Int
                    {
                        _score = Double(_s)
                    }


                    var _startDate = Date()
                    if let _startString = _row[4] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }

                    var _endDate: Date?
                    if let _endString = _row[5] as? String
                    {
                        _endDate = ISO8601DateFormatter().date(from: _endString)
                    }

                    var _duration: TimeInterval?
                    if let _end = _endDate
                    {
                        _duration = _end.timeIntervalSince(_startDate)
                    }


                    _recentSessions.append(MLSessionSummary(sessionId: _sessionId, totalRounds: _rounds, highestLevel: _level, totalScore: _score, sessionDate: _startDate, duration: _duration))
                }
            }
        }
        else
        {
            if let _statement = try? _database.prepare(_recentSessionsSQL, userId, setId)
            {
                for _row in _statement
                {
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }

                    var _rounds = 0
                    if let _r = _row[1] as? Int64
                    {
                        _rounds = Int(_r)
                    }
                    else if let _r = _row[1] as? Int
                    {
                        _rounds = _r
                    }

                    var _level = 0
                    if let _l = _row[2] as? Int64
                    {
                        _level = Int(_l)
                    }
                    else if let _l = _row[2] as? Int
                    {
                        _level = _l
                    }

                    var _score = 0.0
                    if let _s = _row[3] as? Double
                    {
                        _score = _s
                    }
                    else if let _s = _row[3] as? Int64
                    {
                        _score = Double(_s)
                    }
                    else if let _s = _row[3] as? Int
                    {
                        _score = Double(_s)
                    }

                    var _startDate = Date()
                    if let _startString = _row[4] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }

                    var _endDate: Date?
                    if let _endString = _row[5] as? String
                    {
                        _endDate = ISO8601DateFormatter().date(from: _endString)
                    }


                    var _duration: TimeInterval?
                    if let _end = _endDate
                    {
                        _duration = _end.timeIntervalSince(_startDate)
                    }

                    _recentSessions.append(MLSessionSummary(sessionId: _sessionId, totalRounds: _rounds, highestLevel: _level, totalScore: _score, sessionDate: _startDate, duration: _duration))
                }
            }
        }

        return MLAnalyticsData(totalSessions: _totalSessions, totalRounds: _totalRounds, highestLevelReached: _highestLevel, averageLevel: _averageLevel, totalScore: _totalScore, averageScore: _averageScore, recentSessions: _recentSessions)
    }


    // get all sessions for a user and set
    func getAllSessions(userId: Int, setId: Int) -> [MLSessionSummary]
    {

        // open the database
        guard let _database = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        else
        {
            return []
        }

        // enable foreign keys
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        var _sessions: [MLSessionSummary] = []

        // setId == 0 means "All Sets"
        let _sessionsSQL: String
        if setId == 0
        {
            _sessionsSQL =
                """
                SELECT id, total_rounds, highest_level_reached, total_score, started_at, ended_at
                FROM ladder_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
                """

        }
        else
        {
            _sessionsSQL =
                """
                SELECT id, total_rounds, highest_level_reached, total_score, started_at, ended_at
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
                """

        }


        // return all sessions
        if setId == 0
        {
            if let _statement = try? _database.prepare(_sessionsSQL, userId)
            {
                for _row in _statement
                {
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }

                    var _rounds = 0
                    if let _r = _row[1] as? Int64
                    {
                        _rounds = Int(_r)
                    }
                    else if let _r = _row[1] as? Int
                    {
                        _rounds = _r
                    }

                    var _level = 0
                    if let _l = _row[2] as? Int64
                    {
                        _level = Int(_l)
                    }
                    else if let _l = _row[2] as? Int
                    {
                        _level = _l
                    }

                    var _score = 0.0
                    if let _s = _row[3] as? Double
                    {
                        _score = _s
                    }
                    else if let _s = _row[3] as? Int64
                    {
                        _score = Double(_s)
                    }
                    else if let _s = _row[3] as? Int
                    {
                        _score = Double(_s)
                    }

                    var _startDate = Date()
                    if let _startString = _row[4] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }

                    var _duration: TimeInterval?
                    if let _endString = _row[5] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _endString)
                        {
                            _duration = _date.timeIntervalSince(_startDate)
                        }
                    }

                    _sessions.append(MLSessionSummary(sessionId: _sessionId, totalRounds: _rounds, highestLevel: _level, totalScore: _score, sessionDate: _startDate, duration: _duration))
                }
            }
        }
        else
        {
            if let _statement = try? _database.prepare(_sessionsSQL, userId, setId)
            {
                for _row in _statement
                {
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }

                    var _rounds = 0
                    if let _r = _row[1] as? Int64
                    {
                        _rounds = Int(_r)
                    }
                    else if let _r = _row[1] as? Int
                    {
                        _rounds = _r
                    }

                    var _level = 0
                    if let _l = _row[2] as? Int64
                    {
                        _level = Int(_l)
                    }
                    else if let _l = _row[2] as? Int
                    {
                        _level = _l
                    }


                    var _score = 0.0
                    if let _s = _row[3] as? Double
                    {
                        _score = _s
                    }
                    else if let _s = _row[3] as? Int64
                    {
                        _score = Double(_s)
                    }
                    else if let _s = _row[3] as? Int
                    {
                        _score = Double(_s)
                    }

                    var _startDate = Date()
                    if let _startString = _row[4] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }

                    var _duration: TimeInterval?
                    if let _endString = _row[5] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _endString)
                        {
                            _duration = _date.timeIntervalSince(_startDate)
                        }
                    }

                    _sessions.append(MLSessionSummary(sessionId: _sessionId, totalRounds: _rounds, highestLevel: _level, totalScore: _score, sessionDate: _startDate, duration: _duration))
                }
            }
        }

        return _sessions
    }

    // get session detail
    func getSessionDetail(sessionId: Int64) -> MLSessionDetail?
    {

        // open the database
        guard let _database = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        else
        {
            return nil
        }

        // enable foreign keys
        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // get session info
        let _sessionSQL =
            """
            SELECT total_rounds, highest_level_reached, total_score, started_at, ended_at
            FROM ladder_sessions
            WHERE id=?;
            """

        var _totalRounds: Int = 0
        var _highestLevel: Int = 1
        var _totalScore: Double = 0.0
        var _startDate = Date()
        var _endDate: Date?
        var _duration: TimeInterval?

        let _sessionStatement = {
            do {
                return Optional(try _database.prepare(_sessionSQL, sessionId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _sessionStatement?.makeIterator().next()
        {
            if let _rounds = _row[0] as? Int64
            {
                _totalRounds = Int(_rounds)
            }
            else if let _rounds = _row[0] as? Int
            {
                _totalRounds = _rounds
            }

            if let _level = _row[1] as? Int64
            {
                _highestLevel = Int(_level)
            }
            else if let _level = _row[1] as? Int
            {
                _highestLevel = _level
            }

            if let _score = _row[2] as? Double
            {
                _totalScore = _score
            }
            else if let _score = _row[2] as? Int64
            {
                _totalScore = Double(_score)
            }
            else if let _score = _row[2] as? Int
            {
                _totalScore = Double(_score)
            }

            if let _startString = _row[3] as? String
            {
                if let _date = ISO8601DateFormatter().date(from: _startString)
                {
                    _startDate = _date
                }
            }

            if let _endString = _row[4] as? String
            {
                if let _date = ISO8601DateFormatter().date(from: _endString)
                {
                    _endDate = _date
                    _duration = _date.timeIntervalSince(_startDate)
                }
            }
        }

        // get rounds for this session
        let _roundsSQL =
            """
            SELECT id, level, score, started_at, ended_at
            FROM ladder_rounds
            WHERE session_id=?
            ORDER BY started_at ASC;
            """

        var _rounds: [MLRoundSummary] = []

        if let _roundsStatement = try? _database.prepare(_roundsSQL, sessionId)
        {
            for _row in _roundsStatement
            {
                var _roundId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _roundId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _roundId = Int64(_id)
                }

                var _level = 0
                if let _l = _row[1] as? Int64
                {
                    _level = Int(_l)
                }
                else if let _l = _row[1] as? Int
                {
                    _level = _l
                }

                var _score = 0.0
                if let _s = _row[2] as? Double
                {
                    _score = _s
                }
                else if let _s = _row[2] as? Int64
                {
                    _score = Double(_s)
                }
                else if let _s = _row[2] as? Int
                {
                    _score = Double(_s)
                }


                var _roundStartDate = Date()
                if let _startString = _row[3] as? String
                {
                    if let _date = ISO8601DateFormatter().date(from: _startString)
                    {
                        _roundStartDate = _date
                    }
                }

                var _roundEndDate: Date?
                var _roundDuration: TimeInterval?
                if let _endString = _row[4] as? String
                {
                    if let _date = ISO8601DateFormatter().date(from: _endString)
                    {
                        _roundEndDate = _date
                        _roundDuration = _date.timeIntervalSince(_roundStartDate)
                    }
                }

                // get round items for accuracy calculation
                let _getItemsSQL =
                    """
                    SELECT is_correct
                    FROM ladder_round_items
                    WHERE round_id=?;
                    """

                var _cardsAnswered = 0
                var _correctAnswers = 0

                if let _itemsStatement = try? _database.prepare(_getItemsSQL, _roundId)
                {
                    for _itemRow in _itemsStatement
                    {
                        _cardsAnswered += 1
                        var _isCorrect: Int64 = 0
                        if let _correct = _itemRow[0] as? Int64
                        {
                            _isCorrect = _correct
                        }
                        else if let _correct = _itemRow[0] as? Int
                        {
                            _isCorrect = Int64(_correct)
                        }
                        if _isCorrect == 1
                        {
                            _correctAnswers += 1
                        }
                    }
                }

                let _accuracy: Double
                if _cardsAnswered > 0
                {
                    _accuracy = Double(_correctAnswers) / Double(_cardsAnswered)
                }
                else
                {
                    _accuracy = 0.0
                }

                _rounds.append(MLRoundSummary(roundId: _roundId, level: _level, score: _score, startDate: _roundStartDate, endDate: _roundEndDate, duration: _roundDuration, cardsAnswered: _cardsAnswered, correctAnswers: _correctAnswers, accuracy: _accuracy))
            }
        }

        return MLSessionDetail(sessionId: sessionId, totalRounds: _totalRounds, highestLevel: _highestLevel, totalScore: _totalScore, startDate: _startDate, endDate: _endDate, duration: _duration, rounds: _rounds)
    }


}
