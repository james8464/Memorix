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

enum TicTacToePlayer: String, CaseIterable
{
    case x = "X"
    case o = "O"
    
    var color: Color
    {
        switch self
        {
        case .x:
            return AppColors.tttXColor
            
        case .o:
            return AppColors.tttOColor
        }
    }
    
    var indicatorColor: Color
    {
        switch self
        {
        case .x:
            return AppColors.tttPlayerX
            
        case .o:
            return AppColors.tttPlayerO
        }
    }
}

struct TicTacToePosition: Equatable
{
    let row: Int
    let column: Int
    
    init(_ row: Int, _ column: Int)
    {
        self.row = row
        self.column = column
    }
}

enum TicTacToeCellState: Equatable
{
    case empty
    case occupied(TicTacToePlayer)
}

enum TicTacToeGameState: Equatable
{
    case playing
    case won(TicTacToePlayer, [TicTacToePosition])
    case draw
}

class TicTacToeGameEngine: ObservableObject
{
    @Published private var _board: [[TicTacToeCellState]]
    @Published private var _currentPlayer: TicTacToePlayer
    @Published private var _gameState: TicTacToeGameState
    @Published private var _moveCount: Int
    
    private let _boardSize = 3
    private var _gameMode: TicTacToeGameMode
    
    init(gameMode: TicTacToeGameMode = .playerVsPlayer)
    {
        self._gameMode = gameMode
        self._board = Array(
            repeating: Array(
                repeating: .empty,
                count: _boardSize
            ),
            count: _boardSize
        )
        self._currentPlayer = .x
        self._gameState = .playing
        self._moveCount = 0
    }
    
    var board: [[TicTacToeCellState]] { _board }
    var currentPlayer: TicTacToePlayer { _currentPlayer }
    var gameState: TicTacToeGameState { _gameState }
    var moveCount: Int { _moveCount }
    
    var isGameOver: Bool
    {
        switch _gameState
        {
        case .playing:
            return false
            
        case .won, .draw:
            return true
        }
    }
    
    // attempts to make a move at the specified position
    func makeMove(at position: TicTacToePosition) -> Bool
    {
        guard isValidMove(at: position)
        else
        {
            return false
        }
        
        _board[position.row][position.column] = .occupied(_currentPlayer)
        _moveCount += 1
        
        // play move sound
        Sound.ticTacToeMove()
        
        checkGameState()
        
        if _gameState == .playing
        {
            switchPlayer()
            // AI move will be handled by the view
        }
        
        return true
    }
    
    // resets the game to initial state
    func resetGame()
    {
        _board = Array(repeating: Array(repeating: .empty, count: _boardSize), count: _boardSize)
        _currentPlayer = .x
        _gameState = .playing
        _moveCount = 0
    }
    
    // sets the game mode (for initialization after creation)
    func setGameMode(_ gameMode: TicTacToeGameMode)
    {
        _gameMode = gameMode
    }
    
    // makes an AI move with adaptive difficulty
    func makeAIMove(gameMode: TicTacToeGameMode, aiEngine: TTTAIEngine, depth: Int, tau: Double)
    {
        guard gameMode == .playerVsComputer && _currentPlayer == .o && _gameState == .playing
        else
        {
            return
        }
        
        let _aiMove = aiEngine.getBestMove(board: _board, depth: depth, tau: tau, player: .o)
        _ = makeMove(at: _aiMove)
    }
    
    // gets the best move for the AI using a simple strategy
    private func getBestMove() -> TicTacToePosition
    {
        // first, try to win
        if let _winningMove = findWinningMove(for: .o)
        {
            return _winningMove
        }
        
        // then, try to block the player from winning
        if let _blockingMove = findWinningMove(for: .x)
        {
            return _blockingMove
        }
        
        // if centre is available, take it
        if _board[1][1] == .empty
        {
            return TicTacToePosition(1, 1)
        }
        
        // take any available corner
        let _corners =
            [
                TicTacToePosition(0, 0),
                TicTacToePosition(0, 2),
                TicTacToePosition(2, 0),
                TicTacToePosition(2, 2)
            ]
        
        for _corner in _corners
        {
            if _board[_corner.row][_corner.column] == .empty
            {
                return _corner
            }
        }
        
        // take any available edge
        let _edges =
            [
                TicTacToePosition(0, 1),
                TicTacToePosition(1, 0),
                TicTacToePosition(1, 2),
                TicTacToePosition(2, 1)
            ]
        
        for _edge in _edges
        {
            if _board[_edge.row][_edge.column] == .empty
            {
                return _edge
            }
        }
        
        // fallback (should never reach here in a valid game)
        return TicTacToePosition(0, 0)
    }
    
    // finds a winning move for the specified player
    private func findWinningMove(for player: TicTacToePlayer) -> TicTacToePosition?
    {
        // check all possible lines
        let _lines =
            [
                // rows
                [TicTacToePosition(0, 0), TicTacToePosition(0, 1), TicTacToePosition(0, 2)],
                [TicTacToePosition(1, 0), TicTacToePosition(1, 1), TicTacToePosition(1, 2)],
                [TicTacToePosition(2, 0), TicTacToePosition(2, 1), TicTacToePosition(2, 2)],
                // columns
                [TicTacToePosition(0, 0), TicTacToePosition(1, 0), TicTacToePosition(2, 0)],
                [TicTacToePosition(0, 1), TicTacToePosition(1, 1), TicTacToePosition(2, 1)],
                [TicTacToePosition(0, 2), TicTacToePosition(1, 2), TicTacToePosition(2, 2)],
                // diagonals
                [TicTacToePosition(0, 0), TicTacToePosition(1, 1), TicTacToePosition(2, 2)],
                [TicTacToePosition(0, 2), TicTacToePosition(1, 1), TicTacToePosition(2, 0)]
            ]
        
        for _line in _lines
        {
            let _playerCount = _line.filter { _position in
                if case .occupied(let _p) = _board[_position.row][_position.column]
                {
                    return _p == player
                }
                return false
            }.count
            
            let _emptyCount = _line.filter { _position in
                _board[_position.row][_position.column] == .empty
            }.count
            
            // if this line has 2 of the player's pieces and 1 empty, return the empty position
            if _playerCount == 2 && _emptyCount == 1
            {
                return _line.first { _position in
                    _board[_position.row][_position.column] == .empty
                }
            }
        }
        
        return nil
    }
    
    // MARK: - Private Methods
    
    private func isValidMove(at position: TicTacToePosition) -> Bool
    {
        guard position.row >= 0 && position.row < _boardSize &&
              position.column >= 0 && position.column < _boardSize
        else
        {
            return false
        }
        
        return _board[position.row][position.column] == .empty
    }
    
    private func switchPlayer()
    {
        _currentPlayer = _currentPlayer == .x ? .o : .x
    }
    
    private func checkGameState()
    {
        if let _winner = checkForWinner()
        {
            _gameState = .won(_winner.player, _winner.positions)
        }
        else if _moveCount >= _boardSize * _boardSize
        {
            _gameState = .draw
        }
    }
    
    private func checkForWinner() -> (player: TicTacToePlayer, positions: [TicTacToePosition])?
    {
        // check rows
        for _row in 0..<_boardSize
        {
            if let _winner = checkLine(positions: (0..<_boardSize).map { TicTacToePosition(_row, $0) })
            {
                return _winner
            }
        }
        
        // check columns
        for _column in 0..<_boardSize
        {
            if let _winner = checkLine(positions: (0..<_boardSize).map { TicTacToePosition($0, _column) })
            {
                return _winner
            }
        }
        
        // check diagonals
        let _diagonal1 = (0..<_boardSize).map { TicTacToePosition($0, $0) }
        if let _winner = checkLine(positions: _diagonal1)
        {
            return _winner
        }
        
        let _diagonal2 = (0..<_boardSize).map { TicTacToePosition($0, _boardSize - 1 - $0) }
        if let _winner = checkLine(positions: _diagonal2)
        {
            return _winner
        }
        
        return nil
    }
    
    private func checkLine(positions: [TicTacToePosition]) -> (player: TicTacToePlayer, positions: [TicTacToePosition])?
    {
        guard positions.count == _boardSize else
        {
            return nil
        }
        
        let firstCell = _board[positions[0].row][positions[0].column]
        
        guard case .occupied(let player) = firstCell else
        {
            return nil
        }
        
        for position in positions
        {
            if _board[position.row][position.column] != .occupied(player)
            {
                return nil
            }
        }
        
        return (player: player, positions: positions)
    }
}

// MARK: - SwiftUI Views

// main Tic Tac Toe game view
struct TicTacToeView: SwiftUI.View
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
        self._gameEngine = TicTacToeGameEngine(gameMode: gameMode)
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
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.9).combined(with: .opacity),
                            removal: .scale(scale: 0.95).combined(with: .opacity)
                        ))
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: _showAlmostModal)
                }
                
                if _showQuestionPopup {
                    questionPopupView
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.9).combined(with: .opacity),
                            removal: .scale(scale: 0.95).combined(with: .opacity)
                        ))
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
            if let userId = _sessionUserId, let setId = _sessionSetId
            {
                if let database = _database
                {
                    // check if session has any finished games (check before any modifications)
                    let _hasGames = TTTSessionDAO.shared.hasSessionWithGames(db: database, userId: userId, setId: setId)
                    
                    if !_hasGames
                    {
                        // no games finished, delete any empty session
                        _ = TTTSessionDAO.shared.deleteEmptySessionWithConnection(db: database, userId: userId, setId: setId)
                    }
                    else
                    {
                        // games were finished, end the session normally
                        _ = TTTSessionDAO.shared.endActiveSessionWithConnection(db: database, userId: userId, setId: setId)
                        
                        // end GameSessionTracker session since games were finished
                        if _sessionStarted, !_sessionEnded
                        {
                            GameSessionTracker.shared.endSessionWithConnection(db: database, userId: userId, setId: setId, mode: GameMode.ticTacToe)
                            _sessionEnded = true
                        }
                    }
                }
                else
                {
                    // no database connection, use async endSession
                    TTTSessionDAO.shared.endSession(userId: userId, setId: setId)
                }
            }
            
            if _sessionStarted, !_sessionEnded
            {
                // if we didn't already end it above (because no database connection), mark as ended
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
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            
            Text("Tic Tac Toe")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
            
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
                        TicTacToeCellView(
                            cellState: _gameEngine.board[row][column],
                            position: TicTacToePosition(row, column),
                            isWinningCell: isWinningCell(row: row, column: column),
                            winningPlayer: getWinningPlayer(),
                            onTap: { position in
                                handleCellTap(at: position)
                            }
                        )
                    }
                }
            }
        }
        .id(_gameResetTrigger)
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColors.ticTacToeBoardBackground)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
        )
    }
    
    private var gameStatusView: some SwiftUI.View
    {
        VStack(spacing: 12)
        {
            HStack(spacing: 20)
            {
                playerIndicatorView(
                    player: .x,
                    isActive: _gameEngine.currentPlayer == .x && !_gameEngine.isGameOver
                )
                
                Text("VS")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.tertiaryText)
                
                playerIndicatorView(
                    player: .o,
                    isActive: _gameEngine.currentPlayer == .o && !_gameEngine.isGameOver
                )
            }
            
            Text(gameStatusText)
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
                .multilineTextAlignment(.center)
        }
    }
    
    
    // MARK: - Helper Views
    
    private func playerIndicatorView(
        player: TicTacToePlayer,
        isActive: Bool
    ) -> some SwiftUI.View
    {
        VStack(spacing: 8)
        {
            Text(player.rawValue)
                .font(.title.weight(.bold))
                .foregroundStyle(player.color)
                .frame(width: 50, height: 50)
                .background(
                    Circle()
                        .fill(isActive ? player.indicatorColor : AppColors.clear)
                        .overlay(
                            Circle()
                                .stroke(
                                    isActive ? player.color : AppColors.borderColor,
                                    lineWidth: isActive ? 2 : 1
                                )
                        )
                )
            
            Text("Player \(player.rawValue)")
                .font(.caption)
                .foregroundStyle(AppColors.secondaryText)
        }
    }
    
    // MARK: - Helper Methods
    
    private func isWinningCell(row: Int, column: Int) -> Bool
    {
        switch _gameEngine.gameState
        {
        case .won(_, let positions):
            return positions.contains { $0.row == row && $0.column == column }
        default:
            return false
        }
    }
    
    private func getWinningPlayer() -> TicTacToePlayer?
    {
        switch _gameEngine.gameState
        {
        case .won(let player, _):
            return player
        default:
            return nil
        }
    }
    
    private var gameStatusText: String
    {
        switch _gameEngine.gameState
        {
        case .playing:
            if gameMode == .playerVsComputer
            {
                if _gameEngine.currentPlayer == .x
                {
                    return "Your turn"
                }
                else
                {
                    return "Computer's turn"
                }
            }
            else
            {
                return "Player \(_gameEngine.currentPlayer.rawValue)'s turn"
            }
        case .won(let player, _):
            if gameMode == .playerVsComputer
            {
                if player == .x
                {
                    return "You win!"
                }
                else
                {
                    return "Computer wins!"
                }
            }
            else
            {
                return "Player \(player.rawValue) wins!"
            }
        case .draw:
            return "It's a draw!"
        }
    }
    
    private var gameOverMessage: String
    {
        switch _gameEngine.gameState
        {
        case .won(let player, _):
            if gameMode == .playerVsComputer
            {
                if player == .x
                {
                    return "Congratulations! You win!"
                }
                else
                {
                    return "Computer wins"
                }
            }
            else
            {
                return "Congratulations! Player \(player.rawValue) wins!"
            }
        case .draw:
            return "The game ended in a draw."
        case .playing:
            return ""
        }
    }
    
    // MARK: - Question Popup Functions
    
    private func handleCellTap(at position: TicTacToePosition)
    {
        // Only allow moves if game is still playing and cell is empty
        guard _gameEngine.gameState == .playing,
              _gameEngine.board[position.row][position.column] == .empty else
        {
            return
        }
        
        // In AI mode, only allow player (X) to make moves
        if gameMode == .playerVsComputer && _gameEngine.currentPlayer == .o
        {
            return
        }
        
        // Store the pending move and show question popup
        _pendingMove = position
        displayQuestionPopup()
    }
    
    // Load cards from the flashcard set
    private func loadCardsFromSet() -> [Flashcard] 
    {
        guard let setURL = UserSession.getSetURL(for: set.name) else { return [] }
        let _cards = MarkupParser.loadFlashcardsFromJSON(fileURL: setURL)
        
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
    
    // Get a random flashcard from the set
    private func getRandomFlashcard() -> Flashcard? 
    {
        let cards = loadCardsFromSet()
        guard !cards.isEmpty else { return nil }
        let randomIndex = Int.random(in: 0..<cards.count)
        return cards[randomIndex]
    }
    
    // Show the question popup with adaptive question selection
    private func displayQuestionPopup()
    {
        guard let position = _pendingMove else { return }
        
        // Calculate tactical score for this position
        let tacticalScore = _questionSelector.calculateTacticalScore(
            board: _gameEngine.board,
            position: position,
            player: _gameEngine.currentPlayer
        )
        
        // Load all flashcards
        let allFlashcards = loadCardsFromSet()
        
        // Create flashcard-id tuples
        let allCandidates: [(flashcard: Flashcard, flashcardId: Int)] = allFlashcards.compactMap { flashcard in
            guard let flashcardId = _questionSelector.getFlashcardId(flashcard: flashcard, mapping: _flashcardIdMapping) else {
                return nil
            }
            return (flashcard: flashcard, flashcardId: flashcardId)
        }
        
        // Get remediation cards
        let remediationCandidates = _questionSelector.getRemediationCards(
            allCards: allCandidates,
            sm2Data: _sm2Snapshots
        )
        
        // Determine question selection strategy
        let selectedCandidate: (flashcard: Flashcard, flashcardId: Int)?
        
        // High-value squares (tactical score >= 2) require remediation first
        if tacticalScore >= 2 && !remediationCandidates.isEmpty {
            // Remediation mode: select from struggle cards with harder target P
            selectedCandidate = _questionSelector.selectFlashcard(
                candidates: remediationCandidates,
                sm2Data: _sm2Snapshots,
                userTheta: _userTheta,
                targetP: 0.55  // Harder questions for remediation
            )
            _wasRemediationRequired = true
        } else {
            // Normal adaptive selection based on tactical score
            let targetP = _questionSelector.tacticalScoreToTargetP(tacticalScore: tacticalScore)
            selectedCandidate = _questionSelector.selectFlashcard(
                candidates: allCandidates,
                sm2Data: _sm2Snapshots,
                userTheta: _userTheta,
                targetP: targetP
            )
            _wasRemediationRequired = false
        }
        
        // Fallback to random if adaptive selection fails
        guard let candidate = selectedCandidate else {
            guard let randomFlashcard = getRandomFlashcard() else { return }
            _currentQuestion = randomFlashcard
            _userAnswer = ""
            _isAnswerCorrect = nil
            _isAnswerAlmost = false
            _isWaitingForDelay = false
            _isAnimatingOut = false
            _isAnimatingIn = false
            _showQuestionPopup = true
            _currentMoveStartTime = Date()
            
            withAnimation(.easeOut(duration: 0.3)) {
                _isAnimatingIn = true
            }
            return
        }
        
        // Use selected flashcard
        _currentQuestion = candidate.flashcard
        _userAnswer = ""
        _isAnswerCorrect = nil
        _isAnswerAlmost = false
        _isWaitingForDelay = false
        _isAnimatingOut = false
        _isAnimatingIn = false
        _showQuestionPopup = true
        _currentMoveStartTime = Date()
        
        // Start entrance animation
        withAnimation(.easeOut(duration: 0.3)) {
            _isAnimatingIn = true
        }
    }
    
    // Check if user's answer is correct using ManualEvaluator
    private func checkAnswer() 
    {
        guard let question = _currentQuestion, let position = _pendingMove else { return }
        let userAnswerTrimmed = _userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        let correctAnswer = question.plainDefinition
        
        // Use semantic similarity for answer evaluation
        let result = ManualEvaluator.evaluate(
            userAnswer: userAnswerTrimmed,
            canonicalAnswers: [correctAnswer]
        )
        _matchResult = result
        
        // Calculate response time
        let responseTime = _currentMoveStartTime.map { Date().timeIntervalSince($0) } ?? 0.0
        
        // Get flashcard ID for tracking
        let flashcardId = _questionSelector.getFlashcardId(flashcard: question, mapping: _flashcardIdMapping)
        
        // Calculate tactical score for this position
        let tacticalScore = _questionSelector.calculateTacticalScore(
            board: _gameEngine.board,
            position: position,
            player: _gameEngine.currentPlayer
        )
        
        // Track the answered question for database updates
        // Only track Player X's questions in player vs player mode
        // In player vs computer mode, track all questions (since only Player X answers)
        let shouldTrackQuestion = (gameMode == .playerVsComputer) || 
                                 (gameMode == .playerVsPlayer && _gameEngine.currentPlayer == .x)
        
        // Handle different evaluation results
        switch result.decision
        {
        case .correct:
            _isAnswerCorrect = true
            
            if shouldTrackQuestion
            {
                // Create TTTMove for persistence
                let move = TTTMove(
                    position: position,
                    flashcardId: flashcardId,
                    isCorrect: true,
                    responseTime: responseTime,
                    tacticalScore: tacticalScore,
                    predictedP: flashcardId.flatMap { _sm2Snapshots[$0] }.map { _questionSelector.predictedProbability(theta: _userTheta, difficulty: $0.avgDifficulty) },
                    targetP: _wasRemediationRequired ? 0.55 : _questionSelector.tacticalScoreToTargetP(tacticalScore: tacticalScore)
                )
                _gameMoves.append(move)
                
                // Update game stats
                _gameStats.recordMove(isCorrect: true, responseTime: responseTime, wasRemediation: _wasRemediationRequired)
            }
            
            proceedWithCorrectAnswer()
            
        case .almost:
            // Show blocking modal for user to Accept/Reject
            _isAnswerCorrect = nil
            _almostModalProcessed = false
            _showAlmostModal = true
            return
            
        case .incorrect:
            _isAnswerCorrect = false
            // Reset AI verification when answer is marked incorrect
            _aiVerificationResult = nil
            
            if shouldTrackQuestion
            {
                // Create TTTMove for persistence
                let move = TTTMove(
                    position: position,
                    flashcardId: flashcardId,
                    isCorrect: false,
                    responseTime: responseTime,
                    tacticalScore: tacticalScore,
                    predictedP: flashcardId.flatMap { _sm2Snapshots[$0] }.map { _questionSelector.predictedProbability(theta: _userTheta, difficulty: $0.avgDifficulty) },
                    targetP: _wasRemediationRequired ? 0.55 : _questionSelector.tacticalScoreToTargetP(tacticalScore: tacticalScore)
                )
                _gameMoves.append(move)
                
                // Update game stats
                _gameStats.recordMove(isCorrect: false, responseTime: responseTime, wasRemediation: _wasRemediationRequired)
            }
            
            proceedWithIncorrectAnswer()
        }
    }
    
    // MARK: - AI Verification
    
    // verifies the current answer using MLX Swift LLM
    // only available when answer is marked as incorrect
    private func verifyWithAI() 
    {
        print("[TicTacToe] Verify with AI: Starting verification")
        
        guard _isAnswerCorrect == false,
              let question = _currentQuestion else
        {
            return
        }
        
        _isVerifyingWithAI = true
        
        // start observing download progress
        startObservingDownloadProgress()
        
        // perform verification on background thread using MLX Swift
        Task
        {
            // use the correct answer
            let canonicalAnswer = question.plainDefinition
            
            // use MLX Swift for verification
            let result = await AIEvaluator.shared.verify(
                userAnswer: _userAnswer,
                canonicalAnswers: [canonicalAnswer]
            )
            
            print("[TicTacToe] Verify with AI: Result - \(result.isCorrect ? "Correct" : "Incorrect") (confidence: \(String(format: "%.2f", result.confidence)))")
            
            await MainActor.run
            {
                self._aiVerificationResult = result
                self._isVerifyingWithAI = false
                self._isDownloadingAI = false
                self._aiDownloadProgress = 1.0
                
                // if AI says it's correct, update the answer correctness
                if result.isCorrect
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
            let evaluator = AIEvaluator.shared
            
            // check initial state immediately
            self._aiDownloadProgress = evaluator.downloadProgress
            self._isDownloadingAI = evaluator.isDownloading
            
            // only observe if actually downloading
            if !evaluator.isDownloading && evaluator.downloadProgress >= 1.0
            {
                return
            }
            
            while _isVerifyingWithAI
            {
                // update progress from evaluator
                self._aiDownloadProgress = evaluator.downloadProgress
                self._isDownloadingAI = evaluator.isDownloading
                
                // check every 50ms for progress updates
                do
                {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch
                {
                }
                
                // stop observing if verification is complete or download is done
                if !_isVerifyingWithAI || (!evaluator.isDownloading && evaluator.downloadProgress >= 1.0)
                {
                    // final update
                    self._aiDownloadProgress = evaluator.downloadProgress
                    self._isDownloadingAI = evaluator.isDownloading
                    break
                }
            }
        }
    }
    
    // Show a new question (for wrong answers)
    private func showNewQuestion() 
    {
        guard let question = getRandomFlashcard() else 
        {
            // No more questions available, close popup
            _showQuestionPopup = false
            _pendingMove = nil
            return 
        }
        _currentQuestion = question
        _userAnswer = ""
        _isAnswerCorrect = nil
        _isAnswerAlmost = false
        _isAnimatingIn = false
        
        // Start entrance animation for new question
        withAnimation(.easeOut(duration: 0.3)) {
            _isAnimatingIn = true
        }
    }
    
    // MARK: - Database Integration
    
    // Setup database and session tracking
    private func setupDatabaseAndSession() 
    {
        let setName = set.name
        
        do 
        { 
            _ = try DatabaseManager.ensureDatabaseExists() 
        } 
        catch 
        { 
            return 
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else 
        { 
            return 
        }
        self._database = db
        
        // Get user ID from UserSession
        if let username = UserSession.currentUsername 
        {
            _sessionUserId = SetPersistence.dbUserId(for: username, db: db)
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // Get set ID from database
        let sql = "SELECT id FROM flashcard_sets WHERE name=? LIMIT 1;"
        let stmt = try? db.prepare(sql, setName)
        if let row = stmt?.makeIterator().next() 
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let id = row[0] as? Int64 
            {
                _sessionSetId = Int(id)
            }
            else if let id = row[0] as? Int 
            {
                _sessionSetId = id
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // Fetch user theta for adaptive AI
        if let userId = _sessionUserId, let setId = _sessionSetId {
            let thetaSQL = "SELECT user_theta FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
            let thetaStmt = try? db.prepare(thetaSQL, userId, setId)
            if let row = thetaStmt?.makeIterator().next() {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_double)
                if let theta = row[0] as? Double {
                    _userTheta = theta
                } else if let theta = row[0] as? Int64 {
                    _userTheta = Double(theta)
                } else if let theta = row[0] as? Int {
                    _userTheta = Double(theta)
                }
            }
            
            // Configure AI based on user theta
            _currentAIConfig = TTTAIConfig.adaptive(userTheta: _userTheta)
            
            // Prefetch SM2 data for adaptive question selection
            _sm2Snapshots = _questionSelector.prefetchFlashcardData(userId: userId, setId: setId)
            
            // Load flashcards and create ID mapping
            let flashcards = loadCardsFromSet()
            _flashcardIdMapping = _questionSelector.createFlashcardIdMapping(userId: userId, setId: setId, flashcards: flashcards)
            
            // Don't create session here - sessions are only created when a game finishes (in persistGame)
            // This prevents sessions from being created if user exits before playing any games
            
            // Clear AI transposition cache for the first game
            _aiEngine.clearCache()
        }
        
        // Start legacy session tracking
        if let userId = _sessionUserId, let setId = _sessionSetId 
        {
            GameSessionTracker.shared.startSession(userId: userId, setId: setId, mode: GameMode.ticTacToe)
            _sessionStarted = true
            _gameStartTime = Date()
        }
    }
    
    
    
    // Finish the game and update database
    private func finishGame() 
    {
        // Determine result
        let result: String
        switch _gameEngine.gameState {
        case .won(let player, _):
            result = (player == .x) ? "win" : "loss"
        case .draw:
            result = "draw"
        default:
            result = "draw"
        }
        
        // Persist game using DAO
        if let userId = _sessionUserId, let setId = _sessionSetId {
            let persistResult = TTTSessionDAO.shared.persistGame(
                userId: userId,
                setId: setId,
                gameStats: _gameStats,
                moves: _gameMoves,
                result: result,
                aiDepth: _currentAIConfig.depth,
                aiTau: _currentAIConfig.tau
            )
            
            switch persistResult {
            case .success(_):
                _lastCommitStatus = "success"
            case .failure(let error):
                _lastCommitStatus = "failed"
                _showSaveError = true
                _saveErrorMessage = error.message
            }
        }
        
        // End session tracking (similar to Memory Ladder)
        if _sessionStarted, !_sessionEnded, let userId = _sessionUserId, let setId = _sessionSetId 
        {
            _sessionEnded = true // Mark as ended early to prevent re-entry
            
            // Open database connection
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
            
            // End the session in the database first (sets ended_at)
            // Only proceed if session was actually ended
            guard TTTSessionDAO.shared.endActiveSessionWithConnection(
                db: _db,
                userId: userId,
                setId: setId
            ) != nil else
            {
                // No active session to end - user likely exited without starting
                return
            }
            
            // Then call GameSessionTracker which will check achievements
            GameSessionTracker.shared.endSessionWithConnection(
                db: _db,
                userId: userId,
                setId: setId,
                mode: GameMode.ticTacToe
            )
        }
    }
    
    // MARK: - Almost Dialog Handlers
    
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
                _showQuestionPopup = false
                _isAnimatingOut = false
                
                // Make the pending move
                if let pendingMove = _pendingMove {
                    _ = _gameEngine.makeMove(at: pendingMove)
                    _pendingMove = nil
                    
                    // If it's now the AI's turn, make the AI move immediately
                    if gameMode == .playerVsComputer && _gameEngine.currentPlayer == .o && _gameEngine.gameState == .playing {
                        _gameEngine.makeAIMove(gameMode: gameMode, aiEngine: _aiEngine, depth: _currentAIConfig.depth, tau: _currentAIConfig.tau)
                    }
                }
                
                _isWaitingForDelay = false
            }
        }
    }
    
    /// Proceed with incorrect answer flow
    private func proceedWithIncorrectAnswer() {
        // Wrong answer - show feedback and wait for user to click "Next question"
        // don't automatically proceed to next question
        _isWaitingForDelay = false
    }
    
    // MARK: - Almost Dialog Handlers
    
    /// Handle user accepting "Almost" answer
    private func acceptAlmostAnswer() {
        guard _almostModalProcessed == false, let question = _currentQuestion, let position = _pendingMove else { return }
        
        _isAnswerCorrect = true
        _isAnswerAlmost = true
        _almostModalProcessed = true
        _showAlmostModal = false
        
        // Calculate response time
        let responseTime = _currentMoveStartTime.map { Date().timeIntervalSince($0) } ?? 0.0
        
        // Get flashcard ID for tracking
        let flashcardId = _questionSelector.getFlashcardId(flashcard: question, mapping: _flashcardIdMapping)
        
        // Calculate tactical score for this position
        let tacticalScore = _questionSelector.calculateTacticalScore(
            board: _gameEngine.board,
            position: position,
            player: _gameEngine.currentPlayer
        )
        
        // Track as correct
        let shouldTrackQuestion = (gameMode == .playerVsComputer) || 
                                 (gameMode == .playerVsPlayer && _gameEngine.currentPlayer == .x)
        
        if shouldTrackQuestion
        {
            // Create TTTMove for persistence
            let move = TTTMove(
                position: position,
                flashcardId: flashcardId,
                isCorrect: true,
                responseTime: responseTime,
                tacticalScore: tacticalScore,
                predictedP: flashcardId.flatMap { _sm2Snapshots[$0] }.map { _questionSelector.predictedProbability(theta: _userTheta, difficulty: $0.avgDifficulty) },
                targetP: _wasRemediationRequired ? 0.55 : _questionSelector.tacticalScoreToTargetP(tacticalScore: tacticalScore)
            )
            _gameMoves.append(move)
            
            // Update game stats
            _gameStats.recordMove(isCorrect: true, responseTime: responseTime, wasRemediation: _wasRemediationRequired)
        }
        
        proceedWithCorrectAnswer()
    }
    
    /// Handle user rejecting "Almost" answer
    private func rejectAlmostAnswer()
    {
        guard _almostModalProcessed == false, let question = _currentQuestion, let position = _pendingMove else { return }
        
        _isAnswerCorrect = false
        _isAnswerAlmost = false
        _almostModalProcessed = true
        _showAlmostModal = false
        
        // Calculate response time
        let responseTime = _currentMoveStartTime.map { Date().timeIntervalSince($0) } ?? 0.0
        
        // Get flashcard ID for tracking
        let flashcardId = _questionSelector.getFlashcardId(flashcard: question, mapping: _flashcardIdMapping)
        
        // Calculate tactical score for this position
        let tacticalScore = _questionSelector.calculateTacticalScore(
            board: _gameEngine.board,
            position: position,
            player: _gameEngine.currentPlayer
        )
        
        // Track as incorrect
        let shouldTrackQuestion = (gameMode == .playerVsComputer) || 
                                 (gameMode == .playerVsPlayer && _gameEngine.currentPlayer == .x)
        
        if shouldTrackQuestion
        {
            // Create TTTMove for persistence
            let move = TTTMove(
                position: position,
                flashcardId: flashcardId,
                isCorrect: false,
                responseTime: responseTime,
                tacticalScore: tacticalScore,
                predictedP: flashcardId.flatMap { _sm2Snapshots[$0] }.map { _questionSelector.predictedProbability(theta: _userTheta, difficulty: $0.avgDifficulty) },
                targetP: _wasRemediationRequired ? 0.55 : _questionSelector.tacticalScoreToTargetP(tacticalScore: tacticalScore)
            )
            _gameMoves.append(move)
            
            // Update game stats
            _gameStats.recordMove(isCorrect: false, responseTime: responseTime, wasRemediation: _wasRemediationRequired)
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
                            .foregroundStyle(AppColors.tertiaryText)
                        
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
                                .foregroundStyle(AppColors.primaryText)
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
                                                        ? AppColors.successColor
                                                        : AppColors.errorColor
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
                                                        ? AppColors.successColor
                                                        : AppColors.errorColor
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
                                                            .progressViewStyle(CircularProgressViewStyle(tint: AppColors.accentColor))
                                                    }
                                                    else
                                                    {
                                                        Image(systemName: "sparkles")
                                                    }
                                                    Text(_isVerifyingWithAI ? "Verifying..." : "Verify with AI")
                                                        .font(.system(size: 14, weight: .medium))
                                                }
                                                .foregroundStyle(AppColors.accentColor)
                                                .padding(.horizontal, 16)
                                                .padding(.vertical, 10)
                                                .background(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                        .fill(Color.clear)
                                                        .glassEffect(.regular, in: .rect(cornerRadius: 10))
                                                )
                                                .overlay(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                        .stroke(AppColors.accentColor.opacity(0.4), lineWidth: 1)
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
                                                        .tint(AppColors.accentColor)
                                                    
                                                    HStack
                                                    {
                                                        Text("Downloading AI model")
                                                            .font(.subheadline)
                                                            .foregroundStyle(AppColors.secondaryText)
                                                        Spacer()
                                                        Text("\(Int(_aiDownloadProgress * 100))%")
                                                            .font(.subheadline.monospacedDigit())
                                                            .foregroundStyle(AppColors.textOpacity80)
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
                                                    .foregroundStyle(aiResult.isCorrect ? AppColors.successColor : AppColors.errorColor)
                                                VStack(alignment: .leading, spacing: 4)
                                                {
                                                    Text(aiResult.isCorrect ? "AI Verification: Correct" : "AI Verification: Incorrect")
                                                        .font(.system(size: 14, weight: .semibold))
                                                        .foregroundStyle(aiResult.isCorrect ? AppColors.successColor : AppColors.errorColor)
                                                    Text(aiResult.explanation)
                                                        .font(.system(size: 12))
                                                        .foregroundStyle(AppColors.secondaryText)
                                                }
                                                Spacer()
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(
                                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                    .fill(aiResult.isCorrect ? AppColors.successColor.opacity(0.1) : AppColors.errorColor.opacity(0.1))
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
                                .foregroundStyle(AppColors.primaryText)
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
                    .fill(AppColors.popupBackground)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 420)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
    }
    
    // Helper computed properties for the popup
    private var answerFieldBackgroundColor: Color 
    {
        if let isCorrect = _isAnswerCorrect 
        {
            if isCorrect && _isAnswerAlmost
            {
                return Color.orange.opacity(0.15)
            }
            return isCorrect ? AppColors.successBackground : AppColors.errorBackground
        }
        return AppColors.inputBackground
    }
    
    private var answerFieldBorderColor: Color 
    {
        if let isCorrect = _isAnswerCorrect 
        {
            if isCorrect && _isAnswerAlmost
            {
                return Color.orange
            }
            return isCorrect ? AppColors.successColor : AppColors.errorColor
        }
        return AppColors.subtleText
    }
    
    private var submitButtonBackgroundColor: Color 
    {
        if let isCorrect = _isAnswerCorrect 
        {
            if isCorrect && _isAnswerAlmost
            {
                return Color.orange.opacity(0.8)
            }
            return isCorrect ? AppColors.successBorder : AppColors.errorBorder
        }
        return AppColors.buttonBackground
    }
    
    private var submitButtonText: String 
    {
        if _isWaitingForDelay 
        {
            return "Submit Answer"
        }
        else if let isCorrect = _isAnswerCorrect 
        {
            if isCorrect && _isAnswerAlmost
            {
                return "Close enough!"
            }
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
                            Text(_userAnswer)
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
                            if let question = _currentQuestion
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
                        if let result = _matchResult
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
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .fill(AppColors.errorColor)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 440)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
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
        .onLongPressGesture(
            minimumDuration: 0,
            maximumDistance: .infinity,
            pressing: { pressing in
                _isPressed = pressing
            },
            perform: {}
        )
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
        if isWinningCell, let player = winningPlayer
        {
            return player.color.opacity(0.3)
        }
        else if _isPressed
        {
            return AppColors.ticTacToeCellHover
        }
        else
        {
            return AppColors.clear
        }
    }
    
    private var cellBorderColor: Color
    {
        if isWinningCell, let player = winningPlayer
        {
            return player.color
        }
        else
        {
            return AppColors.ticTacToeGridColor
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
            .foregroundStyle(isSecondary ? AppColors.secondaryText : AppColors.primaryText)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(isSecondary ? AppColors.clear : AppColors.buttonBackground)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .stroke(
                                isSecondary ? AppColors.borderColor : AppColors.clear,
                                lineWidth: 1
                            )
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

