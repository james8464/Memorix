//
//  QuizLogic.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import SQLite3

// MARK: - QuizViewModel

// The main view model that controls the quiz
@MainActor
class QuizViewModel: ObservableObject
{
    // MARK: - Published Properties
    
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
    
    // Almost Correct functionality
    @Published var matchResult: EvaluationResult?
    @Published var userAnswer: String = ""
    @Published var correctAnswer: String = ""
    
    // AI Verification functionality
    @Published var aiVerificationResult: AIVerificationResult?
    @Published var isVerifyingWithAI: Bool = false
    @Published var aiDownloadProgress: Double = 0.0
    @Published var isDownloadingAI: Bool = false

    let session: QuizSession

    // MARK: - Private Properties
    
    private let scheduler = SM2Scheduler()
    private var database: OpaquePointer?
    private var setId: Int64 = 0
    private var userId: Int? 
    {
        return session.userId
    }

    // Arrays to track quiz progress
    private var questionOrder: [Flashcard]
    private var userSelections: [Int?] = []
    private var answerCorrectness: [Bool?] = []
    private var optionsForEachQuestion: [[String]?] = []
    private var typedAnswers: [String] = []
    private var almostModalProcessed: Bool = false
    
    private var sessionStartTime: Date = Date()
    
    // Session tracking
    private var sessionStarted: Bool = false
    private var sessionEnded: Bool = false

    // MARK: - Initialization
    
    init(session: QuizSession)
    {
        self.session = session
        self.currentQuestionIndex = 0
        self.answerOptions = []
        self.selectedAnswerIndex = nil
        self.isAnswerCorrect = nil
        self.score = 0
        self.isQuizFinished = false
        self.questionOrder = []
        self.currentQuestion = nil
        self.sessionStartTime = Date()
        self.startQuiz()
    }

    // MARK: - Quiz Setup
    
    private func startQuiz()
    {
        self.setupDatabaseAndSession()
        Task 
        { 
            @MainActor in
            var attempts = 0
            while attempts < 20
            {
                let hasCards = !self.session.cards.isEmpty
                if hasCards
                {
                    break
                }
                attempts += 1
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            self.prepareQuestions()
            self.loadCurrentQuestion()
        }
    }

    private func setupDatabaseAndSession()
    {
        let setName = self.session.setName
        let userId = self.userId
        
        DispatchQueue.global(qos: .userInitiated).async 
        {
            do 
            { 
                _ = try DatabaseManager.ensureDatabaseExists() 
            } 
            catch 
            { 
                return 
            }
            
            var database: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &database) == SQLITE_OK 
            {
                DispatchQueue.main.async 
                {
                    self.database = database
                }
                _ = sqlite3_exec(database, "PRAGMA foreign_keys = ON;", nil, nil, nil)
                
                // Find the set ID in the database
                if let userId = userId,
                   let setURL = UserSession.getSetURL(for: setName) 
                {
                    var statement: OpaquePointer?
                    let sql = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
                    
                    if sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK 
                    {
                        sqlite3_bind_int64(statement, 1, sqlite3_int64(userId))
                        sqlite3_bind_text(statement, 2, (setURL.path as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                        
                        if sqlite3_step(statement) == SQLITE_ROW 
                        {
                            let setId = sqlite3_column_int64(statement, 0)
                            DispatchQueue.main.async 
                            { 
                                self.setId = setId
                                if setId != 0 && !self.sessionStarted
                                {
                                    GameSessionTracker.shared.startSession(userId: userId, setId: Int(setId), mode: .quiz)
                                    self.sessionStarted = true
                                }
                            }
                        } else {
                            sqlite3_finalize(statement)
                            // Fallback: match by set name if file_path lookup fails
                            let byNameSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND name=? LIMIT 1;"
                            if sqlite3_prepare_v2(database, byNameSQL, -1, &statement, nil) == SQLITE_OK {
                                sqlite3_bind_int64(statement, 1, sqlite3_int64(userId))
                                sqlite3_bind_text(statement, 2, (setName as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                                if sqlite3_step(statement) == SQLITE_ROW {
                                    let setId = sqlite3_column_int64(statement, 0)
                                    DispatchQueue.main.async {
                                        self.setId = setId
                                        if setId != 0 && !self.sessionStarted {
                                            GameSessionTracker.shared.startSession(userId: userId, setId: Int(setId), mode: .quiz)
                                            self.sessionStarted = true
                                        }
                                    }
                                }
                                sqlite3_finalize(statement)
                            }
                            return
                        }
                        sqlite3_finalize(statement)
                    }
                }
            }
        }
    }

    private func ensureFlashcardId(for question: Flashcard) -> Int64?
    {
        guard let database = self.database else { return nil }
        guard self.setId != 0 else { return nil }
        
        var statement: OpaquePointer?
        
        let term = question.plainTerm
        let definition = question.plainDefinition
        
        guard !term.isEmpty, !definition.isEmpty else { return nil }
        
        var flashcardId: Int64 = 0
        
        // Try both directions to find existing flashcard
        // This handles cases where quiz direction is flipped
        let findSQL = """
            SELECT id FROM flashcards 
            WHERE set_id=? AND (
                (term=? AND definition=?) OR 
                (term=? AND definition=?)
            ) 
            LIMIT 1;
        """
        
        if sqlite3_prepare_v2(database, findSQL, -1, &statement, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(statement, 1, setId)
            // Try original direction
            sqlite3_bind_text(statement, 2, (term as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            sqlite3_bind_text(statement, 3, (definition as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            // Try swapped direction
            sqlite3_bind_text(statement, 4, (definition as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            sqlite3_bind_text(statement, 5, (term as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            
            if sqlite3_step(statement) == SQLITE_ROW 
            {
                flashcardId = sqlite3_column_int64(statement, 0)
            }
            sqlite3_finalize(statement)
        }
        
        // DO NOT create new flashcard if not found - this prevents duplicates
        // The flashcard should already exist in the database
        if flashcardId == 0
        {
            print("[Quiz] WARNING: Could not find flashcard for term='\(term)' def='\(definition)' in set_id=\(setId)")
        }
        
        return flashcardId != 0 ? flashcardId : nil
    }

    // MARK: - Question Management
    
    // Prepare the list of questions for the quiz
    func prepareQuestions()
    {
        var availableCards = session.cards
        let desiredQuestionCount = session.totalQuestions
        
        if availableCards.isEmpty 
        {
            self.questionOrder = []
            self.userSelections = []
            self.answerCorrectness = []
            self.optionsForEachQuestion = []
            return
        }
        
        let questionsToUse = min(desiredQuestionCount, availableCards.count)
        
        if availableCards.count > questionsToUse 
        {
            availableCards.shuffle()
            availableCards = Array(availableCards.prefix(questionsToUse))
        }
        
        self.questionOrder = availableCards
        self.userSelections = Array(repeating: nil, count: self.questionOrder.count)
        self.answerCorrectness = Array(repeating: nil, count: self.questionOrder.count)
        self.optionsForEachQuestion = Array(repeating: nil, count: self.questionOrder.count)
        self.typedAnswers = Array(repeating: "", count: self.questionOrder.count)
    }

    // Load the current question and create answer options
    func loadCurrentQuestion()
    {
        if questionOrder.isEmpty
        {
            return
        }

        guard currentQuestionIndex < questionOrder.count else
        {
            self.finishQuiz()
            return
        }

        let question = questionOrder[currentQuestionIndex]
        self.currentQuestion = question

        // Determine answer mode for this question
        let shouldUseTyped: Bool
        if session.allowTypedAnswers && session.allowMultipleChoice {
            // Both are allowed, randomly choose between them
            shouldUseTyped = Bool.random()
        } else if session.allowTypedAnswers {
            // Only typed answers allowed
            shouldUseTyped = true
        } else if session.allowMultipleChoice {
            // Only multiple choice allowed
            shouldUseTyped = false
        } else {
            // Neither allowed (shouldn't happen, but fallback to typed)
            shouldUseTyped = true
        }
        self.isTypedAnswerMode = shouldUseTyped

        // Restore previous selection if going back to a question
        if currentQuestionIndex < userSelections.count 
        {
            if isTypedAnswerMode {
                self.typedAnswer = typedAnswers[currentQuestionIndex]
                self.selectedAnswerIndex = nil
            } else {
                self.selectedAnswerIndex = userSelections[currentQuestionIndex]
                self.typedAnswer = ""
            }
            self.isAnswerCorrect = answerCorrectness[currentQuestionIndex]
            // Clear matchResult when loading a question that's already been answered
            // This prevents the almost modal from showing for already-processed questions
            if answerCorrectness[currentQuestionIndex] != nil
            {
                self.matchResult = nil
                self.almostModalProcessed = true
            }
        } 
        else 
        {
            self.selectedAnswerIndex = nil
            // Don't reset isAnswerCorrect for new questions - let it persist until user moves forward
            self.typedAnswer = ""
            // Clear matchResult for new questions
            self.matchResult = nil
            self.almostModalProcessed = false
        }

        // Use cached options or create new ones (only for multiple choice)
        if !isTypedAnswerMode {
            if currentQuestionIndex < optionsForEachQuestion.count, 
               let cachedOptions = optionsForEachQuestion[currentQuestionIndex] 
            {
                self.answerOptions = cachedOptions
            } 
            else 
            {
                let allCards = session.cards
                let correctAnswer = question.plainDefinition
                
                // Get wrong answers (distractors)
                var wrongAnswers = allCards
                    .map { $0.definition }
                    .filter { quizStripped($0).trimmingCharacters(in: .whitespacesAndNewlines) != correctAnswer }
                
                wrongAnswers.shuffle()
                
                // Create four options: 3 wrong + 1 correct
                var fourOptions = Array(wrongAnswers.prefix(3))
                fourOptions.append(question.definition)
                fourOptions.shuffle()
                
                self.answerOptions = fourOptions
                
                // Cache the options
                if currentQuestionIndex < self.optionsForEachQuestion.count 
                {
                    self.optionsForEachQuestion[currentQuestionIndex] = fourOptions
                }
            }
        } else {
            self.answerOptions = []
        }
    }

    // MARK: - Answer Handling
    
    // Handle when user selects an answer option
    func selectOption(index: Int)
    {
        guard selectedAnswerIndex == nil else
        {
            return
        }
        
        self.selectedAnswerIndex = index
        
        if let question = currentQuestion
        {
            let chosenAnswer = answerOptions[index]
            let isCorrect = quizStripped(chosenAnswer).trimmingCharacters(in: .whitespacesAndNewlines) == question.plainDefinition
            
            self.isAnswerCorrect = isCorrect
            
            // Save the selection and correctness
            if currentQuestionIndex < userSelections.count 
            {
                userSelections[currentQuestionIndex] = index
                answerCorrectness[currentQuestionIndex] = isCorrect
            }
            
            // Update score if correct
            if isCorrect
            {
                self.score += 1
                // Play correct answer sound
                Sound.correctAnswerQuiz()
            }
            else
            {
                // Play wrong answer sound
                Sound.wrongAnswerQuiz()
            }
        }
    }
    
    // Handle typed answer submission
    func submitTypedAnswer()
    {
        guard !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else
        {
            return
        }
        
        // Prevent multiple submissions
        guard isAnswerCorrect == nil else
        {
            return
        }
        
        if let question = currentQuestion
        {
            let userAnswerTrimmed = typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
            let correctAnswerTrimmed = question.plainDefinition
            
            // Store for almost modal display
            self.userAnswer = userAnswerTrimmed
            self.correctAnswer = correctAnswerTrimmed
            
            // Use semantic similarity for answer evaluation
            let result = ManualEvaluator.evaluate(userAnswer: userAnswerTrimmed, canonicalAnswers: [correctAnswerTrimmed])
            self.matchResult = result
            
            // Handle different evaluation results
            switch result.decision
            {
            case .correct:
                self.isAnswerCorrect = true
                
                // Update score
                self.score += 1
                // Play correct answer sound
                Sound.correctAnswerQuiz()
                
            case .almost:
                // Show blocking modal for user to Accept/Reject
                self.isAnswerCorrect = nil
                self.almostModalProcessed = false
                return
                
            case .incorrect:
                self.isAnswerCorrect = false
                // Reset AI verification when answer is marked incorrect
                self.aiVerificationResult = nil
                // Play incorrect answer sound
                Sound.wrongAnswerQuiz()
            }
            
            // Save the typed answer and correctness immediately
            if currentQuestionIndex < typedAnswers.count 
            {
                typedAnswers[currentQuestionIndex] = typedAnswer
                answerCorrectness[currentQuestionIndex] = self.isAnswerCorrect
                print("[Quiz] Saved answer at index \(currentQuestionIndex): '\(typedAnswer)' correct=\(self.isAnswerCorrect?.description ?? "nil")")
            }
        }
    }
    
    // MARK: - AI Verification
    
    /// Verifies the current answer using MLX Swift LLM
    /// Only available when answer is marked as incorrect
    func verifyWithAI()
    {
        print("[Quiz] Verify with AI: Starting verification")
        
        guard isAnswerCorrect == false,
              let question = currentQuestion else
        {
            return
        }
        
        isVerifyingWithAI = true
        
        // Start observing download progress
        startObservingDownloadProgress()
        
        // Perform verification on background thread using MLX Swift
        Task
        {
            do {
                // Use the correct answer - quiz shows term, user provides definition
                // So canonical answer should be question.plainDefinition
                let canonicalAnswer = question.plainDefinition
                
                // Use MLX Swift for verification
                let result = await AIEvaluator.shared.verify(
                    userAnswer: userAnswer,
                    canonicalAnswers: [canonicalAnswer]
                )
                
                print("[Quiz] Verify with AI: Result - \(result.isCorrect ? "Correct" : "Incorrect") (confidence: \(String(format: "%.2f", result.confidence)))")
                
                await MainActor.run
                {
                    self.aiVerificationResult = result
                    self.isVerifyingWithAI = false
                    self.isDownloadingAI = false
                    self.aiDownloadProgress = 1.0
                    
                    // If AI says it's correct, update the answer correctness
                    if result.isCorrect
                    {
                        self.isAnswerCorrect = true
                        self.score += 1
                        // Clear matchResult to prevent almost modal from reappearing
                        self.matchResult = nil
                        self.almostModalProcessed = true
                        // Update the stored correctness
                        if currentQuestionIndex < answerCorrectness.count
                        {
                            answerCorrectness[currentQuestionIndex] = true
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    self.aiVerificationResult = AIVerificationResult(
                        isCorrect: false,
                        confidence: 0.0,
                        explanation: "Verification failed: \(error.localizedDescription)",
                        rawResponse: ""
                    )
                    self.isVerifyingWithAI = false
                    self.isDownloadingAI = false
                    self.aiDownloadProgress = 0.0
                }
            }
        }
    }
    
    /// Observes download progress from AIEvaluator and updates published properties
    private func startObservingDownloadProgress() {
        Task { @MainActor in
            let evaluator = AIEvaluator.shared
            while isVerifyingWithAI {
                // Update progress from evaluator
                self.aiDownloadProgress = evaluator.downloadProgress
                self.isDownloadingAI = evaluator.isDownloading
                
                // Check every 50ms for progress updates (more responsive)
                try? await Task.sleep(nanoseconds: 50_000_000)
                
                // Stop observing if verification is complete or download is done
                if !isVerifyingWithAI || (!evaluator.isDownloading && evaluator.downloadProgress >= 1.0) {
                    // Final update
                    self.aiDownloadProgress = evaluator.downloadProgress
                    self.isDownloadingAI = evaluator.isDownloading
                    break
                }
            }
        }
    }
    
    // MARK: - Almost Correct Modal Methods
    
    func acceptAlmostAnswer()
    {
        guard almostModalProcessed == false else { return }
        
        // Treat as correct
        self.isAnswerCorrect = true
        self.score += 1
        self.almostModalProcessed = true
        
        // Play correct answer sound
        Sound.correctAnswerQuiz()
        
        // Save the typed answer and correctness
        if currentQuestionIndex < typedAnswers.count 
        {
            typedAnswers[currentQuestionIndex] = typedAnswer
            answerCorrectness[currentQuestionIndex] = true
        }
    }
    
    func rejectAlmostAnswer()
    {
        guard almostModalProcessed == false else { return }
        
        // Treat as incorrect
        self.isAnswerCorrect = false
        self.almostModalProcessed = true
        
        // Play incorrect answer sound
        Sound.wrongAnswerQuiz()
        
        // Save the typed answer and correctness
        if currentQuestionIndex < typedAnswers.count 
        {
            typedAnswers[currentQuestionIndex] = typedAnswer
            answerCorrectness[currentQuestionIndex] = false
        }
    }

    // MARK: - Navigation
    
    // Move to the next question or finish the quiz
    func goForward()
    {
        if isTypedAnswerMode {
            guard !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else
            {
                return
            }
            // Must have submitted an answer before advancing
            guard isAnswerCorrect != nil else
            {
                return
            }
        } else {
            guard selectedAnswerIndex != nil else
            {
                return
            }
        }
        
        // Reset answer state before moving to next question
        self.isAnswerCorrect = nil
        
        self.currentQuestionIndex += 1
        
        if currentQuestionIndex >= questionOrder.count 
        {
            self.finishQuiz()
            return
        }
        
        self.loadCurrentQuestion()
    }

    // Move to the previous question
    func goBack()
    {
        guard currentQuestionIndex > 0 else 
        { 
            return 
        }
        
        self.currentQuestionIndex -= 1
        self.loadCurrentQuestion()
    }

    // MARK: - Session Management
    
    private func commitSession()
    {
        guard !self.questionOrder.isEmpty else 
        { 
            return 
        }

        // Resolve userId and setId robustly (mirror Flashcard Review flow)
        var resolvedUserId: Int = self.userId ?? 0
        var resolvedSetId: Int64 = self.setId
        if resolvedUserId == 0 || resolvedSetId == 0 {
            if let username = UserSession.currentUsername {
                do { _ = try DatabaseManager.ensureDatabaseExists() } catch { }
                var db: OpaquePointer?
                if sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK {
                    defer { if let db { sqlite3_close(db) } }
                    _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
                    var stmt: OpaquePointer?
                    if sqlite3_prepare_v2(db, "SELECT id FROM users WHERE username=? LIMIT 1;", -1, &stmt, nil) == SQLITE_OK {
                        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                        if sqlite3_step(stmt) == SQLITE_ROW { resolvedUserId = Int(sqlite3_column_int64(stmt, 0)) }
                        sqlite3_finalize(stmt)
                    }
                    if resolvedUserId != 0 && resolvedSetId == 0 {
                        if let setURL = UserSession.getSetURL(for: self.session.setName) {
                            if sqlite3_prepare_v2(db, "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;", -1, &stmt, nil) == SQLITE_OK {
                                sqlite3_bind_int64(stmt, 1, sqlite3_int64(resolvedUserId))
                                sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                                if sqlite3_step(stmt) == SQLITE_ROW { resolvedSetId = sqlite3_column_int64(stmt, 0) }
                                sqlite3_finalize(stmt)
                            }
                        }
                        if resolvedSetId == 0 {
                            if sqlite3_prepare_v2(db, "SELECT id FROM flashcard_sets WHERE user_id=? AND name=? LIMIT 1;", -1, &stmt, nil) == SQLITE_OK {
                                sqlite3_bind_int64(stmt, 1, sqlite3_int64(resolvedUserId))
                                sqlite3_bind_text(stmt, 2, (self.session.setName as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                                if sqlite3_step(stmt) == SQLITE_ROW { resolvedSetId = sqlite3_column_int64(stmt, 0) }
                                sqlite3_finalize(stmt)
                            }
                        }
                    }
                }
            }
        }
        guard resolvedUserId != 0 && resolvedSetId != 0 else { return }

        // Get database connection for session tracking
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer { sqlite3_close(_db) }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        
        for (questionIndex, question) in self.questionOrder.enumerated() 
        {
            var processed = false
            
            // Check if we have a typed answer for this question
            if questionIndex < self.typedAnswers.count && !self.typedAnswers[questionIndex].isEmpty
            {
                // Process typed answer
                let isCorrect = (questionIndex < self.answerCorrectness.count) ? (self.answerCorrectness[questionIndex] ?? false) : false
                let score: Score = isCorrect ? .good : .blackout
                
                if let flashcardId = ensureFlashcardId(for: question) 
                {
                    let evaluation = Evaluation(score: score)
                    self.scheduler.updateProgressWithConnection(
                        db: _db,
                        for: Int(flashcardId),
                        userId: resolvedUserId,
                        evaluation: evaluation
                    )
                    processed = true
                }
            }
            
            // Check if we have a multiple choice selection for this question
            if !processed && questionIndex < self.userSelections.count, 
               let selectedIndex = self.userSelections[questionIndex]
            {
                let options = (questionIndex < self.optionsForEachQuestion.count ? self.optionsForEachQuestion[questionIndex] : nil)
                let selectedAnswer = (options?.indices.contains(selectedIndex) == true) ? options![selectedIndex] : nil
                let isCorrect = (selectedAnswer != nil) ? (quizStripped(selectedAnswer!).trimmingCharacters(in: .whitespacesAndNewlines) == question.plainDefinition) : false
                
                let score: Score = isCorrect ? .good : .blackout
                
                if let flashcardId = ensureFlashcardId(for: question) 
                {
                    let evaluation = Evaluation(score: score)
                    self.scheduler.updateProgressWithConnection(
                        db: _db,
                        for: Int(flashcardId),
                        userId: resolvedUserId,
                        evaluation: evaluation
                    )
                }
            }
        }
        
        // End session tracking AFTER all SM2Scheduler updates are complete
        // Use the same database connection to avoid locking conflicts
        if !self.sessionEnded
        {
            // Persist session summary in quiz_sessions
            let startedISO = ISO8601DateFormatter().string(from: self.sessionStartTime)
            let endedISO = ISO8601DateFormatter().string(from: Date())
            let durationSec = Int(Date().timeIntervalSince(self.sessionStartTime))

            let totalQuestions = self.questionOrder.count
            let correctCount = self.answerCorrectness.compactMap { $0 }.filter { $0 }.count
            let typedCount = self.typedAnswers.filter { !$0.isEmpty }.count
            let usedMC = self.userSelections.contains { $0 != nil }
            let usedTyped = typedCount > 0
            let mode: String = (usedMC && usedTyped) ? "mixed" : (usedTyped ? "typed" : "multiple_choice")
            let almostAccepted = 0 // Not tracked granularly yet

            let ok = QuizSessionDAO.shared.insertSessionWithConnection(
                db: _db,
                userId: resolvedUserId,
                setId: Int(resolvedSetId),
                startedAtISO: startedISO,
                endedAtISO: endedISO,
                durationSec: durationSec,
                questionsTotal: totalQuestions,
                questionsCorrect: correctCount,
                mode: mode,
                almostAccepted: almostAccepted,
                typedAnswers: typedCount
            )
            #if DEBUG
            if !ok {
                print("[Quiz][ERROR] Failed to insert quiz_sessions row user=\(resolvedUserId) set=\(resolvedSetId) total=\(totalQuestions) correct=\(correctCount) mode=\(mode)")
            }
            #endif

            GameSessionTracker.shared.endSessionWithConnection(
                db: _db,
                userId: resolvedUserId,
                setId: Int(resolvedSetId),
                mode: .quiz
            )
            self.sessionEnded = true
        }
    }

    // Mark the quiz as finished and show results
    func finishQuiz()
    {
        self.commitSession()
        
        self.showSummary = true
        self.showBasicSummary()
        
        // Play session complete sound
        Sound.flashcardReviewComplete()
    }
    
    // MARK: - Summary Management
    
    private func loadAndPresentSummary()
    {
        guard let userId = self.userId, self.setId != 0 else 
        {
            self.showBasicSummary()
            return
        }
        
        do 
        { 
            _ = try DatabaseManager.ensureDatabaseExists() 
        } 
        catch 
        {
            self.showBasicSummary()
            return
        }
        
        var database: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &database) == SQLITE_OK else 
        {
            self.showBasicSummary()
            return
        }
        
        defer 
        { 
            if let database 
            { 
                sqlite3_close(database) 
            } 
        }
        
        _ = sqlite3_exec(database, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var totalAttempts: Int = 0
        var correctAttempts: Int = 0
        var avgDifficulty: Double = 0.0
        var sessionsCountQuiz: Int = 0
        var avgTimeTakenQuiz: Double = 0.0

        var statement: OpaquePointer?
        let sql = "SELECT total_attempts, correct_attempts, avg_difficulty, sessions_count_quiz, avg_time_taken_quiz FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        
        if sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(statement, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(statement, 2, sqlite3_int64(self.setId))
            
            if sqlite3_step(statement) == SQLITE_ROW 
            {
                totalAttempts = Int(sqlite3_column_int64(statement, 0))
                correctAttempts = Int(sqlite3_column_int64(statement, 1))
                avgDifficulty = sqlite3_column_double(statement, 2)
                sessionsCountQuiz = Int(sqlite3_column_int64(statement, 3))
                avgTimeTakenQuiz = sqlite3_column_double(statement, 4)
            }
            sqlite3_finalize(statement)
        }

        let percentCorrect = totalAttempts > 0 ? (Double(correctAttempts) / Double(totalAttempts)) : 0.0

        DispatchQueue.main.async 
        {
            self.summaryData = QuizSummary(
                totalReviewed: totalAttempts,
                percentCorrect: percentCorrect,
                averageDifficulty: avgDifficulty,
                sessionsCountQuiz: sessionsCountQuiz,
                avgTimeTakenQuiz: avgTimeTakenQuiz
            )
            self.showSummary = true
        }
    }
    
    private func showBasicSummary()
    {
        DispatchQueue.main.async 
        {
            let totalReviewed = min(self.session.totalQuestions, self.currentQuestionIndex)
            let percentCorrect = self.currentQuestionIndex > 0 ? Double(self.score) / Double(totalReviewed) : 0.0
            
            // Calculate average difficulty from answers
            // Good answers = difficulty 4, Wrong answers = difficulty 1
            let avgDifficulty = totalReviewed > 0 ? (Double(self.score) * 4.0 + Double(totalReviewed - self.score) * 1.0) / Double(totalReviewed) : 0.0
            
            // Count cards scheduled for tomorrow (all cards with correct answers get 1-day interval)
            let scheduledTomorrow = self.score
            
            self.summaryData = QuizSummary(
                totalReviewed: totalReviewed, 
                percentCorrect: percentCorrect, 
                averageDifficulty: avgDifficulty, 
                sessionsCountQuiz: scheduledTomorrow, // Reuse this field for "scheduled tomorrow"
                avgTimeTakenQuiz: 0.0 // Keep as 0 since we don't track time
            )
            self.showSummary = true
        }
    }
}

