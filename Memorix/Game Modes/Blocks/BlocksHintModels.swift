import SwiftUI
import Foundation

// MARK: - Data Models for Hint System

/// Represents a potential block placement move
struct PlacementMove {
    let block: BlockShape
    let blockIndex: Int  // Which of the 3 available blocks (0, 1, or 2)
    let targetRow: Int
    let targetCol: Int
    let anchorRow: Int   // Which cell of the block is being placed at target
    let anchorCol: Int
    
    init(block: BlockShape, blockIndex: Int, targetRow: Int, targetCol: Int, anchorRow: Int, anchorCol: Int) {
        self.block = block
        self.blockIndex = blockIndex
        self.targetRow = targetRow
        self.targetCol = targetCol
        self.anchorRow = anchorRow
        self.anchorCol = anchorCol
    }
}

/// Represents a hint suggestion with move and reasoning
struct HintSuggestion {
    let move: PlacementMove
    let score: Double
    let reasoning: String  // For debugging/display
    
    init(move: PlacementMove, score: Double, reasoning: String) {
        self.move = move
        self.score = score
        self.reasoning = reasoning
    }
}

/// Manages board state for hint evaluation
class BoardState {
    private var grid: [[Color?]]
    private let gridSize = 10
    
    init(copying grid: [[Color?]]) {
        self.grid = grid.map { $0.map { $0 } }  // Deep copy
    }
    
    /// Check if a placement move is valid
    func canPlace(_ move: PlacementMove) -> Bool {
        for cell in move.block.cells {
            let targetRow = move.targetRow + (cell.row - move.anchorRow)
            let targetCol = move.targetCol + (cell.col - move.anchorCol)
            
            // Check bounds
            if targetRow >= gridSize || targetCol >= gridSize || targetRow < 0 || targetCol < 0 {
                return false
            }
            
            // Check if cell is already filled
            if grid[targetRow][targetCol] != nil {
                return false
            }
        }
        return true
    }
    
    /// Simulate placing a block and return new board state
    func simulatePlace(_ move: PlacementMove) -> BoardState {
        let newBoard = BoardState(copying: grid)
        
        for cell in move.block.cells {
            let targetRow = move.targetRow + (cell.row - move.anchorRow)
            let targetCol = move.targetCol + (cell.col - move.anchorCol)
            newBoard.grid[targetRow][targetCol] = move.block.color
        }
        
        return newBoard
    }
    
    /// Get the number of lines that would be cleared after this placement
    func getLineClearCount() -> Int {
        var linesToClear = 0
        
        // Check rows
        for row in 0..<gridSize {
            if (0..<gridSize).allSatisfy({ col in grid[row][col] != nil }) {
                linesToClear += 1
            }
        }
        
        // Check columns
        for col in 0..<gridSize {
            if (0..<gridSize).allSatisfy({ row in grid[row][col] != nil }) {
                linesToClear += 1
            }
        }
        
        return linesToClear
    }
    
    /// Get the number of empty spaces on the board
    func getEmptySpaces() -> Int {
        var emptyCount = 0
        for row in 0..<gridSize {
            for col in 0..<gridSize {
                if grid[row][col] == nil {
                    emptyCount += 1
                }
            }
        }
        return emptyCount
    }
    
    /// Count valid placements for remaining blocks
    func countValidPlacements(for blocks: [BlockShape?]) -> Int {
        var validPlacements = 0
        
        for block in blocks.compactMap({ $0 }) {
            for row in 0..<gridSize {
                for col in 0..<gridSize {
                    for cell in block.cells {
                        let move = PlacementMove(
                            block: block,
                            blockIndex: 0, // Not important for this count
                            targetRow: row,
                            targetCol: col,
                            anchorRow: cell.row,
                            anchorCol: cell.col
                        )
                        if canPlace(move) {
                            validPlacements += 1
                            break // Found at least one valid placement for this block
                        }
                    }
                }
            }
        }
        
        return validPlacements
    }
    
    /// Get the current grid (for debugging)
    func getGrid() -> [[Color?]] {
        return grid
    }
    
    /// Calculate space efficiency score based on contiguous empty areas
    func getSpaceEfficiencyScore() -> Double {
        var visited = Array(repeating: Array(repeating: false, count: gridSize), count: gridSize)
        var contiguousAreas: [Int] = []
        
        for row in 0..<gridSize {
            for col in 0..<gridSize {
                if grid[row][col] == nil && !visited[row][col] {
                    let areaSize = dfsEmptyArea(row: row, col: col, visited: &visited)
                    contiguousAreas.append(areaSize)
                }
            }
        }
        
        // Reward larger contiguous areas, penalize fragmentation
        let totalEmpty = contiguousAreas.reduce(0, +)
        if totalEmpty == 0 { return 0 }
        
        let averageArea = Double(totalEmpty) / Double(contiguousAreas.count)
        let fragmentationPenalty = Double(contiguousAreas.count) * 0.1
        let contiguousBonus = averageArea * 0.5
        
        return max(0, contiguousBonus - fragmentationPenalty)
    }
    
    /// Depth-first search to find contiguous empty area size
    private func dfsEmptyArea(row: Int, col: Int, visited: inout [[Bool]]) -> Int {
        if row < 0 || row >= gridSize || col < 0 || col >= gridSize || 
           visited[row][col] || grid[row][col] != nil {
            return 0
        }
        
        visited[row][col] = true
        var areaSize = 1
        
        // Check all 4 directions
        areaSize += dfsEmptyArea(row: row - 1, col: col, visited: &visited)
        areaSize += dfsEmptyArea(row: row + 1, col: col, visited: &visited)
        areaSize += dfsEmptyArea(row: row, col: col - 1, visited: &visited)
        areaSize += dfsEmptyArea(row: row, col: col + 1, visited: &visited)
        
        return areaSize
    }
}
