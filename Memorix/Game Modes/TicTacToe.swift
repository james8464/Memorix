import SwiftUI
import Foundation
import SQLite3

// SQLite constant for transient data
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - Game Models

/// Represents a player in the Tic Tac Toe game
enum TicTacToePlayer: String, CaseIterable
{
    case x = "X"
    case o = "O"
    
    var color: Color
    {
        switch self
        {
        case .x:
            return AppColors.ticTacToeXColor
        case .o:
            return AppColors.ticTacToeOColor
        }
    }
    
    var indicatorColor: Color
    {
        switch self
        {
        case .x:
            return AppColors.ticTacToePlayerXIndicator
        case .o:
            return AppColors.ticTacToePlayerOIndicator
        }
    }
}

/// Represents a position on the game board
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

/// Represents the state of a single cell on the board
enum TicTacToeCellState: Equatable
{
    case empty
    case occupied(TicTacToePlayer)
}

/// Represents the current game state
enum TicTacToeGameState: Equatable
{
    case playing
    case won(TicTacToePlayer, [TicTacToePosition])
    case draw
}

// MARK: - Game Logic Classes

/// Manages the core game logic for Tic Tac Toe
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
    
    // MARK: - Public Interface
    
    var board: [[TicTacToeCellState]]
    {
        return _board
    }
    
    var currentPlayer: TicTacToePlayer
    {
        return _currentPlayer
    }
    
    var gameState: TicTacToeGameState
    {
        return _gameState
    }
    
    var moveCount: Int
    {
        return _moveCount
    }
    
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
    
    /// Attempts to make a move at the specified position
    func makeMove(at position: TicTacToePosition) -> Bool
    {
        guard isValidMove(at: position) else
        {
            return false
        }
        
        _board[position.row][position.column] = .occupied(_currentPlayer)
        _moveCount += 1
        
        checkGameState()
        
        if _gameState == .playing
        {
            switchPlayer()
            
            // AI move will be handled by the view
        }
        
        return true
    }
    
    /// Resets the game to initial state
    func resetGame()
    {
        _board = Array(
            repeating: Array(
                repeating: .empty,
                count: _boardSize
            ),
            count: _boardSize
        )
        _currentPlayer = .x
        _gameState = .playing
        _moveCount = 0
    }
    
    /// Sets the game mode (for initialization after creation)
    func setGameMode(_ gameMode: TicTacToeGameMode)
    {
        _gameMode = gameMode
    }
    
    /// Makes an AI move (simple strategy)
    func makeAIMove(gameMode: TicTacToeGameMode)
    {
        guard gameMode == .playerVsComputer && _currentPlayer == .o && _gameState == .playing else
        {
            return
        }
        
        let aiMove = getBestMove()
        _ = makeMove(at: aiMove)
    }
    
    /// Gets the best move for the AI using a simple strategy
    private func getBestMove() -> TicTacToePosition
    {
        // First, try to win
        if let winningMove = findWinningMove(for: .o)
        {
            return winningMove
        }
        
        // Then, try to block the player from winning
        if let blockingMove = findWinningMove(for: .x)
        {
            return blockingMove
        }
        
        // If center is available, take it
        if _board[1][1] == .empty
        {
            return TicTacToePosition(1, 1)
        }
        
        // Take any available corner
        let corners = [
            TicTacToePosition(0, 0), TicTacToePosition(0, 2),
            TicTacToePosition(2, 0), TicTacToePosition(2, 2)
        ]
        
        for corner in corners
        {
            if _board[corner.row][corner.column] == .empty
            {
                return corner
            }
        }
        
        // Take any available edge
        let edges = [
            TicTacToePosition(0, 1), TicTacToePosition(1, 0),
            TicTacToePosition(1, 2), TicTacToePosition(2, 1)
        ]
        
        for edge in edges
        {
            if _board[edge.row][edge.column] == .empty
            {
                return edge
            }
        }
        
        // Fallback (should never reach here in a valid game)
        return TicTacToePosition(0, 0)
    }
    
    /// Finds a winning move for the specified player
    private func findWinningMove(for player: TicTacToePlayer) -> TicTacToePosition?
    {
        // Check all possible lines
        let lines = [
            // Rows
            [TicTacToePosition(0, 0), TicTacToePosition(0, 1), TicTacToePosition(0, 2)],
            [TicTacToePosition(1, 0), TicTacToePosition(1, 1), TicTacToePosition(1, 2)],
            [TicTacToePosition(2, 0), TicTacToePosition(2, 1), TicTacToePosition(2, 2)],
            // Columns
            [TicTacToePosition(0, 0), TicTacToePosition(1, 0), TicTacToePosition(2, 0)],
            [TicTacToePosition(0, 1), TicTacToePosition(1, 1), TicTacToePosition(2, 1)],
            [TicTacToePosition(0, 2), TicTacToePosition(1, 2), TicTacToePosition(2, 2)],
            // Diagonals
            [TicTacToePosition(0, 0), TicTacToePosition(1, 1), TicTacToePosition(2, 2)],
            [TicTacToePosition(0, 2), TicTacToePosition(1, 1), TicTacToePosition(2, 0)]
        ]
        
        for line in lines
        {
            let playerCount = line.filter { position in
                if case .occupied(let p) = _board[position.row][position.column]
                {
                    return p == player
                }
                return false
            }.count
            
            let emptyCount = line.filter { position in
                return _board[position.row][position.column] == .empty
            }.count
            
            // If this line has 2 of the player's pieces and 1 empty, return the empty position
            if playerCount == 2 && emptyCount == 1
            {
                return line.first { position in
                    return _board[position.row][position.column] == .empty
                }
            }
        }
        
        return nil
    }
    
    // MARK: - Private Methods
    
    private func isValidMove(at position: TicTacToePosition) -> Bool
    {
        guard position.row >= 0 && position.row < _boardSize &&
              position.column >= 0 && position.column < _boardSize else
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
        if let winner = checkForWinner()
        {
            _gameState = .won(winner.player, winner.positions)
        }
        else if _moveCount >= _boardSize * _boardSize
        {
            _gameState = .draw
        }
    }
    
    private func checkForWinner() -> (player: TicTacToePlayer, positions: [TicTacToePosition])?
    {
        // Check rows
        for row in 0..<_boardSize
        {
            if let winner = checkLine(
                positions: (0..<_boardSize).map { TicTacToePosition(row, $0) }
            )
            {
                return winner
            }
        }
        
        // Check columns
        for column in 0..<_boardSize
        {
            if let winner = checkLine(
                positions: (0..<_boardSize).map { TicTacToePosition($0, column) }
            )
            {
                return winner
            }
        }
        
        // Check diagonals
        let diagonal1 = (0..<_boardSize).map { TicTacToePosition($0, $0) }
        if let winner = checkLine(positions: diagonal1)
        {
            return winner
        }
        
        let diagonal2 = (0..<_boardSize).map { TicTacToePosition($0, _boardSize - 1 - $0) }
        if let winner = checkLine(positions: diagonal2)
        {
            return winner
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

/// Main Tic Tac Toe game view
struct TicTacToeView: View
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
    @State private var _isWaitingForDelay = false
    @State private var _isAnimatingOut = false
    @State private var _isAnimatingIn = false
    @State private var _pendingMove: TicTacToePosition?
    
    // Database and session tracking state
    @State private var _sessionStarted = false
    @State private var _sessionUserId: Int? = nil
    @State private var _sessionSetId: Int? = nil
    @State private var _sessionEnded = false
    @State private var _gameStartTime: Date = Date()
    
    // Flashcard progress tracking
    private let _scheduler = SM2Scheduler()
    @State private var _database: OpaquePointer?
    @State private var _answeredQuestions: [(question: Flashcard, isCorrect: Bool)] = []
    
    init(set: FlashcardSet, gameMode: TicTacToeGameMode, onBack: @escaping () -> Void) {
        self.set = set
        self.gameMode = gameMode
        self.onBack = onBack
        self._gameEngine = TicTacToeGameEngine(gameMode: gameMode)
    }
    
    var body: some View
    {
        ZStack
        {
            AppColors.background
                .ignoresSafeArea()
            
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
                if _showQuestionPopup {
                    questionPopupView
                        .scaleEffect(_isAnimatingOut ? 0.8 : (_isAnimatingIn ? 1.0 : 0.8))
                        .opacity(_isAnimatingOut ? 0.0 : (_isAnimatingIn ? 1.0 : 0.0))
                        .animation(.easeInOut(duration: 0.3), value: _isAnimatingOut)
                        .animation(.easeOut(duration: 0.3), value: _isAnimatingIn)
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
            if _sessionStarted, !_sessionEnded, let userId = _sessionUserId, let setId = _sessionSetId
            {
                GameSessionTracker.shared.endSession(userId: userId, setId: setId, mode: .ticTacToe)
                _sessionEnded = true
            }
            
            // Close database connection
            if let database = _database
            {
                sqlite3_close(database)
                self._database = nil
            }
        }
    }
    
    // MARK: - View Components
    
    // MARK: - Top Bar
    private var topBar: some View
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
    
    private var gameBoardView: some View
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
            RoundedRectangle(cornerRadius: 16)
                .fill(AppColors.ticTacToeBoardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
        )
    }
    
    private var gameStatusView: some View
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
    ) -> some View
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
        guard let username = UserSession.currentUsername else { return [] }
        let root = DatabaseManager.userFolderURL(username: username)
        guard let setURL = AllDecksActions.findSetFileURL(named: set.name, under: root) else { return [] }
        guard let data = try? Data(contentsOf: setURL) else { return [] }
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else { return [] }
        guard let cardsAny = json["cards"] as? [Any] else { return [] }
        
        var cards: [Flashcard] = []
        for item in cardsAny {
            if let dict = item as? [String: Any] {
                let termKeys = ["term", "front", "question", "prompt"]
                let defKeys = ["definition", "back", "answer", "response"]
                if let term = termKeys.compactMap({ dict[$0] as? String }).first,
                   let def = defKeys.compactMap({ dict[$0] as? String }).first {
                    cards.append(Flashcard(term: term, definition: def))
                }
            }
        }
        return cards
    }
    
    // Get a random flashcard from the set
    private func getRandomFlashcard() -> Flashcard? 
    {
        let cards = loadCardsFromSet()
        guard !cards.isEmpty else { return nil }
        let randomIndex = Int.random(in: 0..<cards.count)
        return cards[randomIndex]
    }
    
    // Show the question popup
    private func displayQuestionPopup()
    {
        guard let question = getRandomFlashcard() else { return }
        _currentQuestion = question
        _userAnswer = ""
        _isAnswerCorrect = nil
        _isWaitingForDelay = false
        _isAnimatingOut = false
        _isAnimatingIn = false
        _showQuestionPopup = true
        
        // Start entrance animation
        withAnimation(.easeOut(duration: 0.3)) {
            _isAnimatingIn = true
        }
    }
    
    // Check if user's answer is correct
    private func checkAnswer() 
    {
        guard let question = _currentQuestion else { return }
        let userAnswerTrimmed = _userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        let correctAnswer = question.plainDefinition
        
        _isAnswerCorrect = userAnswerTrimmed.lowercased() == correctAnswer.lowercased()
        
        // Track the answered question for database updates
        // Only track Player X's questions in player vs player mode
        // In player vs computer mode, track all questions (since only Player X answers)
        let shouldTrackQuestion = (gameMode == .playerVsComputer) || 
                                 (gameMode == .playerVsPlayer && _gameEngine.currentPlayer == .x)
        
        if shouldTrackQuestion
        {
            _answeredQuestions.append((question: question, isCorrect: _isAnswerCorrect == true))
        }
        
        if _isAnswerCorrect == true 
        {
            // Correct answer - wait 0.5 seconds then animate out and make the move
            _isWaitingForDelay = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) 
            {
                // Start exit animation
                withAnimation(.easeInOut(duration: 0.3)) {
                    _isAnimatingOut = true
                }
                
                // Close popup and make the move after animation completes
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) 
                {
                    _showQuestionPopup = false
                    _isAnimatingOut = false
                    
                    // Make the pending move
                    if let pendingMove = _pendingMove
                    {
                        _ = _gameEngine.makeMove(at: pendingMove)
                        _pendingMove = nil
                        
                        // If it's now the AI's turn, make the AI move immediately
                        if gameMode == .playerVsComputer && _gameEngine.currentPlayer == .o && _gameEngine.gameState == .playing
                        {
                            _gameEngine.makeAIMove(gameMode: gameMode)
                        }
                    }
                    
                    _isWaitingForDelay = false
                }
            }
        } else {
            // Wrong answer - wait 1 second then automatically load new question
            _isWaitingForDelay = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) 
            {
                showNewQuestion()
                _isWaitingForDelay = false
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
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else 
        { 
            return 
        }
        self._database = db
        
        // Get user ID from UserSession
        if let username = UserSession.currentUsername 
        {
            _sessionUserId = SetPersistence.dbUserId(for: username, db: db)
        }
        
        // Get set ID from database
        var statement: OpaquePointer?
        let sql = "SELECT id FROM flashcard_sets WHERE name=? LIMIT 1;"
        
        if sqlite3_prepare_v2(_database, sql, -1, &statement, nil) == SQLITE_OK 
        {
            sqlite3_bind_text(statement, 1, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(statement) == SQLITE_ROW 
            {
                _sessionSetId = Int(sqlite3_column_int64(statement, 0))
            }
            sqlite3_finalize(statement)
        }
        
        // Start session tracking
        if let userId = _sessionUserId, let setId = _sessionSetId 
        {
            GameSessionTracker.shared.startSession(userId: userId, setId: setId, mode: .ticTacToe)
            _sessionStarted = true
            _gameStartTime = Date()
        }
    }
    
    // Ensure flashcard exists in database and return its ID
    private func ensureFlashcardId(for question: Flashcard) -> Int64?
    {
        guard let database = self._database else 
        {
            return nil
        }
        guard let sessionSetId = self._sessionSetId else 
        {
            return nil
        }
        
        var statement: OpaquePointer?
        
        // Get plain text versions for database operations
        let term = question.plainTerm
        let definition = question.plainDefinition
        
        guard !term.isEmpty, !definition.isEmpty else 
        {
            return nil
        }
        
        var flashcardId: Int64 = 0
        
        // First, try to find existing flashcard
        let findSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        if sqlite3_prepare_v2(database, findSQL, -1, &statement, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(statement, 1, Int64(sessionSetId))
            sqlite3_bind_text(statement, 2, (term as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 3, (definition as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(statement) == SQLITE_ROW 
            {
                flashcardId = sqlite3_column_int64(statement, 0)
            }
            sqlite3_finalize(statement)
        }
        
        // If not found, create new flashcard
        if flashcardId == 0 
        {
            let nextId = DatabaseManager.nextAvailableId(db: database, table: "flashcards") ?? 1
            let insertSQL = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            
            if sqlite3_prepare_v2(database, insertSQL, -1, &statement, nil) == SQLITE_OK 
            {
                sqlite3_bind_int64(statement, 1, sqlite3_int64(nextId))
                sqlite3_bind_int64(statement, 2, Int64(sessionSetId))
                sqlite3_bind_text(statement, 3, (term as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(statement, 4, (definition as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(statement) == SQLITE_DONE 
                {
                    flashcardId = sqlite3_int64(nextId)
                }
                sqlite3_finalize(statement)
            }
        }
        
        return flashcardId == 0 ? nil : flashcardId
    }
    
    // Commit all answered questions to the database
    private func commitAnsweredQuestions() 
    {
        guard let userId = _sessionUserId else { return }
        
        for (question, isCorrect) in _answeredQuestions 
        {
            let score: Score = isCorrect ? .good : .blackout
            let evaluation = Evaluation(score: score)
            
            if let flashcardId = ensureFlashcardId(for: question) 
            {
                _scheduler.updateProgress(for: Int(flashcardId), userId: userId, evaluation: evaluation)
            }
        }
        
        // Clear the answered questions array
        _answeredQuestions.removeAll()
    }
    
    // Finish the game and update database
    private func finishGame() 
    {
        // Commit all answered questions to the database
        commitAnsweredQuestions()
        
        // End session tracking
        if _sessionStarted, !_sessionEnded, let userId = _sessionUserId, let setId = _sessionSetId 
        {
            GameSessionTracker.shared.endSession(userId: userId, setId: setId, mode: .ticTacToe)
            _sessionEnded = true
        }
    }
    
    // MARK: - Question Popup UI
    
    private var questionPopupView: some View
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
                        
                        Text(question.plainTerm)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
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
                            TextField("Type your answer here...", text: $_userAnswer)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(answerFieldBackgroundColor)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .stroke(answerFieldBorderColor, lineWidth: 1.5)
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
                                HStack(spacing: 6) 
                                {
                                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(isCorrect ? AppColors.successColor : AppColors.errorColor)
                                    
                                    Text(isCorrect ? "Correct!" : "Not quite right")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(isCorrect ? AppColors.successColor : AppColors.errorColor)
                                }
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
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
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(submitButtonBackgroundColor)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(_isAnswerCorrect != nil || _isWaitingForDelay)
                            .opacity(_isAnswerCorrect == nil || _isWaitingForDelay ? 1.0 : 0.6)
                            .animation(.easeInOut(duration: 0.2), value: _isAnswerCorrect)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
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
            .frame(maxWidth: 420)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
    }
    
    // Helper computed properties for the popup
    private var answerFieldBackgroundColor: Color 
    {
        if let isCorrect = _isAnswerCorrect 
        {
            return isCorrect ? AppColors.successBackground : AppColors.errorBackground
        }
        return AppColors.inputBackground
    }
    
    private var answerFieldBorderColor: Color 
    {
        if let isCorrect = _isAnswerCorrect 
        {
            return isCorrect ? AppColors.successColor : AppColors.errorColor
        }
        return AppColors.subtleText
    }
    
    private var submitButtonBackgroundColor: Color 
    {
        if let isCorrect = _isAnswerCorrect 
        {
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
            return isCorrect ? "Correct!" : "Submit Answer"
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
}

/// Individual cell view for the Tic Tac Toe board
struct TicTacToeCellView: View
{
    let cellState: TicTacToeCellState
    let position: TicTacToePosition
    let isWinningCell: Bool
    let winningPlayer: TicTacToePlayer?
    let onTap: (TicTacToePosition) -> Void
    
    @State private var _isPressed = false
    
    var body: some View
    {
        ZStack
        {
            RoundedRectangle(cornerRadius: 8)
                .fill(cellBackgroundColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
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
    
    private var cellContent: some View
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

/// Custom button style for Tic Tac Toe game buttons
struct TicTacToeButtonStyle: ButtonStyle
{
    let isSecondary: Bool
    
    init(isSecondary: Bool = false)
    {
        self.isSecondary = isSecondary
    }
    
    func makeBody(configuration: Configuration) -> some View
    {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(isSecondary ? AppColors.secondaryText : AppColors.primaryText)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSecondary ? AppColors.clear : AppColors.buttonBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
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
