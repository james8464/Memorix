import SwiftUI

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
    
    init()
    {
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
    let onBack: () -> Void
    @StateObject private var _gameEngine = TicTacToeGameEngine()
    @State private var _showGameOverAlert = false
    
    var body: some View
    {
        ZStack
        {
            AppColors.background
                .ignoresSafeArea()
            
            VStack(spacing: 30)
            {
                headerView
                gameBoardView
                gameStatusView
                controlButtonsView
            }
            .padding()
        }
        .onChange(of: _gameEngine.gameState)
        { _, newState in
            if newState != .playing
            {
                _showGameOverAlert = true
            }
        }
        .alert("Game Over", isPresented: $_showGameOverAlert)
        {
            Button("New Game")
            {
                _gameEngine.resetGame()
            }
        } message:
        {
            Text(gameOverMessage)
        }
    }
    
    // MARK: - View Components
    
    private var headerView: some View
    {
        VStack(spacing: 8)
        {
            Text("Tic Tac Toe")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(AppColors.primaryText)
            
            Text("Set: \(set.name)")
                .font(.headline)
                .foregroundStyle(AppColors.secondaryText)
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
                                _ = _gameEngine.makeMove(at: position)
                            }
                        )
                    }
                }
            }
        }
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
    
    private var controlButtonsView: some View
    {
        HStack(spacing: 16)
        {
            Button("New Game")
            {
                _gameEngine.resetGame()
            }
            .buttonStyle(TicTacToeButtonStyle())
            
            Button("Back")
            {
                onBack()
            }
            .buttonStyle(TicTacToeButtonStyle(isSecondary: true))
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
            return "Player \(_gameEngine.currentPlayer.rawValue)'s turn"
        case .won(let player, _):
            return "Player \(player.rawValue) wins!"
        case .draw:
            return "It's a draw!"
        }
    }
    
    private var gameOverMessage: String
    {
        switch _gameEngine.gameState
        {
        case .won(let player, _):
            return "Congratulations! Player \(player.rawValue) wins!"
        case .draw:
            return "The game ended in a draw. Good game!"
        case .playing:
            return ""
        }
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
        .frame(width: 80, height: 80)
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
