import SwiftUI
import Foundation
import SQLite3

fileprivate let sqlLiteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)


struct BlocksView : View
{
    // main state and flashcard/game objects
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var _dismiss
    @State private var grid: [[Color?]] = Array(repeating: Array(repeating: nil, count: 10), count: 10)
    @State private var availableBlocks: [BlockShape?] = Array(repeating: nil, count: 3)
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
    @State private var database: OpaquePointer?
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
        let emptySlots = availableBlocks.enumerated( ).compactMap
        {
            idx, block in block == nil ? idx : nil
        }
        if emptySlots.count == 3
        {
            let newBlocks = generateRandomBlocksWithUniqueColors( count : 3 )
            for ( idx, block ) in newBlocks.enumerated( )
            {
                availableBlocks[ idx ] = block
            }
        }
        else
        {
            var existingColors = availableBlocks.compactMap { $0?.color }
            for idx in emptySlots
            {
                let newBlock = generateBlockWithUniqueColor( excluding : existingColors )
                availableBlocks[ idx ] = newBlock
                existingColors.append( newBlock.color )
            }
        }
    }

    // shows question popup when all blocks placed
    private func checkIfAllBlocksUsed( )
    {
        if availableBlocks.allSatisfy( { $0 == nil } )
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
        return MarkupParser.loadFlashcardsFromJSON( fileURL : setUrl )
    }

    // fetches a random flashcard for quiz
    private func getRandomFlashcard( ) -> Flashcard?
    {
        let cards = loadCardsFromSet( )
        guard !cards.isEmpty
        else { return nil }
        let index = Int.random( in : 0..<cards.count )
        return cards[ index ]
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
            DispatchQueue.main.asyncAfter(
                deadline : .now( ) + 0.3
            )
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
            do
            {
                // use the correct answer
                let canonicalAnswer = question.plainDefinition
                
                // use MLX Swift for verification
                let result = await AIEvaluator.shared.verify(
                    userAnswer: userAnswer,
                    canonicalAnswers: [canonicalAnswer]
                )
                
                print( "[Blocks] Verify with AI: Result - \(result.isCorrect ? "Correct" : "Incorrect") (confidence: \(String(format: "%.2f", result.confidence)))" )
                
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
                                
                                if sameTerm && sameDefinition && isIncorrect
                                {
                                    self.answeredQuestions.remove(at: index)
                                }
                                else
                                {
                                    index = index + 1
                                }
                            }
                            self.answeredQuestions.append( ( question : question, isCorrect : true ) )
                        }
                        // proceed with correct answer flow
                        self.proceedWithCorrectAnswer( )
                    }
                }
            }
            catch
            {
                await MainActor.run
                {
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
    
    // observes download progress from AIEvaluator and updates published properties
    private func startObservingDownloadProgress( )
    {
        Task
        {
            @MainActor in
            let evaluator = AIEvaluator.shared
            while isVerifyingWithAI
            {
                // update progress from evaluator
                self.aiDownloadProgress = evaluator.downloadProgress
                self.isDownloadingAI = evaluator.isDownloading
                
                // check every 50ms for progress updates
                try? await Task.sleep( nanoseconds: 50_000_000 )
                
                // stop observing if verification is complete or download is done
                if !isVerifyingWithAI || ( !evaluator.isDownloading && evaluator.downloadProgress >= 1.0 )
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
    
    // ensures card is present in DB and returns its id
    private func ensureFlashcardId( for question : Flashcard ) -> Int64?
    {
        guard let db = self.database
        else { return nil }
        guard let setId = self.sessionSetId
        else { return nil }
        var statement : OpaquePointer?
        let term = question.plainTerm
        let definition = question.plainDefinition
        guard !term.isEmpty, !definition.isEmpty
        else { return nil }
        var flashcardId : Int64 = 0
        let sqlFind = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        if sqlite3_prepare_v2( db, sqlFind, -1, &statement, nil ) == SQLITE_OK
        {
            sqlite3_bind_int64( statement, 1, Int64( setId ) )
            sqlite3_bind_text( statement, 2, (term as NSString).utf8String, -1, sqlLiteTransient )
            sqlite3_bind_text( statement, 3, (definition as NSString).utf8String, -1, sqlLiteTransient )
            if sqlite3_step( statement ) == SQLITE_ROW
            {
                flashcardId = sqlite3_column_int64( statement, 0 )
            }
            sqlite3_finalize( statement )
        }
        if flashcardId == 0
        {
            let nextId = DatabaseManager.nextAvailableId(
                db : db,
                table : "flashcards"
            ) ?? 1
            let insertSql = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            if sqlite3_prepare_v2( db, insertSql, -1, &statement, nil ) == SQLITE_OK
            {
                sqlite3_bind_int64( statement, 1, sqlite3_int64( nextId ) )
                sqlite3_bind_int64( statement, 2, Int64( setId ) )
                sqlite3_bind_text( statement, 3, (term as NSString).utf8String, -1, sqlLiteTransient )
                sqlite3_bind_text( statement, 4, (definition as NSString).utf8String, -1, sqlLiteTransient )
                if sqlite3_step( statement ) == SQLITE_DONE
                {
                    flashcardId = sqlite3_int64( nextId )
                }
                sqlite3_finalize( statement )
            }
        }
        return flashcardId == 0 ? nil : flashcardId
    }

    // commits flashcard progress to DB
    private func commitAnsweredQuestions( )
    {
        guard let userId = sessionUserId else { return }
        for ( question, isCorrect ) in answeredQuestions
        {
            let score : Score = isCorrect ? .good : .blackout
            let evaluation = Evaluation( score : score )
            if let flashcardId = ensureFlashcardId( for : question )
            {
                scheduler.updateProgress(
                    for : Int( flashcardId ),
                    userId : userId,
                    evaluation : evaluation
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
        var db : OpaquePointer?
        guard sqlite3_open( DatabaseManager.databaseURL.path, &db ) == SQLITE_OK
        else { return }
        self.database = db
        if let username = UserSession.currentUsername
        {
            sessionUserId = SetPersistence.dbUserId(
                for : username,
                db : db
            )
        }
        var statement : OpaquePointer?
        let sql = "SELECT id FROM flashcard_sets WHERE name=? LIMIT 1;"
        if sqlite3_prepare_v2( database, sql, -1, &statement, nil ) == SQLITE_OK
        {
            sqlite3_bind_text( statement, 1, ( setName as NSString ).utf8String, -1, sqlLiteTransient )
            if sqlite3_step( statement ) == SQLITE_ROW
            {
                sessionSetId = Int( sqlite3_column_int64( statement, 0 ) )
            }
            sqlite3_finalize( statement )
        }
        if let userId = sessionUserId, let setId = sessionSetId
        {
            // Start Blocks session using DAO
            _ = blocksDAO.startSession(userId: userId, setId: setId)
            
            // Load high score
            highScore = blocksDAO.getHighScore(userId: userId, setId: setId)
            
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
        if sessionStarted, !sessionEnded, let userId = sessionUserId, let setId = sessionSetId
        {
            sessionEnded = true // Mark as ended early to prevent re-entry
            
            // Open database connection
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                loadAndPresentSummary()
                showResults = true
                return
            }
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
            {
                loadAndPresentSummary()
                showResults = true
                return
            }
            defer { sqlite3_close(_db) }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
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
                questionsCorrect: answeredQuestions.filter { $0.isCorrect }.count,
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
        var db : OpaquePointer?
        guard sqlite3_open( DatabaseManager.databaseURL.path, &db ) == SQLITE_OK
        else
        {
            showBasicSummary( )
            return
        }
        defer
        {
            if let db
            {
                sqlite3_close( db )
            }
        }
        _ = sqlite3_exec( db, "PRAGMA foreign_keys = ON;", nil, nil, nil )
        var sessionsCountBlocks : Int = 0
        var avgTimeTakenBlocks : Double = 0.0
        var statement : OpaquePointer?
        let sql = "SELECT sessions_count_blocks, avg_time_taken_blocks FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2( db, sql, -1, &statement, nil ) == SQLITE_OK
        {
            sqlite3_bind_int64( statement, 1, sqlite3_int64( userId ) )
            sqlite3_bind_int64( statement, 2, sqlite3_int64( setId ) )
            if sqlite3_step( statement ) == SQLITE_ROW
            {
                sessionsCountBlocks = Int( sqlite3_column_int64( statement, 0 ) )
                avgTimeTakenBlocks = sqlite3_column_double( statement, 1 )
            }
            sqlite3_finalize( statement )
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
            
            if let flashcardId = await findOrCreateFlashcard(question: question, database: database) {
                scheduler.updateProgress(
                    for: Int(flashcardId),
                    userId: sessionUserId!,
                    evaluation: evaluation
                )
            }
        }
    }
    
    // Helper method to end session in background
    private func endSessionInBackground() async {
        guard let userId = sessionUserId, let setId = sessionSetId else { return }
        
        GameSessionTracker.shared.endSession(
            userId: userId,
            setId: setId,
            mode: .blocks
        )
        
        await MainActor.run {
            sessionEnded = true
        }
    }
    
    // Helper method to find or create flashcard
    private func findOrCreateFlashcard(question: Flashcard, database: OpaquePointer) async -> Int64? {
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
    
    // Helper method to find existing flashcard
    private func findFlashcard(term: String, definition: String, setId: Int, database: OpaquePointer) async -> Int64? {
        var statement: OpaquePointer?
        let sql = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else { return nil }
        
        sqlite3_bind_int64(statement, 1, sqlite3_int64(setId))
        sqlite3_bind_text(statement, 2, (term as NSString).utf8String, -1, sqlLiteTransient)
        sqlite3_bind_text(statement, 3, (definition as NSString).utf8String, -1, sqlLiteTransient)
        
        var flashcardId: Int64 = 0
        if sqlite3_step(statement) == SQLITE_ROW {
            flashcardId = sqlite3_column_int64(statement, 0)
        }
        
        sqlite3_finalize(statement)
        return flashcardId == 0 ? nil : flashcardId
    }
    
    // Helper method to create new flashcard
    private func createFlashcard(term: String, definition: String, setId: Int, database: OpaquePointer) async -> Int64? {
        guard let nextId = DatabaseManager.nextAvailableId(db: database, table: "flashcards") else { return nil }
        
        var statement: OpaquePointer?
        let sql = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
        
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else { return nil }
        
        sqlite3_bind_int64(statement, 1, nextId)
        sqlite3_bind_int64(statement, 2, sqlite3_int64(setId))
        sqlite3_bind_text(statement, 3, (term as NSString).utf8String, -1, sqlLiteTransient)
        sqlite3_bind_text(statement, 4, (definition as NSString).utf8String, -1, sqlLiteTransient)
        
        let result = sqlite3_step(statement) == SQLITE_DONE
        sqlite3_finalize(statement)
        
        return result ? nextId : nil
    }

    // MARK: - UI Components
    
    // builds main game UI
    var body : some View
    {
        VStack( spacing : 18 )
        {
                HStack( spacing : 12 )
                {
                    Button(
                        action :
                        {
                            if let onBack
                            { onBack( ) }
                            else
                            { _dismiss( ) }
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
                            RoundedRectangle(
                                cornerRadius : 10,
                                style : .continuous
                            )
                                .fill( Color.clear )
                                .glassEffect( .regular, in : .rect( cornerRadius : 10 ) )
                        )
                        
                        VStack( spacing : 2 )
                        {
                            Text( "High Score" )
                                .font( .system( size : 12, weight : .medium ) )
                                .foregroundStyle( .white.opacity( 0.7 ) )
                            Text( "\( highScore )" )
                                .font( .system( size : 18, weight : .semibold ) )
                                .foregroundStyle( highScore > 0 ? AppColors.successColor : .white.opacity( 0.6 ) )
                        }
                        .padding( .vertical, 6 )
                        .padding( .horizontal, 10 )
                        .background(
                            RoundedRectangle(
                                cornerRadius : 10,
                                style : .continuous
                            )
                                .fill( Color.clear )
                                .glassEffect( .regular, in : .rect( cornerRadius : 10 ) )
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
                        RoundedRectangle( cornerRadius : 8, style : .continuous )
                            .fill( hintsRemaining == 0 ? AppColors.subtleText.opacity( 0.2 ) : AppColors.accentColor.opacity( 0.2 ) )
                    )
                    .overlay(
                        RoundedRectangle( cornerRadius : 8, style : .continuous )
                            .stroke( hintsRemaining == 0 ? AppColors.subtleText : AppColors.accentColor, lineWidth : 1 )
                    )
                    .disabled( hintsRemaining == 0 || currentHint != nil )
                    .opacity( hintsRemaining == 0 ? 0.4 : 1.0 )
                    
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
                        RoundedRectangle( cornerRadius : 8, style : .continuous )
                            .fill( AppColors.errorColor.opacity( 0.2 ) )
                    )
                    .overlay(
                        RoundedRectangle( cornerRadius : 8, style : .continuous )
                            .stroke( AppColors.errorColor, lineWidth : 1 )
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
            let allEmpty = availableBlocks.allSatisfy { $0 == nil }
            if allEmpty
            {
                let initialBlocks = generateRandomBlocksWithUniqueColors( count : 3 )
                for ( idx, block ) in initialBlocks.enumerated( )
                {
                    availableBlocks[ idx ] = block
                }
            }
        }
        .sheet( isPresented : $showResults )
        {
            resultsSheetView
        }
        .onDisappear
        {
            if sessionStarted, !sessionEnded, let userId = sessionUserId, let setId = sessionSetId
            {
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
                    print("[Blocks] Session completed on disappear: \(sessionId)")
                case .failure(let error):
                    print("[Blocks] Failed to complete session on disappear: \(error.message)")
                }
                
                GameSessionTracker.shared.endSession(
                    userId : userId,
                    setId : setId,
                    mode : .blocks
                )
                sessionEnded = true
            }
            if let db = database {
                sqlite3_close(db)
                self.database = nil
            }
        }
        .overlay(
            Group
            {
                if showAlmostModal
                {
                    almostModalView
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
                
                if showQuestionPopup
                {
                    questionPopupView
                        .scaleEffect(animationScale)
                        .opacity(animationOpacity)
                        .animation( .easeInOut( duration : 0.3 ), value : isAnimatingOut )
                        .animation( .easeOut( duration : 0.3 ), value : isAnimatingIn )
                }
            }
        )
    }

    // renders game results/summary popup
    @ViewBuilder
    private var resultsSheetView : some View
    {
        let totalBlocksPlaced = summaryData?.totalBlocksPlaced ?? blocksPlaced
        let totalLinesCleared = summaryData?.totalLinesCleared ?? linesCleared
        let finalScore = summaryData?.finalScore ?? gameState.getScore( )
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
                    RoundedRectangle( cornerRadius : 8, style : .continuous )
                        .fill( AppColors.successColor.opacity( 0.1 ) )
                )
                .overlay(
                    RoundedRectangle( cornerRadius : 8, style : .continuous )
                        .stroke( AppColors.successColor.opacity( 0.3 ), lineWidth : 1 )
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
                Text( "\(availableBlocks.compactMap { $0 }.count)" )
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
            RoundedRectangle( cornerRadius : 20, style : .continuous )
                .fill( Color.clear )
                .glassEffect( .regular, in : .rect( cornerRadius : 20 ) )
        )
        .overlay(
            RoundedRectangle( cornerRadius : 20, style : .continuous )
                .stroke( AppColors.borderColor, lineWidth : 1 )
        )
    }

    // renders question popup quiz for extra block generation
    @ViewBuilder
    private var questionPopupView : some View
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
                                "Type your answer here...",
                                text: $userAnswer
                            )
                                .textFieldStyle( .plain )
                                .font( .body )
                                .foregroundStyle( .white )
                                .padding( .horizontal, 16 )
                                .padding( .vertical, 14 )
                                .background(
                                    RoundedRectangle(
                                        cornerRadius : 14,
                                        style : .continuous
                                    )
                                        .fill( answerFieldBackgroundColor )
                                        .overlay(
                                            RoundedRectangle(
                                                cornerRadius : 14,
                                                style : .continuous
                                            )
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
                                            systemName : isCorrect
                                                ? "checkmark.circle.fill"
                                                : "xmark.circle.fill"
                                        )
                                            .font( .caption.weight( .semibold ) )
                                            .foregroundStyle(
                                                isCorrect && isAnswerAlmost
                                                    ? Color.orange
                                                    : isCorrect
                                                        ? AppColors.successColor
                                                        : AppColors.errorColor
                                            )
                                        Text(
                                            isCorrect && isAnswerAlmost
                                                ? "Close enough"
                                                : isCorrect
                                                    ? "Correct!"
                                                    : "Not quite right"
                                        )
                                            .font( .caption.weight( .medium ) )
                                            .foregroundStyle(
                                                isCorrect && isAnswerAlmost
                                                    ? Color.orange
                                                    : isCorrect
                                                        ? AppColors.successColor
                                                        : AppColors.errorColor
                                            )
                                    }
                                    .transition(
                                        .opacity.combined(
                                            with :
                                                .scale( scale : 0.9 )
                                        )
                                    )
                                    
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
                                                    Text( isVerifyingWithAI ? "Verifying..." : "Verify with AI" )
                                                        .font( .system( size : 14, weight : .medium ) )
                                                }
                                                .foregroundStyle( AppColors.accentColor )
                                                .padding( .horizontal, 16 )
                                                .padding( .vertical, 10 )
                                                .background(
                                                    RoundedRectangle( cornerRadius : 10, style : .continuous )
                                                        .fill( Color.clear )
                                                        .glassEffect( .regular, in : .rect( cornerRadius : 10 ) )
                                                )
                                                .overlay(
                                                    RoundedRectangle( cornerRadius : 10, style : .continuous )
                                                        .stroke( AppColors.accentColor.opacity( 0.4 ), lineWidth : 1 )
                                                )
                                            }
                                            .buttonStyle( .plain )
                                            .disabled( isVerifyingWithAI )
                                            
                                            // show download progress when downloading
                                            if isDownloadingAI && aiDownloadProgress < 1.0
                                            {
                                                VStack( spacing : 8 )
                                                {
                                                    HStack
                                                    {
                                                        Text( "Downloading AI model..." )
                                                            .font( .system( size : 12, weight : .medium ) )
                                                            .foregroundStyle( AppColors.secondaryText )
                                                        Spacer( )
                                                        Text( "\(Int( aiDownloadProgress * 100 ))%" )
                                                            .font( .system( size : 12, weight : .semibold ) )
                                                            .foregroundStyle( AppColors.accentColor )
                                                    }
                                                    
                                                    GeometryReader
                                                    {
                                                        geometry in
                                                        ZStack( alignment : .leading )
                                                        {
                                                            RoundedRectangle( cornerRadius : 4, style : .continuous )
                                                                .fill( Color.clear )
                                                                .glassEffect( .regular, in : .rect( cornerRadius : 4 ) )
                                                                .overlay(
                                                                    RoundedRectangle( cornerRadius : 4, style : .continuous )
                                                                        .stroke( AppColors.borderColor, lineWidth : 1 )
                                                                )
                                                            
                                                            RoundedRectangle( cornerRadius : 4, style : .continuous )
                                                                .fill( AppColors.accentColor )
                                                                .frame( width : geometry.size.width * aiDownloadProgress )
                                                        }
                                                    }
                                                    .frame( height : 6 )
                                                    .animation( .easeInOut( duration : 0.2 ), value : aiDownloadProgress )
                                                }
                                                .padding( .horizontal, 4 )
                                                .transition( .opacity.combined( with : .scale( scale : 0.9 ) ) )
                                            }
                                        }
                                        
                                        // show AI verification result if available
                                        if let aiResult = aiVerificationResult
                                        {
                                            HStack
                                            {
                                                Image( systemName : aiResult.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill" )
                                                    .foregroundStyle( aiResult.isCorrect ? AppColors.successColor : AppColors.errorColor )
                                                VStack( alignment : .leading, spacing : 4 )
                                                {
                                                    Text( aiResult.isCorrect ? "AI Verification: Correct" : "AI Verification: Incorrect" )
                                                        .font( .system( size : 14, weight : .semibold ) )
                                                        .foregroundStyle( aiResult.isCorrect ? AppColors.successColor : AppColors.errorColor )
                                                    Text( aiResult.explanation )
                                                        .font( .system( size : 12 ) )
                                                        .foregroundStyle( AppColors.secondaryText )
                                                }
                                                Spacer( )
                                            }
                                            .padding( .horizontal, 12 )
                                            .padding( .vertical, 8 )
                                            .background(
                                                RoundedRectangle( cornerRadius : 8, style : .continuous )
                                                    .fill( aiResult.isCorrect ? AppColors.successColor.opacity( 0.1 ) : AppColors.errorColor.opacity( 0.1 ) )
                                            )
                                            .transition( .opacity.combined( with : .scale( scale : 0.9 ) ) )
                                        }
                                    }
                                }
                            }
                        }
                        VStack( spacing : 12 )
                        {
                            Button(
                                action :
                                {
                                    if isAnswerCorrect == nil
                                        && !isWaitingForDelay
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
                                    RoundedRectangle(
                                        cornerRadius : 14,
                                        style : .continuous
                                    )
                                        .fill( submitButtonBackgroundColor )
                                )
                            }
                            .buttonStyle( .plain )
                            .disabled(
                                isAnswerCorrect != nil
                                || isWaitingForDelay
                            )
                            .opacity(
                                isAnswerCorrect == nil
                                    || isWaitingForDelay
                                    ? 1.0 : 0.6
                            )
                            .animation(
                                .easeInOut( duration : 0.2 ),
                                value : isAnswerCorrect
                            )
                            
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
                                        Text( "Next Question" )
                                            .font( .body.weight( .semibold ) )
                                        Image( systemName : "chevron.right" )
                                            .font( .system( size : 16, weight : .semibold ) )
                                    }
                                    .foregroundStyle( AppColors.primaryText )
                                    .frame( maxWidth : .infinity )
                                    .padding( .vertical, 14 )
                                    .background(
                                        RoundedRectangle(
                                            cornerRadius : 14,
                                            style : .continuous
                                        )
                                            .fill( AppColors.buttonBackground )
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
                        }
                    }
                    .padding( .horizontal, 24 )
                    .padding( .bottom, 24 )
                }
            }
            .background(
                RoundedRectangle(
                    cornerRadius : 24,
                    style : .continuous
                )
                    .fill( Color.clear )
                    .glassEffect( .regular, in : .rect( cornerRadius : 24 ) )
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius : 24,
                    style : .continuous
                )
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
        .animation(
            .spring(
                response : 0.4,
                dampingFraction : 0.8
            ),
            value : showQuestionPopup
        )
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
        
        return isCorrect ? AppColors.successBackground : AppColors.errorBackground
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
        
        return isCorrect ? AppColors.successColor : AppColors.errorColor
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
        
        return isCorrect ? AppColors.successBorder : AppColors.errorBorder
    }

    // decides popup button label
    private var submitButtonText : String
    {
        return "Submit Answer"
    }

    // decides popup button icon
    private var submitButtonIcon : String
    {
        if isWaitingForDelay {
            return isAnswerCorrect == true ? "checkmark.circle.fill" : "paperplane.fill"
        }
        
        guard let isCorrect = isAnswerCorrect else {
            return "paperplane.fill"
        }
        
        return isCorrect ? "checkmark.circle.fill" : "paperplane.fill"
    }
    
    // MARK: - Almost Modal View
    
    /// Blocking modal for "Almost" decision (user must Accept or Reject)
    @ViewBuilder private var almostModalView: some View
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
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.orange.opacity(0.15))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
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
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(AppColors.successBackground)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(AppColors.successColor.opacity(0.3), lineWidth: 1)
                                    )
                            }
                        }
                        
                        // Show similarity score
                        if let result = matchResult
                        {
                            VStack(spacing: 8) {
                                // User-friendly similarity display
                                let similarityPercent = Int(result.score * 100)
                                let thresholdCrossed = result.score >= 0.72 ? "Correct" : result.score >= 0.62 ? "Almost" : "Incorrect"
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
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppColors.successColor)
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
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppColors.errorColor)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 440)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
    }

}
