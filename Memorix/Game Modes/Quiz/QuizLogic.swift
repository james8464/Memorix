/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_open`/`sqlite3_close` with `Connection(path)` initialization
 * - Replaced `sqlite3_exec` with `db.run(sql)` for executing SQL statements
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()` and `db.run()`
 * - All SQL execution now uses raw SQL strings via `db.run()` or `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import SwiftUI
import Foundation
import SQLite

@MainActor
class QuizViewModel: ObservableObject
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
    
    private let scheduler = SM2Scheduler()
    // SQLite.swift: Changed from OpaquePointer? to Connection?
    private var database: Connection?
    private var setId: Int64 = 0
    private var userId: Int?
    {
        return session.userId
    }

    // arrays to track quiz progress
    private var questionOrder: [Flashcard]
    private var userSelections: [Int?] = []
    private var answerCorrectness: [Bool?] = []
    private var optionsForEachQuestion: [[String]?] = []
    private var typedAnswers: [String] = []
    private var almostModalProcessed: Bool = false
    
    private var sessionStartTime: Date = Date()
    
    // session tracking
    private var sessionStarted: Bool = false
    private var sessionEnded: Bool = false
    
    // check if user has answered at least one question
    var hasAnyAnswers: Bool
    {
        return userSelections.contains { $0 != nil } || typedAnswers.contains { !$0.isEmpty }
    }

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
            var _attempts = 0
            while _attempts < 20
            {
                let _hasCards = !self.session.cards.isEmpty
                if _hasCards
                {
                    break
                }
                _attempts += 1
                do
                {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch
                {
                    // if sleep fails, just continue
                }
            }
            self.prepareQuestions()
            self.loadCurrentQuestion()
        }
    }

    // SQLite.swift: Converted to use Connection(path) and db.prepare()
    private func setupDatabaseAndSession()
    {
        let _setName = self.session.setName
        let _userId = self.userId
        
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
            
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            DispatchQueue.main.async
            {
                self.database = _database
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _database.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            // find the set ID in the database
            if let _userId = _userId,
               let _setURL = UserSession.getSetURL(for: _setName)
            {
                let _sql = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
                let _stmt = try? _database.prepare(_sql, _userId, _setURL.path)
                if let _row = _stmt?.makeIterator().next()
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                    var _setId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _setId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _setId = Int64(_id)
                    }
                    DispatchQueue.main.async
                    {
                        self.setId = _setId
                        if _setId != 0 && !self.sessionStarted
                        {
                            GameSessionTracker.shared.startSession(userId: _userId, setId: Int(_setId), mode: GameMode.quiz)
                            self.sessionStarted = true
                        }
                    }
                }
                else
                {
                    // SQLite.swift: Fallback: match by set name if file_path lookup fails
                    let _byNameSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND name=? LIMIT 1;"
                    let _byNameStmt = try? _database.prepare(_byNameSQL, _userId, _setName)
                    if let _row = _byNameStmt?.makeIterator().next()
                    {
                        // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                        var _setId: Int64 = 0
                        if let _id = _row[0] as? Int64
                        {
                            _setId = _id
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _setId = Int64(_id)
                        }
                        DispatchQueue.main.async
                        {
                            self.setId = _setId
                            if _setId != 0 && !self.sessionStarted
                            {
                                GameSessionTracker.shared.startSession(userId: _userId, setId: Int(_setId), mode: GameMode.quiz)
                                self.sessionStarted = true
                            }
                        }
                    }
                }
            }
        }
    }

    // SQLite.swift: Converted to use db.prepare() and row iteration
    private func ensureFlashcardId(for question: Flashcard) -> Int64?
    {
        guard let _database = self.database else
        {
            return nil
        }
        guard self.setId != 0 else
        {
            return nil
        }
        
        let _term = question.plainTerm
        let _definition = question.plainDefinition
        
        guard !_term.isEmpty, !_definition.isEmpty else
        {
            return nil
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // try both directions to find existing flashcard
        // this handles cases where quiz direction is flipped
        let _findSQL = """
            SELECT id FROM flashcards 
            WHERE set_id=? AND (
                (term=? AND definition=?) OR 
                (term=? AND definition=?)
            ) 
            LIMIT 1;
        """
        
        let _stmt = try? _database.prepare(_findSQL, setId, _term, _definition, _definition, _term)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                return _id
            }
            else if let _id = _row[0] as? Int
            {
                return Int64(_id)
            }
        }
        
        // do not create new flashcard if not found - this prevents duplicates
        // the flashcard should already exist in the database
        print("[Quiz] WARNING: Could not find flashcard for term='\(_term)' def='\(_definition)' in set_id=\(setId)")
        
        return nil
    }

    // MARK: - Question Management
    
    // prepare the list of questions for the quiz
    func prepareQuestions()
    {
        var _availableCards = session.cards
        let _desiredQuestionCount = session.totalQuestions
        
        if _availableCards.isEmpty
        {
            self.questionOrder = []
            self.userSelections = []
            self.answerCorrectness = []
            self.optionsForEachQuestion = []
            return
        }
        
        let _questionsToUse = min(_desiredQuestionCount, _availableCards.count)
        
        if _availableCards.count > _questionsToUse
        {
            _availableCards.shuffle()
            _availableCards = Array(_availableCards.prefix(_questionsToUse))
        }
        
        self.questionOrder = _availableCards
        
        // preload all media for selected questions
        var _allMediaPaths: [String] = []
        for _card in _availableCards
        {
            if let _termPath = _card.termMediaPath, !_termPath.isEmpty
            {
                _allMediaPaths.append(_termPath)
            }
            if let _defPath = _card.definitionMediaPath, !_defPath.isEmpty
            {
                _allMediaPaths.append(_defPath)
            }
        }
        MediaCache.shared.preloadMedia(paths: _allMediaPaths)
        
        self.userSelections = Array(repeating: nil, count: self.questionOrder.count)
        self.answerCorrectness = Array(repeating: nil, count: self.questionOrder.count)
        self.optionsForEachQuestion = Array(repeating: nil, count: self.questionOrder.count)
        self.typedAnswers = Array(repeating: "", count: self.questionOrder.count)
    }

    // load the current question and create answer options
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

        let _question = questionOrder[currentQuestionIndex]
        self.currentQuestion = _question

        // determine answer mode for this question
        let _shouldUseTyped: Bool
        if session.allowTypedAnswers && session.allowMultipleChoice
        {
            // both are allowed, randomly choose between them
            _shouldUseTyped = Bool.random()
        }
        else if session.allowTypedAnswers
        {
            // only typed answers allowed
            _shouldUseTyped = true
        }
        else if session.allowMultipleChoice
        {
            // only multiple choice allowed
            _shouldUseTyped = false
        }
        else
        {
            // neither allowed (shouldn't happen, but fallback to typed)
            _shouldUseTyped = true
        }
        self.isTypedAnswerMode = _shouldUseTyped

        // restore previous selection if going back to a question
        if currentQuestionIndex < userSelections.count
        {
            if isTypedAnswerMode
            {
                self.typedAnswer = typedAnswers[currentQuestionIndex]
                self.selectedAnswerIndex = nil
            }
            else
            {
                self.selectedAnswerIndex = userSelections[currentQuestionIndex]
                self.typedAnswer = ""
            }
            self.isAnswerCorrect = answerCorrectness[currentQuestionIndex]
            // clear matchResult when loading a question that's already been answered
            // this prevents the almost modal from showing for already-processed questions
            if answerCorrectness[currentQuestionIndex] != nil
            {
                self.matchResult = nil
                self.almostModalProcessed = true
            }
        }
        else
        {
            self.selectedAnswerIndex = nil
            // don't reset isAnswerCorrect for new questions - let it persist until user moves forward
            self.typedAnswer = ""
            // clear matchResult for new questions
            self.matchResult = nil
            self.almostModalProcessed = false
        }

        // use cached options or create new ones (only for multiple choice)
        if !isTypedAnswerMode
        {
            if currentQuestionIndex < optionsForEachQuestion.count,
               let _cachedOptions = optionsForEachQuestion[currentQuestionIndex]
            {
                self.answerOptions = _cachedOptions
            }
            else
            {
                let _allCards = session.cards
                let _correctAnswer = _question.plainDefinition
                
                // get wrong answers (distractors)
                var _wrongAnswers = _allCards
                    .map
                    {
                        $0.definition
                    }
                    .filter
                    {
                        quizStripped($0).trimmingCharacters(in: .whitespacesAndNewlines) != _correctAnswer
                    }
                
                _wrongAnswers.shuffle()
                
                // create four options: 3 wrong + 1 correct
                var _fourOptions = Array(_wrongAnswers.prefix(3))
                _fourOptions.append(_question.definition)
                _fourOptions.shuffle()
                
                self.answerOptions = _fourOptions
                
                // cache the options
                if currentQuestionIndex < self.optionsForEachQuestion.count
                {
                    self.optionsForEachQuestion[currentQuestionIndex] = _fourOptions
                }
            }
        }
        else
        {
            self.answerOptions = []
        }
    }

    // MARK: - Answer Handling
    
    // handle when user selects an answer option
    func selectOption(index: Int)
    {
        guard selectedAnswerIndex == nil else
        {
            return
        }
        
        self.selectedAnswerIndex = index
        
        if let _question = currentQuestion
        {
            let _chosenAnswer = answerOptions[index]
            let _isCorrect = quizStripped(_chosenAnswer).trimmingCharacters(in: .whitespacesAndNewlines) == _question.plainDefinition
            
            self.isAnswerCorrect = _isCorrect
            
            // save the selection and correctness
            if currentQuestionIndex < userSelections.count
            {
                userSelections[currentQuestionIndex] = index
                answerCorrectness[currentQuestionIndex] = _isCorrect
            }
            
            // update score if correct
            if _isCorrect
            {
                self.score += 1
                Sound.correctAnswerQuiz()
            }
            else
            {
                Sound.wrongAnswerQuiz()
            }
        }
    }
    
    // handle typed answer submission
    func submitTypedAnswer()
    {
        guard !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else
        {
            return
        }
        
        // prevent multiple submissions
        guard isAnswerCorrect == nil else
        {
            return
        }
        
        if let _question = currentQuestion
        {
            let _userAnswerTrimmed = typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
            let _correctAnswerTrimmed = _question.plainDefinition
            
            // store for almost modal display
            self.userAnswer = _userAnswerTrimmed
            self.correctAnswer = _correctAnswerTrimmed
            
            // use semantic similarity for answer evaluation
            let _result = ManualEvaluator.evaluate(userAnswer: _userAnswerTrimmed, canonicalAnswers: [_correctAnswerTrimmed])
            self.matchResult = _result
            
            // handle different evaluation results
            switch _result.decision
            {
            case .correct:
                self.isAnswerCorrect = true
                
                // update score
                self.score += 1
                Sound.correctAnswerQuiz()
                
            case .almost:
                // show blocking modal for user to Accept/Reject
                self.isAnswerCorrect = nil
                self.almostModalProcessed = false
                return
                
            case .incorrect:
                self.isAnswerCorrect = false
                // reset AI verification when answer is marked incorrect
                self.aiVerificationResult = nil
                Sound.wrongAnswerQuiz()
            }
            
            // save the typed answer and correctness immediately
            if currentQuestionIndex < typedAnswers.count
            {
                typedAnswers[currentQuestionIndex] = typedAnswer
                answerCorrectness[currentQuestionIndex] = self.isAnswerCorrect
                print("[Quiz] Saved answer at index \(currentQuestionIndex): '\(typedAnswer)' correct=\(self.isAnswerCorrect?.description ?? "nil")")
            }
        }
    }
    
    // MARK: - AI Verification
    
    // verifies the current answer using MLX Swift LLM
    // only available when answer is marked as incorrect
    func verifyWithAI()
    {
        print("[Quiz] Verify with AI: Starting verification")
        
        guard isAnswerCorrect == false,
              let _question = currentQuestion else
        {
            return
        }
        
        isVerifyingWithAI = true
        
        // start observing download progress
        startObservingDownloadProgress()
        
        // perform verification on background thread using MLX Swift
        Task
        {
            // use the correct answer - quiz shows term, user provides definition
            // so canonical answer should be question.plainDefinition
            let _canonicalAnswer = _question.plainDefinition
            
            // use MLX Swift for verification
            let _result = await AIEvaluator.shared.verify(
                userAnswer: userAnswer,
                canonicalAnswers: [_canonicalAnswer]
            )
            
            print("[Quiz] Verify with AI: Result - \(_result.isCorrect ? "Correct" : "Incorrect") (confidence: \(String(format: "%.2f", _result.confidence)))")
            
            await MainActor.run
            {
                self.aiVerificationResult = _result
                self.isVerifyingWithAI = false
                self.isDownloadingAI = false
                self.aiDownloadProgress = 1.0
                
                // if AI says it's correct, update the answer correctness
                if _result.isCorrect
                {
                    self.isAnswerCorrect = true
                    self.score += 1
                    // clear matchResult to prevent almost modal from reappearing
                    self.matchResult = nil
                    self.almostModalProcessed = true
                    // update the stored correctness
                    if currentQuestionIndex < answerCorrectness.count
                    {
                        answerCorrectness[currentQuestionIndex] = true
                    }
                }
            }
        }
    }
    
    // observes download progress from AIEvaluator and updates published properties
    private func startObservingDownloadProgress()
    {
        Task
        {
            @MainActor in
            let _evaluator = AIEvaluator.shared
            
            // check initial state immediately
            self.aiDownloadProgress = _evaluator.downloadProgress
            self.isDownloadingAI = _evaluator.isDownloading
            
            // only observe if actually downloading
            if !_evaluator.isDownloading && _evaluator.downloadProgress >= 1.0
            {
                return
            }
            
            while isVerifyingWithAI
            {
                // update progress from evaluator
                self.aiDownloadProgress = _evaluator.downloadProgress
                self.isDownloadingAI = _evaluator.isDownloading
                
                // check every 50ms for progress updates (more responsive)
                do
                {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch
                {
                    // if sleep fails, just continue
                }
                
                // stop observing if verification is complete or download is done
                if !isVerifyingWithAI || (!_evaluator.isDownloading && _evaluator.downloadProgress >= 1.0)
                {
                    // final update
                    self.aiDownloadProgress = _evaluator.downloadProgress
                    self.isDownloadingAI = _evaluator.isDownloading
                    break
                }
            }
        }
    }
    
    // MARK: - Almost Correct Modal Methods
    
    func acceptAlmostAnswer()
    {
        guard almostModalProcessed == false else
        {
            return
        }
        
        // treat as correct
        self.isAnswerCorrect = true
        self.score += 1
        self.almostModalProcessed = true
        
        // clear matchResult to prevent popup from showing on next question
        self.matchResult = nil
        self.userAnswer = ""
        self.correctAnswer = ""
        
        Sound.correctAnswerQuiz()
        
        // save the typed answer and correctness
        if currentQuestionIndex < typedAnswers.count
        {
            typedAnswers[currentQuestionIndex] = typedAnswer
            answerCorrectness[currentQuestionIndex] = true
        }
    }
    
    func rejectAlmostAnswer()
    {
        guard almostModalProcessed == false else
        {
            return
        }
        
        // treat as incorrect
        self.isAnswerCorrect = false
        self.almostModalProcessed = true
        
        // clear matchResult to prevent popup from showing on next question
        self.matchResult = nil
        self.userAnswer = ""
        self.correctAnswer = ""
        
        Sound.wrongAnswerQuiz()
        
        // save the typed answer and correctness
        if currentQuestionIndex < typedAnswers.count
        {
            typedAnswers[currentQuestionIndex] = typedAnswer
            answerCorrectness[currentQuestionIndex] = false
        }
    }

    // MARK: - Navigation
    
    // move to the next question or finish the quiz
    func goForward()
    {
        if isTypedAnswerMode
        {
            guard !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else
            {
                return
            }
            // must have submitted an answer before advancing
            guard isAnswerCorrect != nil else
            {
                return
            }
        }
        else
        {
            guard selectedAnswerIndex != nil else
            {
                return
            }
        }
        
        // reset answer state before moving to next question
        self.isAnswerCorrect = nil
        // clear matchResult and related state to prevent popup from showing on next question
        self.matchResult = nil
        self.userAnswer = ""
        self.correctAnswer = ""
        self.almostModalProcessed = false
        
        self.currentQuestionIndex += 1
        
        if currentQuestionIndex >= questionOrder.count
        {
            self.finishQuiz()
            return
        }
        
        self.loadCurrentQuestion()
    }

    // move to the previous question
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

        // resolve userId and setId robustly (mirror Flashcard Review flow)
        var _resolvedUserId: Int = self.userId ?? 0
        var _resolvedSetId: Int64 = self.setId
        if _resolvedUserId == 0 || _resolvedSetId == 0
        {
            if let _username = UserSession.currentUsername
            {
                do
                {
                    _ = try DatabaseManager.ensureDatabaseExists()
                }
                catch
                {
                }
                // SQLite.swift: Create connection (replaces sqlite3_open)
                guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
                {
                    return
                }
                // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
                // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
                _ = try? _db.run("PRAGMA foreign_keys = ON;")
                
                // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
                let _userStmt = try? _db.prepare("SELECT id FROM users WHERE username=? LIMIT 1;", _username)
                if let _row = _userStmt?.makeIterator().next()
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                    if let _id = _row[0] as? Int64
                    {
                        _resolvedUserId = Int(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _resolvedUserId = _id
                    }
                }
                if _resolvedUserId != 0 && _resolvedSetId == 0
                {
                    if let _setURL = UserSession.getSetURL(for: self.session.setName)
                    {
                        let _setStmt = try? _db.prepare("SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;", _resolvedUserId, _setURL.path)
                        if let _row = _setStmt?.makeIterator().next()
                        {
                            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                            if let _id = _row[0] as? Int64
                            {
                                _resolvedSetId = _id
                            }
                            else if let _id = _row[0] as? Int
                            {
                                _resolvedSetId = Int64(_id)
                            }
                        }
                    }
                    if _resolvedSetId == 0
                    {
                        let _byNameStmt = try? _db.prepare("SELECT id FROM flashcard_sets WHERE user_id=? AND name=? LIMIT 1;", _resolvedUserId, self.session.setName)
                        if let _row = _byNameStmt?.makeIterator().next()
                        {
                            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                            if let _id = _row[0] as? Int64
                            {
                                _resolvedSetId = _id
                            }
                            else if let _id = _row[0] as? Int
                            {
                                _resolvedSetId = Int64(_id)
                            }
                        }
                    }
                }
            }
        }
        guard _resolvedUserId != 0 && _resolvedSetId != 0 else
        {
            return
        }

        // SQLite.swift: Create connection (replaces sqlite3_open)
        // get database connection for session tracking
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        
        for (_questionIndex, _question) in self.questionOrder.enumerated()
        {
            var _processed = false
            
            // check if we have a typed answer for this question
            if _questionIndex < self.typedAnswers.count && !self.typedAnswers[_questionIndex].isEmpty
            {
                // process typed answer
                let _isCorrect = (_questionIndex < self.answerCorrectness.count) ? (self.answerCorrectness[_questionIndex] ?? false) : false
                let _score: Score = _isCorrect ? .good : .blackout
                
                if let _flashcardId = ensureFlashcardId(for: _question)
                {
                    let _evaluation = Evaluation(score: _score)
                    self.scheduler.updateProgressWithConnection(
                        db: _db,
                        for: Int(_flashcardId),
                        userId: _resolvedUserId,
                        evaluation: _evaluation
                    )
                    _processed = true
                }
            }
            
            // check if we have a multiple choice selection for this question
            if !_processed && _questionIndex < self.userSelections.count,
               let _selectedIndex = self.userSelections[_questionIndex]
            {
                let _options = (_questionIndex < self.optionsForEachQuestion.count ? self.optionsForEachQuestion[_questionIndex] : nil)
                let _selectedAnswer = (_options?.indices.contains(_selectedIndex) == true) ? _options![_selectedIndex] : nil
                let _isCorrect = (_selectedAnswer != nil) ? (quizStripped(_selectedAnswer!).trimmingCharacters(in: .whitespacesAndNewlines) == _question.plainDefinition) : false
                
                let _score: Score = _isCorrect ? .good : .blackout
                
                if let _flashcardId = ensureFlashcardId(for: _question)
                {
                    let _evaluation = Evaluation(score: _score)
                    self.scheduler.updateProgressWithConnection(
                        db: _db,
                        for: Int(_flashcardId),
                        userId: _resolvedUserId,
                        evaluation: _evaluation
                    )
                }
            }
        }
        
        // end session tracking AFTER all SM2Scheduler updates are complete
        // use the same database connection to avoid locking conflicts
        if !self.sessionEnded
        {
            // persist session summary in quiz_sessions
            let _startedISO = ISO8601DateFormatter().string(from: self.sessionStartTime)
            let _endedISO = ISO8601DateFormatter().string(from: Date())
            let _durationSec = Int(Date().timeIntervalSince(self.sessionStartTime))

            let _totalQuestions = self.questionOrder.count
            let _correctCount = self.answerCorrectness.compactMap
            {
                $0
            }
            .filter
            {
                $0
            }
            .count
            let _typedCount = self.typedAnswers.filter
            {
                !$0.isEmpty
            }
            .count
            let _usedMC = self.userSelections.contains
            {
                $0 != nil
            }
            let _usedTyped = _typedCount > 0
            let _mode: String = (_usedMC && _usedTyped) ? "mixed" : (_usedTyped ? "typed" : "multiple_choice")
            let _almostAccepted = 0 // not tracked granularly yet

            let _ok = QuizSessionDAO.shared.insertSessionWithConnection(
                db: _db,
                userId: _resolvedUserId,
                setId: Int(_resolvedSetId),
                startedAtISO: _startedISO,
                endedAtISO: _endedISO,
                durationSec: _durationSec,
                questionsTotal: _totalQuestions,
                questionsCorrect: _correctCount,
                mode: _mode,
                almostAccepted: _almostAccepted,
                typedAnswers: _typedCount
            )
            #if DEBUG
            if !_ok
            {
                print("[Quiz][ERROR] Failed to insert quiz_sessions row user=\(_resolvedUserId) set=\(_resolvedSetId) total=\(_totalQuestions) correct=\(_correctCount) mode=\(_mode)")
            }
            #endif

            GameSessionTracker.shared.endSessionWithConnection(
                db: _db,
                userId: _resolvedUserId,
                setId: Int(_resolvedSetId),
                mode: GameMode.quiz
            )
            self.sessionEnded = true
        }
    }

    // mark the quiz as finished and show results
    func finishQuiz()
    {
        self.commitSession()
        
        self.showSummary = true
        self.showBasicSummary()
        
        Sound.flashcardReviewComplete()
    }
    
    // MARK: - Summary Management
    
    private func loadAndPresentSummary()
    {
        guard let _userId = self.userId, self.setId != 0 else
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            self.showBasicSummary()
            return
        }
        // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        var _totalAttempts: Int = 0
        var _correctAttempts: Int = 0
        var _avgDifficulty: Double = 0.0
        var _sessionsCountQuiz: Int = 0
        var _avgTimeTakenQuiz: Double = 0.0

        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _sql = "SELECT total_attempts, correct_attempts, avg_difficulty, sessions_count_quiz, avg_time_taken_quiz FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _stmt = try? _database.prepare(_sql, _userId, self.setId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
            if let _total = _row[0] as? Int64
            {
                _totalAttempts = Int(_total)
            }
            else if let _total = _row[0] as? Int
            {
                _totalAttempts = _total
            }
            
            if let _correct = _row[1] as? Int64
            {
                _correctAttempts = Int(_correct)
            }
            else if let _correct = _row[1] as? Int
            {
                _correctAttempts = _correct
            }
            
            if let _diff = _row[2] as? Double
            {
                _avgDifficulty = _diff
            }
            else if let _diff = _row[2] as? Int64
            {
                _avgDifficulty = Double(_diff)
            }
            else if let _diff = _row[2] as? Int
            {
                _avgDifficulty = Double(_diff)
            }
            
            if let _sessions = _row[3] as? Int64
            {
                _sessionsCountQuiz = Int(_sessions)
            }
            else if let _sessions = _row[3] as? Int
            {
                _sessionsCountQuiz = _sessions
            }
            
            if let _avg = _row[4] as? Double
            {
                _avgTimeTakenQuiz = _avg
            }
            else if let _avg = _row[4] as? Int64
            {
                _avgTimeTakenQuiz = Double(_avg)
            }
            else if let _avg = _row[4] as? Int
            {
                _avgTimeTakenQuiz = Double(_avg)
            }
        }

        let _percentCorrect = _totalAttempts > 0 ? (Double(_correctAttempts) / Double(_totalAttempts)) : 0.0

        DispatchQueue.main.async
        {
            self.summaryData = QuizSummary(
                totalReviewed: _totalAttempts,
                percentCorrect: _percentCorrect,
                averageDifficulty: _avgDifficulty,
                sessionsCountQuiz: _sessionsCountQuiz,
                avgTimeTakenQuiz: _avgTimeTakenQuiz
            )
            self.showSummary = true
        }
    }
    
    private func showBasicSummary()
    {
        DispatchQueue.main.async
        {
            let _totalReviewed = min(self.session.totalQuestions, self.currentQuestionIndex)
            let _percentCorrect = self.currentQuestionIndex > 0 ? Double(self.score) / Double(_totalReviewed) : 0.0
            
            // calculate average difficulty from answers
            // good answers = difficulty 4, wrong answers = difficulty 1
            let _avgDifficulty = _totalReviewed > 0 ? (Double(self.score) * 4.0 + Double(_totalReviewed - self.score) * 1.0) / Double(_totalReviewed) : 0.0
            
            // count cards scheduled for tomorrow (all cards with correct answers get 1-day interval)
            let _scheduledTomorrow = self.score
            
            self.summaryData = QuizSummary(
                totalReviewed: _totalReviewed,
                percentCorrect: _percentCorrect,
                averageDifficulty: _avgDifficulty,
                sessionsCountQuiz: _scheduledTomorrow, // reuse this field for "scheduled tomorrow"
                avgTimeTakenQuiz: 0.0 // keep as 0 since we don't track time
            )
            self.showSummary = true
        }
    }
}

