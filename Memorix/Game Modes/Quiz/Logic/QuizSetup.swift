import Foundation
import SwiftUI
import SQLite

extension QuizViewModel //OBJECTIVE GM-2.1
{
    // processes start quiz
    func startQuiz()
    {
        setupDatabaseAndSession()
        Task
        {
            @MainActor in
            var _attempts = 0
            while _attempts < 20
            {
                let _hasCards = !self.session.cards.isEmpty
                if _hasCards
                {
                    break
                }
                _attempts += 1
                do {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch {
                    // sleep failed, carry on
                }
            }
            self.prepareQuestions()
            self.loadCurrentQuestion()
        }
    }

    // processes setup database and session
    private func setupDatabaseAndSession()
    {
        let setName = session.setName
        let userId = self.userId

        DispatchQueue.global(qos: .userInitiated).async
        {
            do {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch {
                return
            }
            guard let database = try? Connection(DatabaseManager.databaseURL.path)
            else
            {
                return
            }
            DispatchQueue.main.async
            {
                self.database = database
            }
            do {
                _ = try database.run("PRAGMA foreign_keys = ON;")
            }
            catch {
                _ = error
            }
            if let userId = userId,
               let setURL = UserSession.getSetURL(for: setName)
            {
                let sql =
                    """
                    SELECT id
                    FROM flashcard_sets
                    WHERE user_id = ? AND file_path = ?
                    LIMIT 1;
                    """

                let stmt = {
                    do {
                        return Optional(try database.prepare(sql, userId, setURL.path))
                    }
                    catch {
                        return nil
                    }
                }()
                if let row = stmt?.makeIterator().next()
                {
                    var setId: Int64 = 0
                    if let id = row[0] as? Int64
                    {
                        setId = id
                    }
                    else if let id = row[0] as? Int
                    {
                        setId = Int64(id)
                    }
                    DispatchQueue.main.async
                    {
                        self.setId = setId
                        if setId != 0 && !self.sessionStarted
                        {
                            GameSessionTracker.shared.startSession(userId: userId, setId: Int(setId), mode: GameMode.quiz)
                            self.sessionStarted = true
                        }
                    }
                }
                else
                {
                    let byNameSQL =
                        """
                        SELECT id
                        FROM flashcard_sets
                        WHERE user_id = ? AND name = ?
                        LIMIT 1;
                        """

                    let byNameStatement = {
                        do {
                            return Optional(try database.prepare(byNameSQL, userId, setName))
                        }
                        catch {
                            return nil
                        }
                    }()
                    if let row = byNameStatement?.makeIterator().next()
                    {
                        var setId: Int64 = 0
                        if let id = row[0] as? Int64
                        {
                            setId = id
                        }
                        else if let id = row[0] as? Int
                        {
                            setId = Int64(id)
                        }
                        DispatchQueue.main.async
                        {
                            self.setId = setId
                            if setId != 0 && !self.sessionStarted
                            {
                                GameSessionTracker.shared.startSession(userId: userId, setId: Int(setId), mode: GameMode.quiz)
                                self.sessionStarted = true
                            }
                        }
                    }
                }
            }
        }
    }

    // processes ensure flashcard id
    func ensureFlashcardId(for question: Flashcard) -> Int64?
    {
        guard let database = database
        else
        {
            return nil
        }

        let term = question.plainTerm
        let definition = question.plainDefinition

        let findSQL =
            """
            SELECT id
            FROM flashcards
            WHERE set_id = ? AND ( (term = ? AND definition = ?) OR (term = ? AND definition = ?) )
            LIMIT 1;
            """

        let stmt = {
            do {
                return Optional(try database.prepare(findSQL, setId, term, definition, definition, term))
            }
            catch {
                return nil
            }
        }()
        if let row = stmt?.makeIterator().next()
        {
            if let id = row[0] as? Int64
            {
                return id
            }
            else if let id = row[0] as? Int
            {
                return Int64(id)
            }
        }

        return nil
    }
}
