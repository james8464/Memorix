import SwiftUI
import SQLite

// looks up a flashcard id using term and definition
func ensureBlocksFlashcardId(question: Flashcard, database: Connection?, setId: Int?) -> Int64? //OBJECTIVE GM-3.1
{
    guard let _database = database
    else
    {
        return nil
    }
    guard let _setId = setId
    else
    {
        return nil
    }

    let _term = question.plainTerm
    let _definition = question.plainDefinition

    var _flashcardId: Int64 = 0


    // checks whether the flashcard already exists
    let _sqlFind =
        """
        SELECT id
        FROM flashcards
        WHERE set_id=? AND term=? AND definition=?
        LIMIT 1;
        """

    let _findStatement = {
        do {
            return Optional(try _database.prepare(_sqlFind, _setId, _term, _definition))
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

    // inserts a new flashcard when none is found
    if _flashcardId == 0
    {
        let _nextIdOption = DatabaseManager.nextAvailableId(database: _database, table: "flashcards")
        let _nextId: Int64
        if let _value = _nextIdOption
        {
            _nextId = _value
        }
        else
        {
            _nextId = 1
        }

        let _insertSql =
            """
            INSERT INTO flashcards (id, set_id, term, definition)
            VALUES (?,?,?,?);
            """

        do
        {
            try _database.run(_insertSql, _nextId, _setId, _term, _definition)
            _flashcardId = Int64(_nextId)
        }
        catch
        {
            return nil
        }
    }


    if _flashcardId == 0
    {
        return nil
    }


    return _flashcardId
}
