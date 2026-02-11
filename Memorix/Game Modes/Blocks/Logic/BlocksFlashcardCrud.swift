import SwiftUI
import SQLite

// resolves or inserts a flashcard row and returns its id
func findBlocksFlashcard(term: String, definition: String, setId: Int, database: Connection) -> Int64? //OBJECTIVE GM-3.1
{
    // checks for an existing flashcard row
    let _sql =
        """
        SELECT id
        FROM flashcards
        WHERE set_id=? AND term=? AND definition=?
        LIMIT 1;
        """

    let _statement = {
        do {
            return Optional(try database.prepare(_sql, setId, term, definition))
        }
        catch {
            return nil
        }
    }()
    if let _row = _statement?.makeIterator().next()
    {
        if let _id = _row[0] as? Int64
        {
            return _id
        }
        else if let _id = _row[0] as? Int
        {
            return Int64(_id)
        }
    }
    return nil
}

// inserts a new flashcard row
func createBlocksFlashcard(term: String, definition: String, setId: Int, database: Connection) -> Int64?
{
    // finds the next available id
    guard let _nextId = DatabaseManager.nextAvailableId(database: database, table: "flashcards")
    else
    {
        return nil
    }

    // inserts the new row
    let _sql =
        """
        INSERT INTO flashcards (id, set_id, term, definition)
        VALUES (?,?,?,?);
        """

    do
    {
        try database.run(_sql, _nextId, setId, term, definition)
        return _nextId
    }
    catch
    {
        return nil
    }
}

// finds an existing flashcard or creates a new one
func findOrCreateBlocksFlashcard(question: Flashcard, setId: Int?, database: Connection?) -> Int64?
{
    // unwraps the required values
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

    // term and definition are the matching keys
    let _term = question.plainTerm
    let _definition = question.plainDefinition
    if let _existingId = findBlocksFlashcard(term: _term, definition: _definition, setId: _setId, database: _database)
    {
        return _existingId
    }

    return createBlocksFlashcard(term: _term, definition: _definition, setId: _setId, database: _database)
}
