//
//  TicTacToeAI.swift
//  Memorix
//
//  Minimax AI with alpha-beta pruning and adaptive difficulty
//

import Foundation

/// Advanced AI engine for TicTacToe using minimax algorithm with alpha-beta pruning
class TicTacToeAIEngine {
    
    // MARK: - Properties
    
    /// Transposition table: board hash → (score, depth)
    private var transpositionCache: [String: TranspositionEntry] = [:]
    
    /// Statistics for debugging
    private(set) var lastPrunedCount: Int = 0
    private(set) var lastCacheHits: Int = 0
    private var nodesEvaluated: Int = 0
    
    /// Maximum search depth (stored at start of search for depth-adjusted scoring)
    private var maxDepth: Int = 0
    
    // MARK: - Public Interface
    
    /// Get the best move for the AI with adaptive difficulty
    func getBestMove(
        board: [[TicTacToeCellState]],
        depth: Int,
        tau: Double,
        player: TicTacToePlayer = .o
    ) -> TicTacToePosition {
        #if DEBUG_TTT
        print("🧠 AI ENGINE: Starting minimax with depth=\(depth) tau=\(tau)")
        #endif
        
        // Reset statistics
        lastPrunedCount = 0
        lastCacheHits = 0
        nodesEvaluated = 0
        
        // Store max depth for depth-adjusted scoring (prefers faster wins, delays losses)
        self.maxDepth = depth
        
        // Note: transpositionCache persists across moves within the same game
        // Call clearCache() at the start of each new game to reset it
        
        let emptyPositions = getEmptyPositions(board: board)
        #if DEBUG_TTT
        print("🧠 AI ENGINE: Found \(emptyPositions.count) empty positions")
        #endif
        
        guard !emptyPositions.isEmpty else {
            // Fallback: return first empty position (should never happen)
            #if DEBUG_TTT
            print("🧠 AI ENGINE: No empty positions, using fallback")
            #endif
            return TicTacToePosition(0, 0)
        }
        
        // PRIORITY 1: Take immediate winning moves
        for position in emptyPositions {
            var testBoard = board
            testBoard[position.row][position.column] = .occupied(player)
            if hasWon(board: testBoard, player: player) {
                #if DEBUG_TTT
                print("🎯 AI: Immediate win at (\(position.row),\(position.column))")
                #endif
                return position
            }
        }
        
        // PRIORITY 2: Block opponent's winning moves
        let opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
        for position in emptyPositions {
            var testBoard = board
            testBoard[position.row][position.column] = .occupied(opponent)
            if hasWon(board: testBoard, player: opponent) {
                #if DEBUG_TTT
                print("🛡️ AI: Blocking opponent win at (\(position.row),\(position.column))")
                #endif
                return position
            }
        }
        
        // PRIORITY 3: Use minimax for strategic moves
        #if DEBUG_TTT
        print("🧠 AI ENGINE: Using minimax for strategic evaluation")
        #endif
        
        // Evaluate all possible moves
        var movesWithScores: [(position: TicTacToePosition, score: Double)] = []
        
        for position in emptyPositions {
            var testBoard = board
            testBoard[position.row][position.column] = .occupied(player)
            
            let score = minimax(
                board: testBoard,
                depth: depth - 1,
                alpha: -Double.infinity,
                beta: Double.infinity,
                maximizing: false,
                player: player
            ).score
            
            movesWithScores.append((position: position, score: score))
        }
        
        // Sort moves by score (best first)
        movesWithScores.sort { $0.score > $1.score }
        
        #if DEBUG_TTT
        print("🧠 AI ENGINE: Evaluated \(nodesEvaluated) nodes, pruned \(lastPrunedCount), cache hits \(lastCacheHits)")
        print("🧠 AI ENGINE: All moves: \(movesWithScores.map { "(\($0.position.row),\($0.position.column)):\(String(format: "%.1f", $0.score))" }.joined(separator: " "))")
        #endif
        
        // Filter out terrible moves (losing positions) unless no choice
        let viableMoves = movesWithScores.filter { $0.score > -5.0 }
        let finalMoves = viableMoves.isEmpty ? movesWithScores : viableMoves
        
        #if DEBUG_TTT
        if viableMoves.isEmpty {
            print("⚠️ AI ENGINE: No viable moves (all losing), using best of bad options")
        } else {
            print("🧠 AI ENGINE: Viable moves (score > -5): \(finalMoves.prefix(3).map { "(\($0.position.row),\($0.position.column)):\(String(format: "%.1f", $0.score))" }.joined(separator: " "))")
        }
        #endif
        
        // Select move using temperature-based softmax
        let selectedPosition = selectMoveWithTemperature(moves: finalMoves, tau: tau)
        
        #if DEBUG_TTT
        if let selectedScore = movesWithScores.first(where: { $0.position == selectedPosition })?.score {
            print("🧠 AI ENGINE: Selected move: (\(selectedPosition.row),\(selectedPosition.column)) score=\(String(format: "%.1f", selectedScore))")
        }
        #endif
        
        return selectedPosition
    }
    
    /// Clear the transposition cache (call at start of each game)
    func clearCache() {
        transpositionCache.removeAll()
    }
    
    // MARK: - Minimax Algorithm
    
    /// Core minimax algorithm with alpha-beta pruning
    /// - Returns: (score, position) where score is from maximizing player's perspective
    private func minimax(
        board: [[TicTacToeCellState]],
        depth: Int,
        alpha: Double,
        beta: Double,
        maximizing: Bool,
        player: TicTacToePlayer
    ) -> (score: Double, position: TicTacToePosition?) {
        
        nodesEvaluated += 1
        
        // Check transposition cache
        let boardHash = hashBoard(board: board)
        if let cached = transpositionCache[boardHash], cached.depth >= depth {
            lastCacheHits += 1
            return (score: cached.score, position: nil)
        }
        
        // Check terminal states
        if let terminalScore = evaluateTerminal(board: board, player: player, depth: depth) {
            // Debug terminal state detection (only at shallow depths to avoid spam)
            if depth >= 3 {
                print("🔍 Terminal: score=\(terminalScore) depth=\(depth) maximizing=\(maximizing)")
            }
            return (score: terminalScore, position: nil)
        }
        
        // Depth limit reached - use static evaluation (heuristic for non-terminal positions)
        if depth == 0 {
            let heuristicScore = staticEvaluation(board: board, player: player)
            return (score: heuristicScore, position: nil)
        }
        
        let emptyPositions = getEmptyPositions(board: board)
        
        if emptyPositions.isEmpty {
            // Draw
            return (score: 0.0, position: nil)
        }
        
        var alpha = alpha
        var beta = beta
        
        if maximizing {
            // Maximizing player (AI)
            var maxScore = -Double.infinity
            var bestPosition: TicTacToePosition? = nil
            
            for position in emptyPositions {
                var testBoard = board
                testBoard[position.row][position.column] = .occupied(player)
                
                let score = minimax(
                    board: testBoard,
                    depth: depth - 1,
                    alpha: alpha,
                    beta: beta,
                    maximizing: false,
                    player: player
                ).score
                
                if score > maxScore {
                    maxScore = score
                    bestPosition = position
                }
                
                alpha = max(alpha, score)
                
                // Beta cutoff (alpha-beta pruning)
                if beta <= alpha {
                    lastPrunedCount += 1
                    break
                }
            }
            
            // Cache the result
            transpositionCache[boardHash] = TranspositionEntry(score: maxScore, depth: depth)
            
            return (score: maxScore, position: bestPosition)
        } else {
            // Minimizing player (human)
            var minScore = Double.infinity
            var bestPosition: TicTacToePosition? = nil
            
            let opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
            
            for position in emptyPositions {
                var testBoard = board
                testBoard[position.row][position.column] = .occupied(opponent)
                
                let score = minimax(
                    board: testBoard,
                    depth: depth - 1,
                    alpha: alpha,
                    beta: beta,
                    maximizing: true,
                    player: player
                ).score
                
                if score < minScore {
                    minScore = score
                    bestPosition = position
                }
                
                beta = min(beta, score)
                
                // Alpha cutoff (alpha-beta pruning)
                if beta <= alpha {
                    lastPrunedCount += 1
                    break
                }
            }
            
            // Cache the result
            transpositionCache[boardHash] = TranspositionEntry(score: minScore, depth: depth)
            
            return (score: minScore, position: bestPosition)
        }
    }
    
    // MARK: - Temperature-Based Move Selection
    
    /// Select a move using softmax with temperature parameter
    /// Lower tau → more deterministic (picks best move)
    /// Higher tau → more random (explores more)
    private func selectMoveWithTemperature(
        moves: [(position: TicTacToePosition, score: Double)],
        tau: Double
    ) -> TicTacToePosition {
        
        guard moves.count > 1, tau > 0.0 else {
            // Deterministic: return best move
            return moves.first?.position ?? TicTacToePosition(0, 0)
        }
        
        // Compute softmax probabilities: P(move) ∝ exp(score / tau)
        let expScores = moves.map { exp($0.score / tau) }
        let sumExp = expScores.reduce(0.0, +)
        let probabilities = expScores.map { $0 / sumExp }
        
        // Sample from probability distribution
        let random = Double.random(in: 0.0..<1.0)
        var cumulative = 0.0
        
        for (index, probability) in probabilities.enumerated() {
            cumulative += probability
            if random < cumulative {
                return moves[index].position
            }
        }
        
        // Fallback: return best move
        return moves.first?.position ?? TicTacToePosition(0, 0)
    }
    
    // MARK: - Board Evaluation
    
    /// Evaluate terminal board states with depth-adjusted scoring
    /// Returns nil if not terminal, otherwise score from AI's perspective
    /// Depth adjustment: Prefers winning quickly (higher score) and delays losses (less negative score)
    private func evaluateTerminal(board: [[TicTacToeCellState]], player: TicTacToePlayer, depth: Int) -> Double? {
        let opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
        
        // Check for AI win
        // Faster wins get higher scores: 10 - (maxDepth - depth)
        // e.g., depth=4 when maxDepth=4 → 10 - 0 = 10 (immediate win)
        //       depth=2 when maxDepth=4 → 10 - 2 = 8 (win in 2 moves)
        if hasWon(board: board, player: player) {
            return 10.0 - Double(maxDepth - depth)
        }
        
        // Check for opponent win
        // Delayed losses get less negative scores: -10 + (maxDepth - depth)
        // e.g., depth=2 when maxDepth=4 → -10 + 2 = -8 (loss delayed 2 moves)
        //       depth=4 when maxDepth=4 → -10 + 0 = -10 (immediate loss)
        if hasWon(board: board, player: opponent) {
            return -10.0 + Double(maxDepth - depth)
        }
        
        // Check for draw
        if isBoardFull(board: board) {
            return 0.0
        }
        
        // Not terminal
        return nil
    }
    
    /// Static evaluation for non-terminal positions (used only at depth cutoff)
    /// Returns a heuristic score based on potential winning lines
    /// +1 for each line where AI has 2 pieces and 1 empty
    /// -1 for each line where opponent has 2 pieces and 1 empty
    private func staticEvaluation(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Double {
        let opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
        let size = board.count
        var score = 0.0
        
        // Evaluate rows
        for row in 0..<size {
            let line = (0..<size).map { col in board[row][col] }
            score += evaluateLine(line, player: player, opponent: opponent)
        }
        
        // Evaluate columns
        for col in 0..<size {
            let line = (0..<size).map { row in board[row][col] }
            score += evaluateLine(line, player: player, opponent: opponent)
        }
        
        // Evaluate main diagonal
        let mainDiag = (0..<size).map { i in board[i][i] }
        score += evaluateLine(mainDiag, player: player, opponent: opponent)
        
        // Evaluate anti-diagonal
        let antiDiag = (0..<size).map { i in board[i][size - 1 - i] }
        score += evaluateLine(antiDiag, player: player, opponent: opponent)
        
        return score
    }
    
    /// Evaluate a single line (row/column/diagonal) for static evaluation
    /// Returns +1 if AI has 2 and 1 empty, -1 if opponent has 2 and 1 empty, 0 otherwise
    private func evaluateLine(_ line: [TicTacToeCellState], player: TicTacToePlayer, opponent: TicTacToePlayer) -> Double {
        var playerCount = 0
        var opponentCount = 0
        var emptyCount = 0
        
        for cell in line {
            switch cell {
            case .empty:
                emptyCount += 1
            case .occupied(let p):
                if p == player {
                    playerCount += 1
                } else {
                    opponentCount += 1
                }
            }
        }
        
        // AI has 2 pieces and 1 empty: potential win
        if playerCount == 2 && emptyCount == 1 && opponentCount == 0 {
            return 1.0
        }
        
        // Opponent has 2 pieces and 1 empty: must block
        if opponentCount == 2 && emptyCount == 1 && playerCount == 0 {
            return -1.0
        }
        
        return 0.0
    }
    
    /// Check if a player has won
    private func hasWon(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Bool {
        let size = board.count
        
        // Check rows
        for row in 0..<size {
            if (0..<size).allSatisfy({ col in
                if case .occupied(let p) = board[row][col] {
                    return p == player
                }
                return false
            }) {
                return true
            }
        }
        
        // Check columns
        for col in 0..<size {
            if (0..<size).allSatisfy({ row in
                if case .occupied(let p) = board[row][col] {
                    return p == player
                }
                return false
            }) {
                return true
            }
        }
        
        // Check main diagonal
        if (0..<size).allSatisfy({ i in
            if case .occupied(let p) = board[i][i] {
                return p == player
            }
            return false
        }) {
            return true
        }
        
        // Check anti-diagonal
        if (0..<size).allSatisfy({ i in
            if case .occupied(let p) = board[i][size - 1 - i] {
                return p == player
            }
            return false
        }) {
            return true
        }
        
        return false
    }
    
    /// Check if board is full
    private func isBoardFull(board: [[TicTacToeCellState]]) -> Bool {
        for row in board {
            for cell in row {
                if cell == .empty {
                    return false
                }
            }
        }
        return true
    }
    
    /// Get all empty positions on the board
    private func getEmptyPositions(board: [[TicTacToeCellState]]) -> [TicTacToePosition] {
        var positions: [TicTacToePosition] = []
        
        for row in 0..<board.count {
            for col in 0..<board[row].count {
                if board[row][col] == .empty {
                    positions.append(TicTacToePosition(row, col))
                }
            }
        }
        
        return positions
    }
    
    // MARK: - Board Hashing
    
    /// Create a hash string for the board state for transposition table
    private func hashBoard(board: [[TicTacToeCellState]]) -> String {
        var hash = ""
        for row in board {
            for cell in row {
                switch cell {
                case .empty:
                    hash += "_"
                case .occupied(.x):
                    hash += "X"
                case .occupied(.o):
                    hash += "O"
                }
            }
        }
        return hash
    }
}

