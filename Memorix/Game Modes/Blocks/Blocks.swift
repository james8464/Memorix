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


struct BlocksView : SwiftUI.View
{
    // main state and flashcard/game objects
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var _dismiss
    // Create a 10x10 grid filled with empty cells (nil means empty)
    @State private var grid: [[Color?]] = {
        var newGrid: [[Color?]] = []
        for _ in 0..<10 {
            var row: [Color?] = []
            for _ in 0..<10 {
                row.append(nil)
            }
            newGrid.append(row)
        }
        return newGrid
    }()
    // Create an array with 3 empty block slots
    @State private var availableBlocks: [BlockShape?] = {
        var blocks: [BlockShape?] = []
        for _ in 0..<3 {
            blocks.append(nil)
        }
        return blocks
    }()
    @State private var shakeBlockHolder = false
    @State private var clearingCells: Set<GridPosition> = []
    @StateObject private var gameState = GameStateManager.shared
    @State private var showResults = false
    @State private var gameOver = false
    @State private var blocksPlaced = 0
    @State private var linesCleared = 0
    @State private var sessionStarted = false
    @State private var sessionUserId: Int? = nil
    @State private var sessionSetId: Int? = nil
    @State private var sessionEnded = false
    @State private var gameStartTime: Date = Date()
    @State private var summaryData: BlocksSummary? = nil
    @State private var highScore: Int = 0
    @State private var isNewHighScore: Bool = false
    private let scheduler = SM2Scheduler()
    private let blocksDAO = BlocksSessionDAO.shared
    @State private var database: Connection?
    @State private var answeredQuestions: [(question: Flashcard, isCorrect: Bool)] = []
    @State private var showQuestionPopup = false
    @State private var currentQuestion: Flashcard?
    @State private var userAnswer = ""
    @State private var isAnswerCorrect: Bool?
    @State private var isAnswerAlmost = false
    @State private var isWaitingForDelay = false
    @State private var isAnimatingOut = false
    @State private var isAnimatingIn = false
    @State private var matchResult: EvaluationResult?
    @State private var showAlmostModal = false
    @State private var almostModalProcessed = false
    @State private var hintsRemaining: Int = 3
    @State private var currentHint: HintSuggestion? = nil
    @State private var showHintAnimation: Bool = false
    @State private var placementTracker = PlacementTracker()
    @State private var allCards: [Flashcard] = []
    @State private var flashcardIdMapping: [String: Int] = [:]
    @State private var sm2Snapshots: [Int: AdaptiveCardSelector.SM2Snapshot] = [:]
    
    // AI Verification functionality
    @State private var aiVerificationResult: AIVerificationResult?
    @State private var isVerifyingWithAI: Bool = false
    @State private var aiDownloadProgress: Double = 0.0
    @State private var isDownloadingAI: Bool = false
    

    // returns board background colour
    private var backgroundColor : Color
    {
        AppColors.background
    }

    // returns inference for board
    private var boardColor : Color
    {
        AppColors.lightBackground
    }

    // returns empty cell colour
    private var cellEmptyColor : Color
    {
        AppColors.subtleBackground
    }

    // returns filled cell colour
    private var cellFilledColor : Color
    {
        .accentColor
    }
    
    // returns animation scale for question popup
    private var animationScale: CGFloat {
        if isAnimatingOut {
            return 0.8
        } else if isAnimatingIn {
            return 1.0
        } else {
            return 0.8
        }
    }
    
    // returns animation opacity for question popup
    private var animationOpacity: Double {
        if isAnimatingOut {
            return 0.0
        } else if isAnimatingIn {
            return 1.0
        } else {
            return 0.0
        }
    }

    // MARK: - Game Logic
    
    // generates new block shapes as required
    // counts empty block slots, generates for empty slots only
    private func generateNewBlocks( )
    {
        // Find all empty slots (where block is nil)
        var emptySlots: [Int] = []
        for index in 0..<availableBlocks.count
        {
            if availableBlocks[index] == nil
            {
                emptySlots.append(index)
            }
        }
        
        if emptySlots.count == 3
        {
            // All slots are empty, generate 3 new blocks
            let newBlocks = generateRandomBlocksWithUniqueColors( count : 3 )
            for index in 0..<newBlocks.count
            {
                availableBlocks[ index ] = newBlocks[ index ]
            }
        }
        else
        {
            // Some slots are empty, get colors from existing blocks
            var existingColors: [Color] = []
            for block in availableBlocks
            {
                if let existingBlock = block
                {
                    existingColors.append(existingBlock.color)
                }
            }
            
            // Generate new blocks for empty slots
            for slotIndex in emptySlots
            {
                let newBlock = generateBlockWithUniqueColor( excluding : existingColors )
                availableBlocks[ slotIndex ] = newBlock
                existingColors.append( newBlock.color )
            }
        }
    }

    // shows question popup when all blocks placed
    private func checkIfAllBlocksUsed( )
    {
        // Check if all blocks are nil (all used)
        var allBlocksUsed = true
        for block in availableBlocks
        {
            if block != nil
            {
                allBlocksUsed = false
                break
            }
        }
        
        if allBlocksUsed
        {
            displayQuestionPopup( )
        }
    }

    // MARK: - Flashcard Management
    
    // loads all flashcards for current set
    private func loadCardsFromSet( ) -> [ Flashcard ]
    {
        guard let setUrl = UserSession.getSetURL( for : set.name )
        else { return [ ] }
        let _cards = MarkupParser.loadFlashcardsFromJSON( fileURL : setUrl )
        
        // preload all media for cards
        var _allMediaPaths: [String] = []
        for _card in _cards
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
        
        return _cards
    }

    // fetches a flashcard adaptively based on SM2 data
    private func getRandomFlashcard( ) -> Flashcard?
    {
        if allCards.isEmpty
        {
            allCards = loadCardsFromSet()
        }
        
        guard !allCards.isEmpty
        else
        {
            return nil
        }
        
        // use adaptive selection if we have SM2 data
        if let _ = sessionUserId, let _ = sessionSetId, !sm2Snapshots.isEmpty, !flashcardIdMapping.isEmpty
        {
            let _selected = AdaptiveCardSelector.selectCards(
                flashcards: allCards,
                flashcardIdMapping: flashcardIdMapping,
                sm2Snapshots: sm2Snapshots,
                count: 1,
                targetDifficulty: 0.7
            )
            return _selected.first
        }
        
        // fallback to random if no adaptive data
        let randomIndex = Int.random( in : 0..<allCards.count )
        return allCards[ randomIndex ]
    }

    // shows the short popup quiz
    private func displayQuestionPopup( )
    {
        guard let question = getRandomFlashcard( )
        else { return }
        currentQuestion = question
        userAnswer = ""
        isAnswerCorrect = nil
        isAnswerAlmost = false
        isWaitingForDelay = false
        isAnimatingOut = false
        isAnimatingIn = false
        showQuestionPopup = true
        withAnimation( .easeOut( duration : 0.3 ) )
        {
            isAnimatingIn = true
        }
    }

    // evaluates the answer for current question
    private func checkAnswer( )
    {
        guard let question = currentQuestion
        else { return }
        let given = userAnswer.trimmingCharacters( in : .whitespacesAndNewlines )
        let correct = question.plainDefinition
        
        // Use semantic similarity for answer evaluation
        let result = ManualEvaluator.evaluate(
            userAnswer: given,
            canonicalAnswers: [correct]
        )
        matchResult = result
        
        // Handle different evaluation results
        switch result.decision
        {
        case .correct:
            isAnswerCorrect = true
            answeredQuestions.append( ( question : question, isCorrect : true ) )
            proceedWithCorrectAnswer()
            
        case .almost:
            // Show blocking modal for user to Accept/Reject
            isAnswerCorrect = nil
            almostModalProcessed = false
            showAlmostModal = true
            return
            
        case .incorrect:
            isAnswerCorrect = false
            // Reset AI verification when answer is marked incorrect
            aiVerificationResult = nil
            answeredQuestions.append( ( question : question, isCorrect : false ) )
            proceedWithIncorrectAnswer()
        }
    }
    
    // Proceed with correct answer animation and logic
    private func proceedWithCorrectAnswer() {
        Sound.correctAnswerBlocks( )
        // don't automatically close - wait for user to click next button
    }
    
    // Proceed with incorrect answer flow
    private func proceedWithIncorrectAnswer() {
        // don't automatically show new question - wait for user to click next button
    }
    
    // move to next question (called by arrow button)
    private func goToNextQuestion( )
    {
        guard isAnswerCorrect != nil
        else
        {
            return
        }
        
        isWaitingForDelay = true
        
        if isAnswerCorrect == true
        {
            // correct answer - close popup and generate new blocks
            withAnimation( .easeInOut( duration : 0.3 ) )
            {
                isAnimatingOut = true
            }
            // Wait 0.3 seconds then close popup and generate new blocks
            let delayTime = DispatchTime.now() + 0.3
            DispatchQueue.main.asyncAfter(deadline: delayTime)
            {
                showQuestionPopup = false
                isAnimatingOut = false
                generateNewBlocks( )
                isWaitingForDelay = false
            }
        }
        else
        {
            // incorrect answer - show new question
            showNewQuestion( )
            isWaitingForDelay = false
        }
    }
    
    // MARK: - AI Verification
    
    // verifies the current answer using MLX Swift LLM
    // only available when answer is marked as incorrect
    private func verifyWithAI( )
    {
        print( "[Blocks] Verify with AI: Starting verification" )
        
        guard isAnswerCorrect == false,
              let question = currentQuestion else
        {
            return
        }
        
        isVerifyingWithAI = true
        
        // start observing download progress
        startObservingDownloadProgress( )
        
        // perform verification on background thread using MLX Swift
        Task
        {
            // use the correct answer
            let canonicalAnswer = question.plainDefinition
            
            // use MLX Swift for verification
            let result = await AIEvaluator.shared.verify(
                userAnswer: userAnswer,
                canonicalAnswers: [canonicalAnswer]
            )
            
            // Print the result
            let resultText = result.isCorrect ? "Correct" : "Incorrect"
            let confidenceText = String(format: "%.2f", result.confidence)
            print( "[Blocks] Verify with AI: Result - \(resultText) (confidence: \(confidenceText))" )
            
            await MainActor.run
            {
                self.aiVerificationResult = result
                self.isVerifyingWithAI = false
                self.isDownloadingAI = false
                self.aiDownloadProgress = 1.0
                
                // if AI says it's correct, update the answer correctness
                if result.isCorrect
                {
                    self.isAnswerCorrect = true
                    // update the answered questions list
                    if let question = self.currentQuestion
                    {
                        // remove the incorrect entry if it exists (compare by term and definition)
                        var index = 0
                        while index < self.answeredQuestions.count
                        {
                            let answeredQuestion = self.answeredQuestions[index]
                            let sameTerm = answeredQuestion.question.plainTerm == question.plainTerm
                            let sameDefinition = answeredQuestion.question.plainDefinition == question.plainDefinition
                            let isIncorrect = answeredQuestion.isCorrect == false
                            
                            // Check if this is the same question marked as incorrect
                            if sameTerm && sameDefinition && isIncorrect
                            {
                                self.answeredQuestions.remove(at: index)
                                // Don't increment index because we removed an item
                            }
                            else
                            {
                                index = index + 1
                            }
                        }
                        // Add the question as correct
                        let correctAnswer = (question: question, isCorrect: true)
                        self.answeredQuestions.append(correctAnswer)
                    }
                    // proceed with correct answer flow
                    self.proceedWithCorrectAnswer( )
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
            let evaluator = AIEvaluator.shared
            
            // check initial state immediately
            self.aiDownloadProgress = evaluator.downloadProgress
            self.isDownloadingAI = evaluator.isDownloading
            
            // only observe if actually downloading
            if !evaluator.isDownloading && evaluator.downloadProgress >= 1.0
            {
                return
            }
            
            while isVerifyingWithAI
            {
                // update progress from evaluator
                self.aiDownloadProgress = evaluator.downloadProgress
                self.isDownloadingAI = evaluator.isDownloading
                
                // check every 50ms for progress updates
                do
                {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch
                {
                    // if sleep fails, just continue
                }
                
                // stop observing if verification is complete
                let verificationComplete = !isVerifyingWithAI
                let downloadComplete = !evaluator.isDownloading && evaluator.downloadProgress >= 1.0
                
                if verificationComplete || downloadComplete
                {
                    // final update
                    self.aiDownloadProgress = evaluator.downloadProgress
                    self.isDownloadingAI = evaluator.isDownloading
                    break
                }
            }
        }
    }
    
    // loads a fresh question for popup after incorrect answer
    private func showNewQuestion( )
    {
        guard let question = getRandomFlashcard( )
        else
        {
            showQuestionPopup = false
            return
        }
        currentQuestion = question
        userAnswer = ""
        isAnswerCorrect = nil
        isAnswerAlmost = false
        aiVerificationResult = nil
        isVerifyingWithAI = false
        isDownloadingAI = false
        aiDownloadProgress = 0.0
        isAnimatingIn = false
        withAnimation( .easeOut( duration : 0.3 ) )
        {
            isAnimatingIn = true
        }
    }
    
    // Handle user accepting "Almost" answer
    private func acceptAlmostAnswer() {
        guard almostModalProcessed == false else { return }
        guard let question = currentQuestion else { return }
        
        isAnswerCorrect = true
        isAnswerAlmost = true
        almostModalProcessed = true
        showAlmostModal = false
        answeredQuestions.append((question: question, isCorrect: true))
        
        Sound.correctAnswerBlocks()
        proceedWithCorrectAnswer()
    }
    
    // Handle user rejecting "Almost" answer
    private func rejectAlmostAnswer() {
        guard almostModalProcessed == false else { return }
        guard let question = currentQuestion else { return }
        
        isAnswerCorrect = false
        isAnswerAlmost = false
        almostModalProcessed = true
        showAlmostModal = false
        answeredQuestions.append((question: question, isCorrect: false))
        
        proceedWithIncorrectAnswer()
    }

    // MARK: - Database Operations
    
    // SQLite.swift: Converted to use db.prepare() and db.run() with parameter binding
    // ensures card is present in DB and returns its id
    private func ensureFlashcardId( for question : Flashcard ) -> Int64?
    {
        guard let db = self.database
        else { return nil }
        guard let setId = self.sessionSetId
        else { return nil }
        let term = question.plainTerm
        let definition = question.plainDefinition
        guard !term.isEmpty, !definition.isEmpty
        else { return nil }
        var flashcardId : Int64 = 0
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let sqlFind = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        let _findStmt = try? db.prepare(sqlFind, setId, term, definition)
        if let _row = _findStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                flashcardId = _id
            }
            else if let _id = _row[0] as? Int
            {
                flashcardId = Int64(_id)
            }
        }
        
        if flashcardId == 0
        {
            // Get the next available ID, or use 1 if none available
            let optionalNextId = DatabaseManager.nextAvailableId(
                db : db,
                table : "flashcards"
            )
            let nextId = optionalNextId ?? 1
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let insertSql = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            do
            {
                try db.run(insertSql, nextId, setId, term, definition)
                flashcardId = Int64(nextId)
            }
            catch
            {
                return nil
            }
        }
        return flashcardId == 0 ? nil : flashcardId
    }

    // commits flashcard progress to DB
    private func commitAnsweredQuestions( )
    {
        guard let userId = sessionUserId else { return }
        
        for answeredQuestion in answeredQuestions
        {
            let question = answeredQuestion.question
            let isCorrect = answeredQuestion.isCorrect
            
            // Determine the score based on correctness
            let score: Score
            if isCorrect
            {
                score = .good
            }
            else
            {
                score = .blackout
            }
            
            let evaluation = Evaluation( score : score )
            if let flashcardId = ensureFlashcardId( for : question ), let db = database
            {
                scheduler.updateProgressWithConnection(
                    db: db,
                    for: Int(flashcardId),
                    userId: userId,
                    evaluation: evaluation
                )
            }
        }
        answeredQuestions.removeAll( )
    }

    // detects if there is any way to place a block
    private func canPlaceAnyBlock( ) -> Bool
    {
        for block in availableBlocks
        {
            if let block = block
            {
                for row in 0..<10
                {
                    for col in 0..<10
                    {
                        for cell in block.cells
                        {
                            let canPlace = canPlaceBlockAtPosition(
                                block : block,
                                targetRow : row,
                                targetCol : col,
                                anchorRow : cell.row,
                                anchorCol : cell.col
                            )
                            if canPlace
                            {
                                return true
                            }
                        }
                    }
                }
            }
        }
        return false
    }

    // checks if block fits on the grid at given anchor
    private func canPlaceBlockAtPosition(
        block : BlockShape,
        targetRow : Int,
        targetCol : Int,
        anchorRow : Int,
        anchorCol : Int
    ) -> Bool
    {
        for cell in block.cells
        {
            let finalRow = targetRow + (cell.row - anchorRow)
            let finalCol = targetCol + (cell.col - anchorCol)
            if finalRow >= 10 || finalCol >= 10 || finalRow < 0 || finalCol < 0
            {
                return false
            }
            if grid[ finalRow ][ finalCol ] != nil
            {
                return false
            }
        }
        return true
    }

    // checks for game end, displays result if needed
    private func checkForGameOver( )
    {
        if !canPlaceAnyBlock( ) && !showQuestionPopup
        {
            gameOver = true
            finishGame( )
        }
    }
    
    // MARK: - Hint System
    
    // Request a hint for the best block placement
    private func requestHint() {
        guard hintsRemaining > 0 else { return }
        
        let engine = HintEngine()
        let boardState = BoardState(copying: grid)
        
        if let suggestion = engine.findBestPlacement(
            board: boardState,
            availableBlocks: availableBlocks
        ) {
            currentHint = suggestion
            hintsRemaining -= 1
            showHintAnimation = true
            gameState.setCurrentHint(suggestion)
            gameState.useHint()
            Sound.hintActivated()
        }
    }
    
    // Clear the current hint
    private func clearHint() {
        withAnimation(.easeOut(duration: 0.2)) {
            currentHint = nil
            showHintAnimation = false
        }
        gameState.clearHint()
    }

    // SQLite.swift: Converted to use Connection(path) and db.prepare()
    // initialises database access and session
    private func setupDatabaseAndSession( )
    {
        let setName = set.name
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists( )
        }
        catch
        {
            return
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let db = try? Connection(DatabaseManager.databaseURL.path)
        else { return }
        self.database = db
        if let username = UserSession.currentUsername
        {
            sessionUserId = SetPersistence.dbUserId(
                for : username,
                db : db
            )
        }
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let sql = "SELECT id FROM flashcard_sets WHERE name=? LIMIT 1;"
        let _stmt = try? db.prepare(sql, setName)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                sessionSetId = Int(_id)
            }
            else if let _id = _row[0] as? Int
            {
                sessionSetId = _id
            }
        }
        if let userId = sessionUserId, let setId = sessionSetId
        {
            // Start Blocks session using DAO
            _ = blocksDAO.startSession(userId: userId, setId: setId)
            
            // Load high score
            highScore = blocksDAO.getHighScore(userId: userId, setId: setId)
            
            // load cards and setup adaptive selection
            allCards = loadCardsFromSet()
            flashcardIdMapping = AdaptiveCardSelector.createFlashcardIdMapping(
                userId: userId,
                setId: setId,
                flashcards: allCards
            )
            sm2Snapshots = AdaptiveCardSelector.prefetchSM2Data(
                userId: userId,
                setId: setId
            )
            
            GameSessionTracker.shared.startSession(
                userId : userId,
                setId : setId,
                mode : .blocks
            )
            sessionStarted = true
            gameStartTime = Date( )
        }
    }

    // wraps up session, saves results and shows summary
    private func finishGame( )
    {
        commitAnsweredQuestions( )
        // Check all conditions before proceeding
        if sessionStarted && !sessionEnded
        {
            if let userId = sessionUserId, let setId = sessionSetId
            {
            sessionEnded = true // Mark as ended early to prevent re-entry
            
            // Open database connection
            do {
                _ = try DatabaseManager.ensureDatabaseExists()
            } catch {
                loadAndPresentSummary()
                showResults = true
                return
            }
            
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                loadAndPresentSummary()
                showResults = true
                return
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // Complete the Blocks session with final stats using the same DB connection
            let finalScore = gameState.getScore()
            let placementJSON = placementTracker.toJSON()
            let result = blocksDAO.completeSessionWithConnection(
                db: _db,
                userId: userId,
                setId: setId,
                finalScore: finalScore,
                blocksPlaced: blocksPlaced,
                linesCleared: linesCleared,
                hintsUsed: 3 - hintsRemaining,
                questionsCorrect: {
                    var correctCount = 0
                    for answeredQuestion in answeredQuestions
                    {
                        if answeredQuestion.isCorrect
                        {
                            correctCount += 1
                        }
                    }
                    return correctCount
                }(),
                questionsTotal: answeredQuestions.count,
                placementData: placementJSON
            )
            
            switch result {
            case .success(let sessionId):
                print("[Blocks] Session completed successfully: \(sessionId)")
                // Update high score if this is a new record
                if finalScore > highScore {
                    highScore = finalScore
                    isNewHighScore = true
                }
                
                // Then call GameSessionTracker which will check achievements
                GameSessionTracker.shared.endSessionWithConnection(
                    db: _db,
                    userId: userId,
                    setId: setId,
                    mode: .blocks
                )
            case .failure(let error):
                print("[Blocks] Failed to complete session: \(error.message)")
            }
            }
        }
        loadAndPresentSummary( )
        showResults = true
    }

    // queries DB for user statistics and populates summary
    private func loadAndPresentSummary( )
    {
        guard let userId = sessionUserId, let setId = sessionSetId
        else
        {
            showBasicSummary( )
            return
        }
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists( )
        }
        catch
        {
            showBasicSummary( )
            return
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let db = try? Connection(DatabaseManager.databaseURL.path)
        else
        {
            showBasicSummary( )
            return
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        var sessionsCountBlocks : Int = 0
        var avgTimeTakenBlocks : Double = 0.0
        let sql = "SELECT sessions_count_blocks, avg_time_taken_blocks FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _stmt = try? db.prepare(sql, userId, setId)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
            if let _count = _row[0] as? Int64
            {
                sessionsCountBlocks = Int(_count)
            }
            else if let _count = _row[0] as? Int
            {
                sessionsCountBlocks = _count
            }
            
            if let _avg = _row[1] as? Double
            {
                avgTimeTakenBlocks = _avg
            }
            else if let _avg = _row[1] as? Int64
            {
                avgTimeTakenBlocks = Double(_avg)
            }
            else if let _avg = _row[1] as? Int
            {
                avgTimeTakenBlocks = Double(_avg)
            }
        }
        DispatchQueue.main.async
        {
            self.summaryData = BlocksSummary(
                totalBlocksPlaced : self.blocksPlaced,
                totalLinesCleared : self.linesCleared,
                finalScore : self.gameState.getScore( ),
                sessionsCountBlocks : sessionsCountBlocks,
                avgTimeTakenBlocks : avgTimeTakenBlocks
            )
        }
    }

    // fallback summary for when DB unavailable
    private func showBasicSummary( )
    {
        DispatchQueue.main.async
        {
            self.summaryData = BlocksSummary(
                totalBlocksPlaced : self.blocksPlaced,
                totalLinesCleared : self.linesCleared,
                finalScore : self.gameState.getScore( ),
                sessionsCountBlocks : 0,
                avgTimeTakenBlocks : 0.0
            )
        }
    }
    
    private func formatSessionDuration() -> String
    {
        let duration = Date().timeIntervalSince(gameStartTime)
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }
    
    private func endSession( )
    {
        guard sessionStarted, !sessionEnded else { return }
        guard let userId = sessionUserId, let setId = sessionSetId else { return }
        
        // Complete the Blocks session with current stats
        let currentScore = gameState.getScore()
        let placementJSON = placementTracker.toJSON()
        let result = blocksDAO.completeSession(
            userId: userId,
            setId: setId,
            finalScore: currentScore,
            blocksPlaced: blocksPlaced,
            linesCleared: linesCleared,
            hintsUsed: 3 - hintsRemaining,
            questionsCorrect: answeredQuestions.filter { $0.isCorrect }.count,
            questionsTotal: answeredQuestions.count,
            placementData: placementJSON
        )
        
        switch result {
        case .success(let sessionId):
            print("[Blocks] Session ended successfully: \(sessionId)")
            // Update high score if this is a new record
            if currentScore > highScore {
                highScore = currentScore
                isNewHighScore = true
            }
        case .failure(let error):
            print("[Blocks] Failed to end session: \(error.message)")
        }
        
        // Mark session as ended immediately to prevent onDisappear from duplicating work
        sessionEnded = true
        
        Task {
            await commitAnsweredQuestionsInBackground()
            await endSessionInBackground()
        }
        
        loadAndPresentSummary( )
    }
    
    // Helper method to commit questions in background
    private func commitAnsweredQuestionsInBackground() async {
        guard let database = database else { return }
        
        for (question, isCorrect) in answeredQuestions {
            let score: Score = isCorrect ? .good : .blackout
            let evaluation = Evaluation(score: score)
            
            if let flashcardId = await findOrCreateFlashcard(question: question, database: database),
               let userId = sessionUserId
            {
                scheduler.updateProgressWithConnection(
                    db: database,
                    for: Int(flashcardId),
                    userId: userId,
                    evaluation: evaluation
                )
            }
        }
    }
    
    // Helper method to end session in background
    private func endSessionInBackground() async {
        guard let userId = sessionUserId, let setId = sessionSetId, let db = database else { return }
        
        GameSessionTracker.shared.endSessionWithConnection(
            db: db,
            userId: userId,
            setId: setId,
            mode: .blocks
        )
        
        await MainActor.run {
            sessionEnded = true
        }
    }
    
    // SQLite.swift: Converted to use db.prepare() and db.run() with parameter binding
    // Helper method to find or create flashcard
    private func findOrCreateFlashcard(question: Flashcard, database: Connection) async -> Int64? {
        guard let setId = sessionSetId else { return nil }
        
        let term = question.plainTerm
        let definition = question.plainDefinition
        
        // First try to find existing flashcard
        if let existingId = await findFlashcard(term: term, definition: definition, setId: setId, database: database) {
            return existingId
        }
        
        // Create new flashcard if not found
        return await createFlashcard(term: term, definition: definition, setId: setId, database: database)
    }
    
    // SQLite.swift: Converted to use db.prepare() and row iteration
    // Helper method to find existing flashcard
    private func findFlashcard(term: String, definition: String, setId: Int, database: Connection) async -> Int64? {
        let sql = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _stmt = try? database.prepare(sql, setId, term, definition)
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
        return nil
    }
    
    // SQLite.swift: Converted to use db.run() with parameter binding
    // Helper method to create new flashcard
    private func createFlashcard(term: String, definition: String, setId: Int, database: Connection) async -> Int64? {
        guard let nextId = DatabaseManager.nextAvailableId(db: database, table: "flashcards") else { return nil }
        
        let sql = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        do
        {
            try database.run(sql, nextId, setId, term, definition)
            return nextId
        }
        catch
        {
            return nil
        }
    }

    // MARK: - UI Components
    
    // builds main game UI
    var body : some SwiftUI.View
    {
        VStack( spacing : 18 )
        {
                HStack( spacing : 12 )
                {
                    Button(
                        action :
                        {
                            // End session and show summary instead of directly exiting
                            endSession()
                            showResults = true
                        }
                    )
                    {
                        Image( systemName : "xmark" )
                            .font( .system( size : 16, weight : .semibold ) )
                            .foregroundStyle( .white )
                            .frame( width : 34, height : 34 )
                    }
                    .buttonStyle( .plain )
                    Text( set.name )
                        .font( .system( size : 24, weight : .semibold ) )
                        .foregroundStyle( .white )
                    Spacer( )
                    HStack( spacing : 12 )
                    {
                        VStack( spacing : 2 )
                        {
                            Text( "Score" )
                                .font( .system( size : 12, weight : .medium ) )
                                .foregroundStyle( .white.opacity( 0.7 ) )
                            Text( "\( gameState.getScore( ) )" )
                                .font( .system( size : 18, weight : .semibold ) )
                                .foregroundStyle( .white )
                        }
                        .padding( .vertical, 6 )
                        .padding( .horizontal, 10 )
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill( Color.clear )
                                .glassEffect( .regular, in : .rect(cornerRadius: 10) )
                        )
                        
                        VStack( spacing : 2 )
                        {
                            Text( "High Score" )
                                .font( .system( size : 12, weight : .medium ) )
                                .foregroundStyle( .white.opacity( 0.7 ) )
                            Text( "\( highScore )" )
                                .font( .system( size : 18, weight : .semibold ) )
                                .foregroundStyle({
                                    if highScore > 0
                                    {
                                        return AppColors.successColor
                                    }
                                    else
                                    {
                                        return .white.opacity(0.6)
                                    }
                                }())
                        }
                        .padding( .vertical, 6 )
                        .padding( .horizontal, 10 )
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill( Color.clear )
                                .glassEffect( .regular, in : .rect(cornerRadius: 10) )
                        )
                    }
                    Button( action: { requestHint() } )
                    {
                        HStack( spacing : 6 )
                        {
                            Image( systemName : "lightbulb.fill" )
                                .font( .system( size : 14, weight : .semibold ) )
                            Text( "Hint (\(hintsRemaining))" )
                                .font( .system( size : 14, weight : .semibold ) )
                        }
                    }
                    .buttonStyle( .plain )
                    .padding( .horizontal, 12 )
                    .padding( .vertical, 6 )
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .fill({
                                if hintsRemaining == 0
                                {
                                    return AppColors.subtleText.opacity(0.2)
                                }
                                else
                                {
                                    return AppColors.accentColor.opacity(0.2)
                                }
                            }())
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .stroke({
                                if hintsRemaining == 0
                                {
                                    return AppColors.subtleText
                                }
                                else
                                {
                                    return AppColors.accentColor
                                }
                            }(), lineWidth : 1 )
                    )
                    .disabled( hintsRemaining == 0 || currentHint != nil )
                    .opacity({
                        if hintsRemaining == 0
                        {
                            return 0.4
                        }
                        else
                        {
                            return 1.0
                        }
                    }())
                    
                    Button( "End Session" )
                    {
                        if sessionStarted && !sessionEnded
                        {
                            endSession( )
                        }
                        showResults = true
                    }
                    .buttonStyle( .plain )
                    .padding( .horizontal, 12 )
                    .padding( .vertical, 6 )
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill( AppColors.errorColor.opacity( 0.2 ) )
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .stroke( AppColors.errorColor, lineWidth : 1 )
                    )
                }
                Spacer( minLength : 8 )
                BoardView(
                    grid: $grid,
                    availableBlocks: $availableBlocks,
                    boardColor: boardColor,
                    cellEmptyColor: cellEmptyColor,
                    cellFilledColor: cellFilledColor,
                    onPlacementFailed: { shakeBlockHolder = true },
                    clearingCells: $clearingCells,
                    currentHint: $currentHint,
                    onBlockPlaced: {
                        blocksPlaced += 1
                        clearHint()  // Clear hint when block is placed
                        checkIfAllBlocksUsed()
                        checkForGameOver()
                    },
                    onLinesCleared: { count in
                        linesCleared += count
                    },
                    placementTracker: placementTracker
                )
                    .frame( width : 520, height : 520 )
                    .padding( .horizontal, 0 )
                BlockHolder(
                    cellCornerRadius: 6,
                    availableBlocks: $availableBlocks,
                    shake: $shakeBlockHolder,
                    currentHint: $currentHint
                )
                    .padding( .top, 8 )
                    .frame( width : 520 )
                Spacer( minLength : 8 )
            }
            .padding( 20 )
        .navigationTitle( "Blocks" )
        .onAppear
        {
            setupDatabaseAndSession( )
            placementTracker.clear() // Reset placement tracking for new session
            
            // Check if all blocks are empty
            var allEmpty = true
            for block in availableBlocks
            {
                if block != nil
                {
                    allEmpty = false
                    break
                }
            }
            
            if allEmpty
            {
                let initialBlocks = generateRandomBlocksWithUniqueColors( count : 3 )
                for index in 0..<initialBlocks.count
                {
                    availableBlocks[ index ] = initialBlocks[ index ]
                }
            }
        }
        .sheet( isPresented : $showResults )
        {
            resultsSheetView
        }
        .onDisappear
        {
            // when user quits, just end session without checking achievements
            // achievements should only be checked when game finishes properly
            if sessionStarted && !sessionEnded
            {
                if let userId = sessionUserId, let setId = sessionSetId
                {
                    // complete session but don't check achievements (user quit, didn't finish)
                    let currentScore = gameState.getScore()
                    let placementJSON = placementTracker.toJSON()
                    let _ = blocksDAO.completeSession(
                        userId: userId,
                        setId: setId,
                        finalScore: currentScore,
                        blocksPlaced: blocksPlaced,
                        linesCleared: linesCleared,
                        hintsUsed: 3 - hintsRemaining,
                        questionsCorrect: answeredQuestions.filter { $0.isCorrect }.count,
                        questionsTotal: answeredQuestions.count,
                        placementData: placementJSON
                    )
                    
                    // end session without checking achievements
                    if let db = database
                    {
                        GameSessionTracker.shared.endSessionWithConnection(
                            db: db,
                            userId: userId,
                            setId: setId,
                            mode: .blocks
                        )
                    }
                    sessionEnded = true
                }
            }
            // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
            self.database = nil
        }
        .overlay(
            Group
            {
                if showAlmostModal
                {
                    almostModalView
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.9).combined(with: .opacity),
                            removal: .scale(scale: 0.95).combined(with: .opacity)
                        ))
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: showAlmostModal)
                }
                
                if showQuestionPopup
                {
                    questionPopupView
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.9).combined(with: .opacity),
                            removal: .scale(scale: 0.95).combined(with: .opacity)
                        ))
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: showQuestionPopup)
                }
            }
        )
    }

    // renders game results/summary popup
    @ViewBuilder
    private var resultsSheetView : some SwiftUI.View
    {
        // Get values from summary data if available, otherwise use current values
        let totalBlocksPlaced = summaryData?.totalBlocksPlaced ?? blocksPlaced
        let totalLinesCleared = summaryData?.totalLinesCleared ?? linesCleared
        let finalScore = summaryData?.finalScore ?? gameState.getScore()
        
        VStack( spacing : 12 )
        {
            Text( "Game Over" )
                .font( .title2.weight( .semibold ) )
                .foregroundStyle( AppColors.primaryText )
            HStack
            {
                Text( "Final Score" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( "\(finalScore)" )
                    .foregroundStyle( AppColors.primaryText )
            }
            HStack
            {
                Text( "High Score" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                HStack( spacing : 4 )
                {
                    if isNewHighScore
                    {
                        Image( systemName : "star.fill" )
                            .font( .system( size : 14, weight : .semibold ) )
                            .foregroundStyle( AppColors.successColor )
                    }
                    Text( "\(highScore)" )
                        .foregroundStyle( highScore > 0 ? AppColors.successColor : AppColors.primaryText )
                }
            }
            if isNewHighScore
            {
                HStack
                {
                    Image( systemName : "trophy.fill" )
                        .font( .system( size : 16, weight : .semibold ) )
                        .foregroundStyle( AppColors.successColor )
                    Text( "New High Score!" )
                        .font( .system( size : 16, weight : .semibold ) )
                        .foregroundStyle( AppColors.successColor )
                    Spacer( )
                }
                .padding( .vertical, 8 )
                .padding( .horizontal, 12 )
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .fill( AppColors.successColor.opacity( 0.1 ) )
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .stroke( AppColors.successColor.opacity( 0.3 ), lineWidth : 1 )
                )
            }
            HStack
            {
                Text( "Blocks Placed" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( "\(totalBlocksPlaced)" )
                    .foregroundStyle( AppColors.primaryText )
            }
            HStack
            {
                Text( "Lines Cleared" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( "\(totalLinesCleared)" )
                    .foregroundStyle( AppColors.primaryText )
            }
            HStack
            {
                Text( "Blocks Remaining" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text({
                    var count = 0
                    for block in availableBlocks
                    {
                        if block != nil
                        {
                            count += 1
                        }
                    }
                    return "\(count)"
                }())
                    .foregroundStyle( AppColors.primaryText )
            }
            HStack
            {
                Text( "Session Duration" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( formatSessionDuration() )
                    .foregroundStyle( AppColors.primaryText )
            }
            Button( "Done" )
            {
                showResults = false
                if let onBack
                { onBack( ) }
                else
                { _dismiss( ) }
            }
            .buttonStyle( .plain )
            .padding( .top, 8 )
        }
        .padding( 20 )
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill( .regularMaterial )
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke( AppColors.borderColor, lineWidth : 1 )
        )
    }

    // renders question popup quiz for extra block generation
    @ViewBuilder
    private var questionPopupView : some SwiftUI.View
    {
        ZStack
        {
            VStack( spacing : 0 )
            {
                if let question = currentQuestion
                {
                    VStack( spacing : 16 )
                    {
                        VStack( spacing : 8 )
                        {
                            Image( systemName : "brain.head.profile" )
                                .font( .system( size : 32, weight : .medium ) )
                                .foregroundStyle( AppColors.tertiaryText )
                            Text( "Quick Quiz" )
                                .font( .title2.weight( .semibold ) )
                                .foregroundStyle( AppColors.primaryText )
                        }
                        VStack( spacing : 12 )
                        {
                            Text( "What is the definition of:" )
                                .font( .subheadline.weight( .medium ) )
                                .foregroundStyle( AppColors.tertiaryText )
                            
                            // Display media if available
                            if let termMediaPath = question.termMediaPath, !termMediaPath.isEmpty
                            {
                                let _ = print("[Blocks] Rendering MediaDisplayView for question, path: \(termMediaPath)")
                                MediaDisplayView(mediaPath: termMediaPath, context: .term)
                                    .padding(.horizontal, 16)
                            }
                            else
                            {
                                let _ = print("[Blocks] No media to display for question. termMediaPath: \(question.termMediaPath ?? "nil")")
                            }
                            
                            Text( question.formattedTerm )
                                .multilineTextAlignment( .center )
                                .lineLimit( 4 )
                                .minimumScaleFactor( 0.7 )
                                .padding( .horizontal, 16 )
                                .fixedSize( horizontal : false, vertical : true )
                        }
                    }
                    .padding( .top, 24 )
                    .padding( .horizontal, 24 )
                    .padding( .bottom, 16 )
                    VStack( spacing : 20 )
                    {
                        VStack( spacing : 8 )
                        {
                            TextField(
                                "Type the term",
                                text: $userAnswer
                            )
                                .textFieldStyle( .plain )
                                .font( .body )
                                .foregroundStyle( AppColors.primaryText )
                                .padding( .horizontal, 16 )
                                .padding( .vertical, 14 )
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                        .fill( answerFieldBackgroundColor )
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                .stroke( answerFieldBorderColor, lineWidth : 1.5 )
                                        )
                                )
                                .disabled(
                                    isAnswerCorrect != nil
                                    || isWaitingForDelay
                                )
                                .onSubmit
                                {
                                    if isAnswerCorrect == nil
                                        && !isWaitingForDelay
                                    {
                                        checkAnswer( )
                                    }
                                }
                                .animation(
                                    .easeInOut( duration : 0.2 ),
                                    value : isAnswerCorrect
                                )
                            if let isCorrect = isAnswerCorrect
                            {
                                VStack( spacing : 12 )
                                {
                                    HStack( spacing : 6 )
                                    {
                                        Image(
                                            systemName: {
                                                if isCorrect
                                                {
                                                    return "checkmark.circle.fill"
                                                }
                                                else
                                                {
                                                    return "xmark.circle.fill"
                                                }
                                            }()
                                        )
                                            .font( .caption.weight( .semibold ) )
                                            .foregroundStyle({
                                                if isCorrect && isAnswerAlmost
                                                {
                                                    return Color.orange
                                                }
                                                else if isCorrect
                                                {
                                                    return AppColors.successColor
                                                }
                                                else
                                                {
                                                    return AppColors.errorColor
                                                }
                                            }())
                                        Text({
                                            if isCorrect && isAnswerAlmost
                                            {
                                                return "Close enough"
                                            }
                                            else if isCorrect
                                            {
                                                return "Correct!"
                                            }
                                            else
                                            {
                                                return "Not quite right"
                                            }
                                        }())
                                            .font( .caption.weight( .medium ) )
                                            .foregroundStyle({
                                                if isCorrect && isAnswerAlmost
                                                {
                                                    return Color.orange
                                                }
                                                else if isCorrect
                                                {
                                                    return AppColors.successColor
                                                }
                                                else
                                                {
                                                    return AppColors.errorColor
                                                }
                                            }())
                                    }
                                    .transition(
                                        .asymmetric(
                                            insertion: .scale(scale: 0.8).combined(with: .opacity),
                                            removal: .opacity
                                        )
                                    )
                                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isAnswerCorrect)
                                    
                                    // show "Verify with AI" button only when answer is incorrect
                                    if !isCorrect
                                    {
                                        VStack( spacing : 12 )
                                        {
                                            Button( action :
                                            {
                                                verifyWithAI( )
                                            } )
                                            {
                                                HStack
                                                {
                                                    if isVerifyingWithAI
                                                    {
                                                        ProgressView( )
                                                            .scaleEffect( 0.8 )
                                                            .progressViewStyle( CircularProgressViewStyle( tint : AppColors.accentColor ) )
                                                    }
                                                    else
                                                    {
                                                        Image( systemName : "sparkles" )
                                                    }
                                                    Text({
                                                        if isVerifyingWithAI
                                                        {
                                                            return "Verifying..."
                                                        }
                                                        else
                                                        {
                                                            return "Verify with AI"
                                                        }
                                                    }())
                                                        .font( .system( size : 14, weight : .medium ) )
                                                }
                                                .foregroundStyle( AppColors.accentColor )
                                                .padding( .horizontal, 16 )
                                                .padding( .vertical, 10 )
                                                .background(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                        .fill( Color.clear )
                                                        .glassEffect( .regular, in : .rect(cornerRadius: 10) )
                                                )
                                                .overlay(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                        .stroke( AppColors.accentColor.opacity( 0.4 ), lineWidth : 1 )
                                                )
                                            }
                                            .buttonStyle( .plain )
                                            .disabled( isVerifyingWithAI )
                                            
                                            // show download progress only when actually downloading
                                            if isDownloadingAI && aiDownloadProgress < 1.0
                                            {
                                                VStack(spacing: 12)
                                                {
                                                    ProgressView(value: aiDownloadProgress)
                                                        .progressViewStyle(.linear)
                                                        .tint(AppColors.accentColor)
                                                    
                                                    HStack
                                                    {
                                                        Text("Downloading AI model")
                                                            .font(.subheadline)
                                                            .foregroundStyle(AppColors.secondaryText)
                                                        Spacer()
                                                        Text("\(Int(aiDownloadProgress * 100))%")
                                                            .font(.subheadline.monospacedDigit())
                                                            .foregroundStyle(AppColors.textOpacity80)
                                                    }
                                                }
                                                .padding(.horizontal, 4)
                                                .transition( .opacity.combined( with : .scale( scale : 0.9 ) ) )
                                            }
                                        }
                                        
                                        // show AI verification result if available
                                        if let aiResult = aiVerificationResult
                                        {
                                            HStack
                                            {
                                                Image( systemName: {
                                                    if aiResult.isCorrect
                                                    {
                                                        return "checkmark.circle.fill"
                                                    }
                                                    else
                                                    {
                                                        return "xmark.circle.fill"
                                                    }
                                                }() )
                                                    .foregroundStyle({
                                                        if aiResult.isCorrect
                                                        {
                                                            return AppColors.successColor
                                                        }
                                                        else
                                                        {
                                                            return AppColors.errorColor
                                                        }
                                                    }())
                                                VStack( alignment : .leading, spacing : 4 )
                                                {
                                                    Text({
                                                        if aiResult.isCorrect
                                                        {
                                                            return "AI Verification: Correct"
                                                        }
                                                        else
                                                        {
                                                            return "AI Verification: Incorrect"
                                                        }
                                                    }())
                                                        .font( .system( size : 14, weight : .semibold ) )
                                                        .foregroundStyle({
                                                            if aiResult.isCorrect
                                                            {
                                                                return AppColors.successColor
                                                            }
                                                            else
                                                            {
                                                                return AppColors.errorColor
                                                            }
                                                        }())
                                                    Text( aiResult.explanation )
                                                        .font( .system( size : 12 ) )
                                                        .foregroundStyle( AppColors.secondaryText )
                                                }
                                                Spacer( )
                                            }
                                            .padding( .horizontal, 12 )
                                            .padding( .vertical, 8 )
                                            .background(
                                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                    .fill({
                                                        if aiResult.isCorrect
                                                        {
                                                            return AppColors.successColor.opacity(0.1)
                                                        }
                                                        else
                                                        {
                                                            return AppColors.errorColor.opacity(0.1)
                                                        }
                                                    }())
                                            )
                                            .transition( .opacity.combined( with : .scale( scale : 0.9 ) ) )
                                        }
                                    }
                                }
                            }
                        }
                        VStack( spacing : 12 )
                        {
                            // Only show Submit Answer button when answer hasn't been submitted yet
                            if isAnswerCorrect == nil
                        {
                            Button(
                                action :
                                {
                                        if !isWaitingForDelay
                                    {
                                        checkAnswer( )
                                    }
                                }
                            )
                            {
                                HStack( spacing : 8 )
                                {
                                    Image( systemName : submitButtonIcon )
                                        .font( .system( size : 16, weight : .semibold ) )
                                    Text( submitButtonText )
                                        .font( .body.weight( .semibold ) )
                                }
                                .foregroundStyle( AppColors.primaryText )
                                .frame( maxWidth : .infinity )
                                .padding( .vertical, 14 )
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                        .fill( submitButtonBackgroundColor )
                                )
                            }
                            .buttonStyle( .plain )
                                .disabled( isWaitingForDelay )
                                .opacity( isWaitingForDelay ? 0.6 : 1.0 )
                            .animation(
                                .easeInOut( duration : 0.2 ),
                                    value : isWaitingForDelay
                            )
                            }
                            
                            // show next question button when answer is submitted
                            if isAnswerCorrect != nil
                            {
                                Button( action :
                                {
                                    goToNextQuestion( )
                                } )
                                {
                                    HStack( spacing : 8 )
                                    {
                                        Text( "Continue" )
                                            .font( .body.weight( .semibold ) )
                                        Image( systemName : "chevron.right" )
                                            .font( .system( size : 16, weight : .semibold ) )
                                    }
                                    .foregroundStyle( AppColors.primaryText )
                                    .frame( maxWidth : .infinity )
                                    .padding( .vertical, 14 )
                                    .background(
                                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                            .fill( AppColors.buttonBackground )
                                    )
                                }
                                .buttonStyle( .plain )
                                .disabled( isWaitingForDelay )
                                .opacity({
                                    if isWaitingForDelay
                                    {
                                        return 0.6
                                    }
                                    else
                                    {
                                        return 1.0
                                    }
                                }())
                                .animation(
                                    .easeInOut( duration : 0.2 ),
                                    value : isWaitingForDelay
                                )
                            }
                        }
                    }
                    .padding( .horizontal, 24 )
                    .padding( .bottom, 24 )
                }
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill( Color.clear )
                    .glassEffect( .regular, in : .rect(cornerRadius: 24) )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .stroke( AppColors.strongBorderColor, lineWidth : 1 )
            )
            .frame( maxWidth : 420 )
            .shadow(
                color : AppColors.shadowColor,
                radius : 20,
                x : 0,
                y : 10
            )
        }
    }

    // MARK: - Computed Properties
    
    // returns popup background colour based on answer
    private var answerFieldBackgroundColor : Color
    {
        guard let isCorrect = isAnswerCorrect else {
            return AppColors.inputBackground
        }
        
        if isCorrect && isAnswerAlmost {
            return Color.orange.opacity(0.15)
        }
        
        if isCorrect
        {
            return AppColors.successBackground
        }
        else
        {
            return AppColors.errorBackground
        }
    }

    // returns popup border colour based on answer
    private var answerFieldBorderColor : Color
    {
        guard let isCorrect = isAnswerCorrect else {
            return AppColors.subtleText
        }
        
        if isCorrect && isAnswerAlmost {
            return Color.orange
        }
        
        if isCorrect
        {
            return AppColors.successColor
        }
        else
        {
            return AppColors.errorColor
        }
    }

    // returns button background colour according to answer correctness
    private var submitButtonBackgroundColor : Color
    {
        guard let isCorrect = isAnswerCorrect else {
            return AppColors.buttonBackground
        }
        
        if isCorrect && isAnswerAlmost {
            return Color.orange.opacity(0.8)
        }
        
        if isCorrect
        {
            return AppColors.successBorder
        }
        else
        {
            return AppColors.errorBorder
        }
    }

    // decides popup button label
    private var submitButtonText : String
    {
        return "Submit Answer"
    }

    // decides popup button icon
    private var submitButtonIcon : String
    {
        if isWaitingForDelay
        {
            if isAnswerCorrect == true
            {
                return "checkmark.circle.fill"
            }
            else
            {
                return "paperplane.fill"
            }
        }
        
        guard let isCorrect = isAnswerCorrect else {
            return "paperplane.fill"
        }
        
        if isCorrect
        {
            return "checkmark.circle.fill"
        }
        else
        {
            return "paperplane.fill"
        }
    }
    
    // MARK: - Almost Modal View
    
    /// Blocking modal for "Almost" decision (user must Accept or Reject)
    @ViewBuilder private var almostModalView: some SwiftUI.View
    {
        ZStack
        {
            // Dimmed background
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { /* Prevent dismissal by tapping outside */ }
            
            VStack(spacing: 0)
            {
                VStack(spacing: 16)
                {
                    // Icon and title
                    VStack(spacing: 8)
                    {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(Color.orange)
                        Text("Almost Correct")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                    }
                    
                    // Explanation
                    VStack(spacing: 12)
                    {
                        Text("Your answer is close to the expected answer.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.tertiaryText)
                            .multilineTextAlignment(.center)
                        
                        // Show user answer
                        VStack(spacing: 8)
                        {
                            Text("Your answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.tertiaryText)
                            Text(userAnswer)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(Color.orange.opacity(0.15))
                                )
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
                                )
                        }
                        
                        // Show expected answer
                        VStack(spacing: 8)
                        {
                            Text("Expected answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.tertiaryText)
                            if let question = currentQuestion
                            {
                                Text(question.plainDefinition)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(AppColors.primaryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                            .fill(AppColors.successBackground)
                                    )
                                    .overlay(
                                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                            .stroke(AppColors.successColor.opacity(0.3), lineWidth: 1)
                                    )
                            }
                        }
                        
                        // Show similarity score
                        if let result = matchResult
                        {
                            VStack(spacing: 8) {
                                // User-friendly similarity display
                                let similarityPercent = Int(result.score * 100)
                                
                                // Determine which threshold was crossed
                                let thresholdCrossed = result.score >= 0.72 ? "Correct" : (result.score >= 0.62 ? "Almost" : "Incorrect")
                                
                                Text("Similarity: \(similarityPercent)% (\(thresholdCrossed))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColors.tertiaryText)
                            }
                        }
                    }
                }
                .padding(.top, 24)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                
                // Action buttons
                VStack(spacing: 12)
                {
                    // Accept button
                    Button(action: { acceptAlmostAnswer() })
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Accept as Correct")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .fill(AppColors.successColor)
                        )
                    }
                    .buttonStyle(.plain)
                    
                    // Reject button
                    Button(action: { rejectAlmostAnswer() })
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("This is Wrong")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                                .fill(AppColors.errorColor)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 440)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
    }

}
