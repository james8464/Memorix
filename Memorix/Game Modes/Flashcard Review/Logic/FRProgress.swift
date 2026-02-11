import Foundation
import SQLite


// progress Update Logic
func updateFlashcardProgress(flashcard: (term: String, definition: String), quality: Int, setName: String) //OBJECTIVE GM-1.4, SS-3.2
{
    guard let _root = UserSession.getCurrentUserRoot()
    else
    {
        return
    }
    let _plainTerm = MarkupParser.stripMarkup(flashcard.term)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    let _plainDef = MarkupParser.stripMarkup(flashcard.definition)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    guard let _setURL = AllSetsActions.findSetFileURL(named: setName, under: _root)
    else
    {
        return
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
        // resolve user id
        guard let _username = UserSession.currentUsername
        else
        {
            return
        }
        guard let _userId = SetPersistence.databaseUserId(for: _username, database: _database)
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

        var _flashcardId: Int64 = 0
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

        if _flashcardId == 0
        {
            let _nextFlashIdOption = DatabaseManager.nextAvailableId(database: _database, table: "flashcards")
            let _nextFlashId: Int64
            if let _value = _nextFlashIdOption
            {
                _nextFlashId = _value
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
                return
            }
        }

        // update progress
        DatabaseOperations.updateFlashcardProgress(userId: Int64(_userId), flashcardId: _flashcardId, quality: quality)
    }
}
