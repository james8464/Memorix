import Foundation
import SwiftUI
import SQLite


@MainActor
class QuizViewModel: ObservableObject //OBJECTIVE GM-2.1
{
    @Published var currentQuestionIndex: Int
    @Published var currentQuestion: Flashcard?
    @Published var answerOptions: [String]
    @Published var selectedAnswerIndex: Int?
    @Published var isAnswerCorrect: Bool?
    @Published var score: Int
    @Published var isQuizFinished: Bool
    @Published var typedAnswer: String = ""
    @Published var isTypedAnswerMode: Bool = false

    @Published var showSummary: Bool = false
    @Published var summaryData: QuizSummary? = nil

    @Published var matchResult: EvaluationResult?
    @Published var userAnswer: String = ""
    @Published var correctAnswer: String = ""

    @Published var aiVerificationResult: AIVerificationResult?
    @Published var isVerifyingWithAI: Bool = false
    @Published var aiDownloadProgress: Double = 0.0
    @Published var isDownloadingAI: Bool = false

    let session: QuizSession

    let scheduler = SM2Scheduler()
    var database: Connection?
    var setId: Int64 = 0
    var userId: Int?
    {
        return session.userId
    }

    // quiz progress arrays
    var questionOrder: [Flashcard]
    var userSelections: [Int?] = []
    var answerCorrectness: [Bool?] = []
    var optionsForEachQuestion: [[String]?] = []
    var typedAnswers: [String] = []
    var almostModalProcessed: Bool = false

    var sessionStartTime: Date = Date()

    // session tracking flags
    var sessionStarted: Bool = false
    var sessionEnded: Bool = false

    // check for any answers
    var hasAnyAnswers: Bool
    {
        return userSelections.contains { $0 != nil } || typedAnswers.contains { !$0.isEmpty }
    }

    // initialisation

    init(session: QuizSession)
    {
        self.session = session
        currentQuestionIndex = 0
        answerOptions = []
        selectedAnswerIndex = nil
        isAnswerCorrect = nil
        score = 0
        isQuizFinished = false
        questionOrder = []
        currentQuestion = nil
        sessionStartTime = Date()
        startQuiz()
    }

}

extension QuizViewModel
{
    // starts quiz setup
    func startQuiz()
    {
        setupDatabaseAndSession()

        Task
        {
            @MainActor in

            var _attempts = 0

            while _attempts < 20 && (self.session.cards.isEmpty || self.setId == 0)
            {
                _attempts += 1

                do
                {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch
                {
                    // sleep failed, carry on
                }
            }

            self.prepareQuestions()
            self.loadCurrentQuestion()
        }
    }

    // sets up quiz session
    private func setupDatabaseAndSession()
    {
        let _setName = session.setName
        let _userId = self.userId

        DispatchQueue.global(qos: .userInitiated).async
        {
            func findQuizSetId(database: Connection, sql: String, userId: Int, value: String) -> Int64?
            {
                let _statement: Statement

                do
                {
                    _statement = try database.prepare(sql, userId, value)
                }
                catch
                {
                    return nil
                }

                guard let _row = _statement.makeIterator().next()
                else
                {
                    return nil
                }

                if let _id = _row[0] as? Int64
                {
                    return _id
                }

                if let _id = _row[0] as? Int
                {
                    return Int64(_id)
                }

                return nil
            }

            do
            {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch
            {
                return
            }

            guard let _database = try? Connection(DatabaseManager.databaseURL.path)
            else
            {
                return
            }

            DispatchQueue.main.async
            {
                self.database = _database
            }

            do
            {
                _ = try _database.run("PRAGMA foreign_keys = ON;")
            }
            catch
            {
                _ = error
            }

            guard let _resolvedUserId = _userId
            else
            {
                return
            }

            guard let _setURL = UserSession.getSetURL(for: _setName)
            else
            {
                return
            }

            let _pathSql =
                """
                SELECT id
                FROM flashcard_sets
                WHERE user_id = ? AND file_path = ?
                LIMIT 1;
                """

            if let _setId = findQuizSetId(database: _database, sql: _pathSql, userId: _resolvedUserId, value: _setURL.path)
            {
                DispatchQueue.main.async
                {
                    self.finishQuizSessionSetup(userId: _resolvedUserId, setId: _setId)
                }

                return
            }

            let _nameSql =
                """
                SELECT id
                FROM flashcard_sets
                WHERE user_id = ? AND name = ?
                LIMIT 1;
                """

            if let _setId = findQuizSetId(database: _database, sql: _nameSql, userId: _resolvedUserId, value: _setName)
            {
                DispatchQueue.main.async
                {
                    self.finishQuizSessionSetup(userId: _resolvedUserId, setId: _setId)
                }
            }
        }
    }

    // stores session ids
    private func finishQuizSessionSetup(userId: Int, setId: Int64)
    {
        self.setId = setId

        if setId != 0 && !self.sessionStarted
        {
            GameSessionTracker.shared.startSession(userId: userId, setId: Int(setId), mode: GameMode.quiz)
            self.sessionStarted = true
        }
    }

    // ensures flashcard id
    func ensureFlashcardId(for question: Flashcard) -> Int64?
    {
        guard let _database = database
        else
        {
            return nil
        }

        let _term = question.plainTerm
        let _definition = question.plainDefinition

        let _sql =
            """
            SELECT id
            FROM flashcards
            WHERE set_id = ? AND ((term = ? AND definition = ?) OR (term = ? AND definition = ?))
            LIMIT 1;
            """

        let _statement: Statement

        do
        {
            _statement = try _database.prepare(_sql, setId, _term, _definition, _definition, _term)
        }
        catch
        {
            return nil
        }

        guard let _row = _statement.makeIterator().next()
        else
        {
            return nil
        }

        if let _id = _row[0] as? Int64
        {
            return _id
        }

        if let _id = _row[0] as? Int
        {
            return Int64(_id)
        }

        return nil
    }
}
