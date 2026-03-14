import SwiftUI
import Foundation
import SQLite


// MARK: - SwiftUI Views


// main tictactoe game view
struct TicTacToeView: SwiftUI.View //OBJECTIVE GM-5.3
{
    let set: FlashcardSet
    let gameMode: TicTacToeGameMode
    let onBack: () -> Void
    @State private var _gameEngine: TicTacToeGameEngine
    @State private var _showGameOverAlert = false
    @State private var _gameResetTrigger = 0

    // Question popup state
    @State private var _showQuestionPopup = false
    @State private var _currentQuestion: Flashcard?
    @State private var _userAnswer = ""
    @State private var _isAnswerCorrect: Bool?
    @State private var _isAnswerAlmost = false
    @State private var _isWaitingForDelay = false
    @State private var _isAnimatingOut = false
    @State private var _isAnimatingIn = false
    @State private var _pendingMove: TicTacToePosition?

    // Smart Answer Matching state
    @State private var _currentFlashcardId: Int?
    @State private var _matchResult: EvaluationResult?
    @State private var _showAlmostModal = false
    @State private var _almostModalProcessed = false
    @State private var _showDebugScores = false

    // Database and session tracking state
    @State private var _sessionStarted = false
    @State private var _sessionUserId: Int? = nil
    @State private var _sessionSetId: Int? = nil
    @State private var _sessionEnded = false
    @State private var _gameStartTime: Date = Date()


    // Flashcard progress tracking
    private let _scheduler = SM2Scheduler()
    // SQLite.swift: Changed from OpaquePointer? to Connection?
    @State private var _database: Connection?

    // Advanced AI and adaptive learning state
    @State private var _aiEngine = TTTAIEngine()
    @State private var _questionSelector = TTTQuestionSelector()
    @State private var _userTheta: Double = 0.0
    @State private var _sm2Snapshots: [Int: SM2Snapshot] = [:]
    @State private var _flashcardIdMapping: [String: Int] = [:]
    @State private var _allQuestionCards: [Flashcard] = []
    @State private var _prioritisedQuestionCards: [Flashcard] = []
    @State private var _prioritisedQuestionIndex: Int = 0
    @State private var _recentQuestionFlashcardIds: [Int] = []
    @State private var _currentAIConfig: TTTAIConfig = TTTAIConfig(depth: 4, tau: 0.5)


    // Game tracking for persistence
    @State private var _currentSessionId: Int64? = nil
    @State private var _gameStats = TTTGameStats()
    @State private var _gameMoves: [TTTMove] = []
    @State private var _currentMoveStartTime: Date? = nil
    @State private var _wasRemediationRequired = false

    // Error handling
    @State private var _showSaveError = false
    @State private var _saveErrorMessage = ""
    @State private var _lastCommitStatus = "pending"

    // AI Verification functionality
    @State private var _aiVerificationResult: AIVerificationResult?
    @State private var _isVerifyingWithAI: Bool = false
    @State private var _aiDownloadProgress: Double = 0.0
    @State private var _isDownloadingAI: Bool = false

    init(set: FlashcardSet, gameMode: TicTacToeGameMode, onBack: @escaping () -> Void) {
        self.set = set
        self.gameMode = gameMode
        self.onBack = onBack
        _gameEngine = TicTacToeGameEngine(gameMode: gameMode)
    }


    var body: some SwiftUI.View
    {
        ZStack
        {
            VStack(spacing: 18)
            {
                // Top bar with back button and set name
                topBar

                Spacer(minLength: 8)

                gameBoardView
                gameStatusView

                Spacer(minLength: 8)
            }
            .padding(20)

            // Question popup overlay
            Group {
                if _showAlmostModal {
                    almostModalView
                        .transition(.asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity), removal: .scale(scale: 0.95).combined(with: .opacity)))
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: _showAlmostModal)
                }

                if _showQuestionPopup && !_showAlmostModal {
                    questionPopupView
                        .transition(.asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity), removal: .scale(scale: 0.95).combined(with: .opacity)))
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: _showQuestionPopup)
                }
            }
        }
        .onChange(of: _gameEngine.gameState)
        { _, newState in
            if newState != .playing
            {
                finishGame()
                _showGameOverAlert = true
            }
        }
        .alert("Game Over", isPresented: $_showGameOverAlert)
        {
            Button("New Game")
            {
                _gameEngine.resetGame()
                _gameResetTrigger += 1
                _prioritisedQuestionIndex = 0
                _recentQuestionFlashcardIds.removeAll()

                // Reset game tracking state
                _gameStats = TTTGameStats()
                _gameMoves.removeAll()
                _lastCommitStatus = "pending"
                _showSaveError = false

                // Clear AI transposition cache for new game
                _aiEngine.clearCache()
            }
            Button("Exit", role: .cancel)
            {
                onBack()
            }
        } message:
        {
            Text(gameOverMessage)
        }
        .onAppear
        {
            setupDatabaseAndSession()
        }
        .onDisappear
        {
            cleanupTicTacToeSession(database: _database, userId: _sessionUserId, setId: _sessionSetId, sessionStarted: _sessionStarted, sessionEnded: _sessionEnded)

            if _sessionStarted, !_sessionEnded
            {
                _sessionEnded = true
            }

            // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
            self._database = nil
        }
    }

    // MARK: - View Components


    // MARK: - Top Bar
    private var topBar: some SwiftUI.View
    {
        HStack(spacing: 12)
        {
            Button(action: { onBack() })
            {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)

            Text("Tic Tac Toe")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)

            Spacer()
        }
    }

    private var gameBoardView: some SwiftUI.View
    {
        VStack(spacing: 4)
        {
            ForEach(0..<3, id: \.self)
            { row in
                HStack(spacing: 4)
                {
                    ForEach(0..<3, id: \.self)
                    { column in
                        TicTacToeCellView(cellState: _gameEngine.board[row][column], position: TicTacToePosition(row, column),
                                          isWinningCell: isWinningCell(row: row, column: column), winningPlayer: getWinningPlayer(),
                                          onTap: { position in handleCellTap(at: position) })
                    }
                }
            }
        }
        .id(_gameResetTrigger)
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColours.ticTacToeBoardBackground)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
        )
    }


    private var gameStatusView: some SwiftUI.View
    {
        VStack(spacing: 12)
        {
            HStack(spacing: 20)
            {
                playerIndicatorView(player: .x, isActive: _gameEngine.currentPlayer == .x && !_gameEngine.isGameOver)

                Text("VS")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColours.tertiaryText)

                playerIndicatorView(player: .o, isActive: _gameEngine.currentPlayer == .o && !_gameEngine.isGameOver)
            }

            Text(gameStatusText)
                .font(.headline)
                .foregroundStyle(AppColours.primaryText)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Helper Views

    private func playerIndicatorView(player: TicTacToePlayer, isActive: Bool) -> some SwiftUI.View
    {
        VStack(spacing: 8)
        {
            Text(player.rawValue)
                .font(.title.weight(.bold))
                .foregroundStyle(player.color)
                .frame(width: 50, height: 50)
                .background(Circle() .fill(isActive ? player.indicatorColor : AppColours.clear) .overlay( Circle() .stroke( isActive ? player.color : AppColours.borderColor, lineWidth: isActive ? 2 : 1)
                        )
                )

            Text("Player \(player.rawValue)")
                .font(.caption)
                .foregroundStyle(AppColours.secondaryText)
        }
    }

    // MARK: - Helper Methods

    private func isWinningCell(row: Int, column: Int) -> Bool
    {
        return ticTacToeIsWinningCell(gameState: _gameEngine.gameState, row: row, column: column)
    }

    private func getWinningPlayer() -> TicTacToePlayer?
    {
        return ticTacToeWinningPlayer(gameState: _gameEngine.gameState)
    }

    private var gameStatusText: String
    {
        return ticTacToeGameStatusText(gameState: _gameEngine.gameState, gameMode: gameMode, currentPlayer: _gameEngine.currentPlayer)
    }

    private var gameOverMessage: String
    {
        return ticTacToeGameOverMessage(gameState: _gameEngine.gameState, gameMode: gameMode)
    }

    // MARK: - Question Popup Functions

    private func handleCellTap(at position: TicTacToePosition)
    {
        // Only allow moves if game is still playing and cell is empty

        // In AI mode, only allow player (X) to make moves
        if gameMode == .playerVsComputer && _gameEngine.currentPlayer == .o {return}

        // Store the pending move and show question popup
        _pendingMove = position
        displayQuestionPopup()
    }

    // Show the question popup with adaptive question selection
    private func displayQuestionPopup()
    {
        guard _pendingMove != nil
        else
        {
            return
        }

        // pulls next question from precomputed priority list
        let _excludedFlashcardIds = Set(_recentQuestionFlashcardIds)
        guard let _selectedFlashcard = nextPrioritisedQuestion(excluding: _excludedFlashcardIds)
        else
        {
            return
        }

        _currentQuestion = _selectedFlashcard
        _userAnswer = ""
        _isAnswerCorrect = nil
        _isAnswerAlmost = false
        _isWaitingForDelay = false
        _isAnimatingOut = false
        _isAnimatingIn = false
        withAnimation(.spring(response: 0.35, dampingFraction: 0.86))
        {
            _showQuestionPopup = true
        }
        _currentMoveStartTime = Date()
        _wasRemediationRequired = isRemediationQuestion(_selectedFlashcard)
        rememberQuestionFlashcard(_selectedFlashcard)

        // Start entrance animation
        withAnimation(.easeOut(duration: 0.3))
        {
            _isAnimatingIn = true
        }
    }

    // gets mapped id for a selected question
    private func questionFlashcardId(for flashcard: Flashcard) -> Int?
    {
        return _questionSelector.getFlashcardId(flashcard: flashcard, mapping: _flashcardIdMapping)
    }

    // converts snapshots for shared priority ordering
    private func adaptiveSm2DataForPriorityList() -> [Int: AdaptiveCardSelector.SM2FlashcardData]
    {
        var _adaptiveSm2Data: [Int: AdaptiveCardSelector.SM2FlashcardData] = [:]

        for (_flashcardId, _snapshot) in _sm2Snapshots
        {
            let _adaptiveData = AdaptiveCardSelector.SM2FlashcardData(nextDueAt: _snapshot.nextDueAt, intervalDays: Double(_snapshot.intervalDays), easeFactor: _snapshot.easeFactor, streak: 0, avgDifficulty: _snapshot.avgDifficulty)
            _adaptiveSm2Data[_flashcardId] = _adaptiveData
        }

        return _adaptiveSm2Data
    }

    // builds one priority list for the session
    private func buildPrioritisedQuestionList()
    {
        if _allQuestionCards.isEmpty
        {
            _allQuestionCards = loadTicTacToeCardsFromSet(setName: set.name)
        }
        if _allQuestionCards.isEmpty
        {
            _prioritisedQuestionCards = []
            _prioritisedQuestionIndex = 0
            return
        }

        var _orderedCards = _allQuestionCards
        if !_sm2Snapshots.isEmpty, !_flashcardIdMapping.isEmpty
        {
            let _adaptiveSm2Data = adaptiveSm2DataForPriorityList()
            let _adaptiveCards = AdaptiveCardSelector.orderCards(flashcards: _allQuestionCards, flashcardIdMapping: _flashcardIdMapping, flashcardSM2Progress: _adaptiveSm2Data, targetDifficulty: 0.7)
            if !_adaptiveCards.isEmpty
            {
                _orderedCards = _adaptiveCards
            }
        }

        _prioritisedQuestionCards = _orderedCards
        _prioritisedQuestionIndex = 0
    }

    // reads next question from priority list without re-ranking
    private func nextPrioritisedQuestion(excluding excludedFlashcardIds: Set<Int> = []) -> Flashcard?
    {
        if _prioritisedQuestionCards.isEmpty
        {
            buildPrioritisedQuestionList()
        }
        if _prioritisedQuestionCards.isEmpty
        {
            return nil
        }

        let _count = _prioritisedQuestionCards.count
        var _attempt = 0
        while _attempt < _count
        {
            let _index = _prioritisedQuestionIndex % _count
            let _question = _prioritisedQuestionCards[_index]
            _prioritisedQuestionIndex += 1
            _attempt += 1

            if excludedFlashcardIds.isEmpty
            {
                return _question
            }

            if let _questionId = questionFlashcardId(for: _question)
            {
                if excludedFlashcardIds.contains(_questionId)
                {
                    continue
                }
            }
            return _question
        }

        return _prioritisedQuestionCards[0]
    }

    // checks if selected card should count as remediation
    private func isRemediationQuestion(_ flashcard: Flashcard) -> Bool
    {
        guard let _flashcardId = questionFlashcardId(for: flashcard), let _snapshot = _sm2Snapshots[_flashcardId]
        else
        {
            return false
        }

        if _snapshot.correctRate < 0.6
        {
            return true
        }
        if _snapshot.isDue
        {
            return true
        }
        if _snapshot.easeFactor < 2.0
        {
            return true
        }
        return false
    }

    // keeps short history to stop immediate repeats
    private func rememberQuestionFlashcard(_ flashcard: Flashcard)
    {
        guard let _flashcardId = questionFlashcardId(for: flashcard)
        else
        {
            return
        }

        _recentQuestionFlashcardIds.append(_flashcardId)
        if _recentQuestionFlashcardIds.count > 3
        {
            _recentQuestionFlashcardIds.removeFirst()
        }
    }

    // Check if user's answer is correct using ManualEvaluator
    private func checkAnswer()
    {
        guard let _question = _currentQuestion
        else
        {
            return
        }
        guard let _position = _pendingMove
        else
        {
            return
        }

        // Calculate response time
        let _responseTime = _currentMoveStartTime.map { Date().timeIntervalSince($0) } ?? 0.0

        evaluateTicTacToeAnswer(userAnswer: _userAnswer, question: _question, position: _position, board: _gameEngine.board, currentPlayer: _gameEngine.currentPlayer,
                                questionSelector: _questionSelector, flashcardIdMapping: _flashcardIdMapping, flashcardSM2Progress: _sm2Snapshots, userTheta: _userTheta,
                                wasRemediationRequired: _wasRemediationRequired, responseTime: _responseTime, gameMode: gameMode) { result, move, shouldTrackQuestion in
            self._matchResult = result

            // Handle different evaluation results
            switch result.decision
            {
            case .correct:
                self._isAnswerCorrect = true

                if shouldTrackQuestion, let move = move
                {
                    self._gameMoves.append(move)
                    self._gameStats.recordMove(isCorrect: true, responseTime: _responseTime, wasRemediation: self._wasRemediationRequired)
                }

                self.proceedWithCorrectAnswer()

            case .almost:
                // Show blocking modal for user to Accept/Reject
                self._isAnswerCorrect = nil
                self._almostModalProcessed = false
                self._showAlmostModal = true
                return

            case .incorrect:
                self._isAnswerCorrect = false
                // Reset AI verification when answer is marked incorrect
                self._aiVerificationResult = nil

                if shouldTrackQuestion, let move = move
                {
                    self._gameMoves.append(move)
                    self._gameStats.recordMove(isCorrect: false, responseTime: _responseTime, wasRemediation: self._wasRemediationRequired)
                }

                self.proceedWithIncorrectAnswer()
            }
        }
    }

    // MARK: - AI Verification

    // verify answer with AI
    private func verifyWithAI()
    {
        print("[TicTacToe] Verify with AI: Starting verification")

        guard let _question = _currentQuestion
        else
        {
            return
        }
        if !(_isAnswerCorrect == false) {return}

        _isVerifyingWithAI = true

        // start observing download progress
        startObservingDownloadProgress()

        // perform verification on background thread using MLX Swift
        Task
        {
            // use the correct answer
            let _storedAnswer = _question.plainDefinition

            // use MLX Swift for verification
            let _result = await AIEvaluator.shared.verify(userAnswer: _userAnswer, storedAnswers: [_storedAnswer])

            print("[TicTacToe] Verify with AI: Result - \(_result.isCorrect ? "Correct" : "Incorrect") (confidence: \(String(format: "%.2f", _result.confidence)))")

            await MainActor.run
            {
                self._aiVerificationResult = _result
                self._isVerifyingWithAI = false
                self._isDownloadingAI = false
                self._aiDownloadProgress = 1.0

                // if AI says it's correct, update the answer correctness
                if _result.isCorrect
                {
                    self._isAnswerCorrect = true
                    // proceed with correct answer flow
                    self.proceedWithCorrectAnswer()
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
            self._aiDownloadProgress = _evaluator.downloadProgress
            self._isDownloadingAI = _evaluator.isDownloading

            // only observe if actually downloading
            if !_evaluator.isDownloading && _evaluator.downloadProgress >= 1.0 {return}

            while _isVerifyingWithAI
            {
                // update progress from evaluator
                self._aiDownloadProgress = _evaluator.downloadProgress
                self._isDownloadingAI = _evaluator.isDownloading

                // check every 50ms for progress updates
                do {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch {
                }
                // stop observing when done
                if !_isVerifyingWithAI || (!_evaluator.isDownloading && _evaluator.downloadProgress >= 1.0)
                {
                    // final update
                    self._aiDownloadProgress = _evaluator.downloadProgress
                    self._isDownloadingAI = _evaluator.isDownloading
                    break
                }
            }
        }
    }


    // Show a new question (for wrong answers)
    private func showNewQuestion()
    {
        var _excludedFlashcardIds = Set(_recentQuestionFlashcardIds)
        if let _currentQuestion = _currentQuestion, let _currentQuestionId = questionFlashcardId(for: _currentQuestion)
        {
            _excludedFlashcardIds.insert(_currentQuestionId)
        }
        guard let _question = nextPrioritisedQuestion(excluding: _excludedFlashcardIds)
        else
        {
            // No more questions available, close popup
            _showQuestionPopup = false
            _pendingMove = nil
            return
        }
        _currentQuestion = _question
        _userAnswer = ""
        _isAnswerCorrect = nil
        _isAnswerAlmost = false
        _isAnimatingIn = false
        _currentMoveStartTime = Date()
        _wasRemediationRequired = isRemediationQuestion(_question)
        rememberQuestionFlashcard(_question)

        // Start entrance animation for new question
        withAnimation(.easeOut(duration: 0.3)) {
            _isAnimatingIn = true
        }
    }

    // MARK: - Database Integration

    // Setup database and session tracking
    private func setupDatabaseAndSession()
    {
        setupTicTacToeDatabaseAndSession(setName: set.name) { database, userId, setId, theta, snapshots, mapping, config in
            self._database = database
            self._sessionUserId = userId
            self._sessionSetId = setId
            self._userTheta = theta
            self._sm2Snapshots = snapshots
            self._flashcardIdMapping = mapping
            self._currentAIConfig = config
            self._allQuestionCards = loadTicTacToeCardsFromSet(setName: set.name)
            self.buildPrioritisedQuestionList()
            self._recentQuestionFlashcardIds.removeAll()

            // Clear AI transposition cache for the first game
            self._aiEngine.clearCache()

            // Start legacy session tracking
            if let userId = userId, let setId = setId
            {
                GameSessionTracker.shared.startSession(userId: userId, setId: setId, mode: GameMode.ticTacToe)
                self._sessionStarted = true
                self._gameStartTime = Date()
            }
        }
    }

    // Finish the game and update database
    private func finishGame()
    {
        finishTicTacToeGame(gameState: _gameEngine.gameState, gameStats: _gameStats, gameMoves: _gameMoves, aiConfig: _currentAIConfig, userId: _sessionUserId,
                            setId: _sessionSetId, sessionStarted: _sessionStarted, sessionEnded: _sessionEnded) { status, errorMessage in
            self._lastCommitStatus = status ?? "pending"
            if let errorMessage = errorMessage
            {
                self._showSaveError = true
                self._saveErrorMessage = errorMessage
            }
            if status == "success"
            {
                self._sessionEnded = true
            }
        }
    }

    // MARK: - Almost Dialogue Handlers


    /// Proceed with correct answer animation and game logic
    private func proceedWithCorrectAnswer() {
        // Play correct answer sound
        Sound.correctAnswerTicTacToe()

        // Correct answer - wait 0.5 seconds then animate out and make the move
        _isWaitingForDelay = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            // Start exit animation
            withAnimation(.easeInOut(duration: 0.3)) {
                _isAnimatingOut = true
            }

            // Close popup and make the move after animation completes
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self._showQuestionPopup = false
                self._isAnimatingOut = false

                // Make the pending move
                if let _movePos = self._pendingMove
                {
                    _ = self._gameEngine.makeMove(at: _movePos)
                    self._pendingMove = nil

                    // If it's now the AI's turn, make the AI move immediately
                    if self.gameMode == .playerVsComputer && self._gameEngine.currentPlayer == .o && self._gameEngine.gameState == .playing
                    {
                        self._gameEngine.makeAIMove(gameMode: self.gameMode, aiEngine: self._aiEngine, depth: self._currentAIConfig.depth, tau: self._currentAIConfig.tau)
                    }
                }


                self._isWaitingForDelay = false
            }
        }
    }


    /// Proceed with incorrect answer flow
    private func proceedWithIncorrectAnswer() {
         // Wrong answer - show feedback and wait for user to click "Next question". don't automatically proceed to next question.
        _isWaitingForDelay = false
    }


    // MARK: - Almost Dialogue Handlers

    /// Handle user accepting "Almost" answer
    private func acceptAlmostAnswer() {
        guard let _question = _currentQuestion
        else
        {
            return
        }
        guard let _position = _pendingMove
        else
        {
            return
        }
        if !(_almostModalProcessed == false) {return}

        _isAnswerCorrect = true
        _isAnswerAlmost = true
        _almostModalProcessed = true
        _showAlmostModal = false

        // Calculate response time
        let _responseTime = _currentMoveStartTime.map { Date().timeIntervalSince($0) } ?? 0.0

        let (_move, _shouldTrack) = createTTTMoveForAlmostAnswer(question: _question, position: _position, board: _gameEngine.board, currentPlayer: _gameEngine.currentPlayer,
                                                                 questionSelector: _questionSelector, flashcardIdMapping: _flashcardIdMapping, flashcardSM2Progress: _sm2Snapshots,
                                                                 userTheta: _userTheta, wasRemediationRequired: _wasRemediationRequired, responseTime: _responseTime, gameMode: gameMode,
                                                                 isAccepted: true)

        if _shouldTrack, let _move = _move
        {
            _gameMoves.append(_move)
            _gameStats.recordMove(isCorrect: true, responseTime: _responseTime, wasRemediation: _wasRemediationRequired)
        }

        proceedWithCorrectAnswer()
    }

    /// Handle user rejecting "Almost" answer
    private func rejectAlmostAnswer()
    {
        guard let _question = _currentQuestion
        else
        {
            return
        }
        guard let _position = _pendingMove
        else
        {
            return
        }
        if !(_almostModalProcessed == false) {return}

        _isAnswerCorrect = false
        _isAnswerAlmost = false
        _almostModalProcessed = true
        _showAlmostModal = false

        // Calculate response time
        let _responseTime = _currentMoveStartTime.map { Date().timeIntervalSince($0) } ?? 0.0

        let (_move, _shouldTrack) = createTTTMoveForAlmostAnswer(question: _question, position: _position, board: _gameEngine.board, currentPlayer: _gameEngine.currentPlayer,
                                                                 questionSelector: _questionSelector, flashcardIdMapping: _flashcardIdMapping, flashcardSM2Progress: _sm2Snapshots,
                                                                 userTheta: _userTheta, wasRemediationRequired: _wasRemediationRequired, responseTime: _responseTime, gameMode: gameMode,
                                                                 isAccepted: false)

        if _shouldTrack, let _move = _move
        {
            _gameMoves.append(_move)
            _gameStats.recordMove(isCorrect: false, responseTime: _responseTime, wasRemediation: _wasRemediationRequired)
        }


        proceedWithIncorrectAnswer()
    }

    // MARK: - Question Popup UI

    private var questionPopupView: some SwiftUI.View
    {
        ZStack
        {
            // Popup content
            VStack(spacing: 0)
            {
                if let question = _currentQuestion
                {
                    // Header section
                    VStack(spacing: 12)
                    {
                        Text("What is the definition of:")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColours.tertiaryText)

                        // Display media if available
                        if let termMediaPath = question.termMediaPath, !termMediaPath.isEmpty
                        {
                            let _ = print("[TicTacToe] Rendering MediaDisplayView for question, path: \(termMediaPath)")
                            MediaDisplayView(mediaPath: termMediaPath, context: .term)
                                .padding(.horizontal, 16)
                        }
                        else
                        {
                            let _ = print("[TicTacToe] No media to display for question. termMediaPath: \(question.termMediaPath ?? "nil")")
                        }


                        Text(question.formattedTerm)
                            .multilineTextAlignment(.center)
                            .lineLimit(4)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 16)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 24)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)

                    // Content section
                    VStack(spacing: 20)
                    {
                        // Answer input field
                        VStack(spacing: 8)
                        {
                            TextField("Type the term", text: $_userAnswer)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .foregroundStyle(AppColours.primaryText)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                        .fill(answerFieldBackgroundColor)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                                .stroke(answerFieldBorderColor, lineWidth: 1.5)
                                        )
                                )
                                .disabled(_isAnswerCorrect != nil || _isWaitingForDelay)
                                .onSubmit {
                                    if _isAnswerCorrect == nil && !_isWaitingForDelay {
                                        checkAnswer()
                                    }
                                }
                                .animation(.easeInOut(duration: 0.2), value: _isAnswerCorrect)

                            // Feedback message
                            if let isCorrect = _isAnswerCorrect
                            {
                                VStack(spacing: 12)
                                {
                                    HStack(spacing: 6)
                                    {
                                        Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(
                                                isCorrect && _isAnswerAlmost
                                                    ? Color.orange
                                                    : isCorrect
                                                        ? AppColours.successColor
                                                        : AppColours.errorColor
                                            )

                                        Text(
                                            isCorrect && _isAnswerAlmost
                                                ? "Close enough"
                                                : isCorrect
                                                    ? "Correct!"
                                                    : "Not quite right"
                                        )
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(
                                                isCorrect && _isAnswerAlmost
                                                    ? Color.orange
                                                    : isCorrect
                                                        ? AppColours.successColor
                                                        : AppColours.errorColor
                                            )
                                    }
                                    .transition(.opacity.combined(with: .scale(scale: 0.9)))

                                    // show "Verify with AI" button only when answer is incorrect
                                    if !isCorrect
                                    {
                                        VStack(spacing: 12)
                                        {
                                            Button(action: {
                                                verifyWithAI()
                                            })
                                            {
                                                HStack
                                                {
                                                    if _isVerifyingWithAI
                                                    {
                                                        ProgressView()
                                                            .scaleEffect(0.8)
                                                            .progressViewStyle(CircularProgressViewStyle(tint: AppColours.accentColor))
                                                    }
                                                    else
                                                    {
                                                        Image(systemName: "sparkles")
                                                    }
                                                    Text(_isVerifyingWithAI ? "Verifying..." : "Verify with AI")
                                                        .font(.system(size: 14, weight: .medium))
                                                }
                                                .foregroundStyle(AppColours.accentColor)
                                                .padding(.horizontal, 16)
                                                .padding(.vertical, 10)
                                                .background(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                        .fill(Color.clear)
                                                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                                                )
                                                .overlay(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                        .stroke(AppColours.accentColor.opacity(0.4), lineWidth: 1)
                                                )
                                            }
                                            .buttonStyle(.plain)
                                            .disabled(_isVerifyingWithAI)

                                            // show download progress only when actually downloading
                                            if _isDownloadingAI && _aiDownloadProgress < 1.0
                                            {
                                                VStack(spacing: 12)
                                                {
                                                    ProgressView(value: _aiDownloadProgress)
                                                        .progressViewStyle(.linear)
                                                        .tint(AppColours.accentColor)

                                                    HStack
                                                    {
                                                        Text("Downloading AI model")
                                                            .font(.subheadline)
                                                            .foregroundStyle(AppColours.secondaryText)
                                                        Spacer()
                                                        Text("\(Int(_aiDownloadProgress * 100))%")
                                                            .font(.subheadline.monospacedDigit())
                                                            .foregroundStyle(AppColours.textOpacity80)
                                                    }
                                                }
                                                .padding(.horizontal, 4)
                                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                                            }
                                        }

                                        // show AI verification result if available
                                        if let aiResult = _aiVerificationResult
                                        {
                                            HStack
                                            {
                                                Image(systemName: aiResult.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                                                    .foregroundStyle(aiResult.isCorrect ? AppColours.successColor : AppColours.errorColor)
                                                VStack(alignment: .leading, spacing: 4)
                                                {
                                                    Text(aiResult.isCorrect ? "AI Verification: Correct" : "AI Verification: Incorrect")
                                                        .font(.system(size: 14, weight: .semibold))
                                                        .foregroundStyle(aiResult.isCorrect ? AppColours.successColor : AppColours.errorColor)
                                                    Text(aiResult.explanation)
                                                        .font(.system(size: 12))
                                                        .foregroundStyle(AppColours.secondaryText)
                                                }
                                                Spacer()
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(
                                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                    .fill(aiResult.isCorrect ? AppColours.successColor.opacity(0.1) : AppColours.errorColor.opacity(0.1))
                                            )
                                            .transition(.opacity.combined(with: .scale(scale: 0.9)))
                                        }
                                    }
                                }
                            }
                        }

                        // Action buttons
                        VStack(spacing: 12)
                        {
                            // Primary action button
                            Button(action: {
                                if _isAnswerCorrect == nil && !_isWaitingForDelay {
                                    checkAnswer()
                                }
                                else if _isAnswerCorrect == false {
                                    // user clicked "Next question" after incorrect answer
                                    showNewQuestion()
                                }
                            })
                            {
                                HStack(spacing: 8)
                                {
                                    Image(systemName: submitButtonIcon)
                                        .font(.system(size: 16, weight: .semibold))

                                    Text(submitButtonText)
                                        .font(.body.weight(.semibold))
                                }
                                .foregroundStyle(AppColours.primaryText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(submitButtonBackgroundColor)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(_isWaitingForDelay || (_isAnswerCorrect == true))
                            .opacity(_isWaitingForDelay || _isAnswerCorrect == true ? 0.6 : 1.0)
                            .animation(.easeInOut(duration: 0.2), value: _isAnswerCorrect)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(AppColours.popupBackground)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .stroke(AppColours.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 420)
            .shadow(color: AppColours.shadowColor, radius: 20, x: 0, y: 10)
        }
    }


    // Helper computed properties for the popup
    private var answerFieldBackgroundColor: Color
    {
        if let isCorrect = _isAnswerCorrect
        {
            if isCorrect && _isAnswerAlmost {return Color.orange.opacity(0.15)}
            return isCorrect ? AppColours.successBackground : AppColours.errorBackground
        }
        return AppColours.inputBackground
    }

    private var answerFieldBorderColor: Color
    {
        if let isCorrect = _isAnswerCorrect
        {
            if isCorrect && _isAnswerAlmost {return Color.orange}
            return isCorrect ? AppColours.successColor : AppColours.errorColor
        }
        return AppColours.subtleText
    }

    private var submitButtonBackgroundColor: Color
    {
        if let isCorrect = _isAnswerCorrect
        {
            if isCorrect && _isAnswerAlmost {return Color.orange.opacity(0.8)}
            return isCorrect ? AppColours.successBorder : AppColours.errorBorder
        }
        return AppColours.buttonBackground
    }

    private var submitButtonText: String
    {
        if _isWaitingForDelay {return "Submit Answer"}
        else if let isCorrect = _isAnswerCorrect
        {
            if isCorrect && _isAnswerAlmost {return "Close enough!"}
            return isCorrect ? "Correct!" : "Next question"
        }
        return "Submit Answer"
    }


    private var submitButtonIcon: String
    {
        if _isWaitingForDelay
        {
            if _isAnswerCorrect == true {
                return "checkmark.circle.fill"
            } else {
                return "arrow.right.circle.fill"
            }
        }
        else if let isCorrect = _isAnswerCorrect
        {
            return isCorrect ? "checkmark.circle.fill" : "arrow.right.circle.fill"
        }
        return "arrow.right.circle.fill"
    }

    // MARK: - Almost Modal View

    /// Blocking modal for "Almost" decision (user must Accept or Reject)
    @ViewBuilder private var almostModalView: some SwiftUI.View
    {
        ZStack
        {
            // clear overlay blocks taps without darkening background
            Color.clear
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
                            .foregroundStyle(AppColours.primaryText)
                    }

                    // Explanation
                    VStack(spacing: 12)
                    {
                        Text("Your answer is close to the expected answer.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColours.tertiaryText)
                            .multilineTextAlignment(.center)

                        // Show user answer
                        VStack(spacing: 8)
                        {
                            Text("Your answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColours.tertiaryText)
                            Text(_userAnswer)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColours.primaryText)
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
                                .foregroundStyle(AppColours.tertiaryText)
                            if let question = _currentQuestion
                            {
                                Text(question.plainDefinition)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(AppColours.primaryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                            .fill(AppColours.successBackground)
                                    )
                                    .overlay(
                                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                            .stroke(AppColours.successColor.opacity(0.3), lineWidth: 1)
                                    )
                            }
                        }

                        // Show similarity score
                        if let _result = _matchResult
                        {
                            VStack(spacing: 8)
                            {
                                // User-friendly similarity display
                                let _similarityPercent = Int(_result.score * 100)

                                // determine which threshold was crossed
                                let _thresholdCrossed = _result.score >= 0.72 ? "Correct" : (_result.score >= 0.62 ? "Almost" : "Incorrect")

                                Text("Similarity: \(_similarityPercent)% (\(_thresholdCrossed))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColours.tertiaryText)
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
                    .foregroundStyle(AppColours.actionText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .fill(AppColours.successColor)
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
                    .foregroundStyle(AppColours.actionText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                                .fill(AppColours.errorColor)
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
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColours.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 440)
            .shadow(color: AppColours.shadowColor, radius: 20, x: 0, y: 10)
        }
    }
}


struct TicTacToeCellView: SwiftUI.View
{
    let cellState: TicTacToeCellState
    let position: TicTacToePosition
    let isWinningCell: Bool
    let winningPlayer: TicTacToePlayer?
    let onTap: (TicTacToePosition) -> Void

    @State private var _isPressed = false

    var body: some SwiftUI.View
    {
        ZStack
        {
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(cellBackgroundColor)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                        .stroke(cellBorderColor, lineWidth: 1)
                )

            cellContent
        }
        .frame(width: 100, height: 100)
        .aspectRatio(1, contentMode: .fit)
        .contentShape(Rectangle())
        .onTapGesture
        {
            onTap(position)
        }
        .scaleEffect(_isPressed ? 0.95 : 1.0)
        .animation(.easeInOut(duration: 0.1), value: _isPressed)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in _isPressed = pressing }, perform: {})
    }

    private var cellContent: some SwiftUI.View
    {
        Group
        {
            switch cellState
            {
            case .empty:
                EmptyView()
            case .occupied(let player):
                Text(player.rawValue)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(player.color)
            }
        }
    }

    private var cellBackgroundColor: Color
    {
        if isWinningCell, let player = winningPlayer {return player.color.opacity(0.3)}
        else if _isPressed
        {
            return AppColours.ticTacToeCellHover
        }
        else
        {
            return AppColours.clear
        }
    }

    private var cellBorderColor: Color
    {
        if isWinningCell, let player = winningPlayer {return player.color}
        else
        {
            return AppColours.ticTacToeGridColor
        }
    }
}


struct TicTacToeButtonStyle: ButtonStyle
{
    let isSecondary: Bool

    init(isSecondary: Bool = false)
    {
        self.isSecondary = isSecondary
    }

    func makeBody(configuration: Configuration) -> some SwiftUI.View
    {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(isSecondary ? AppColours.secondaryText : AppColours.primaryText)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true) .fill(isSecondary ? AppColours.clear : AppColours.buttonBackground) .overlay( ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true) .stroke( isSecondary ? AppColours.borderColor : AppColours.clear, lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}
