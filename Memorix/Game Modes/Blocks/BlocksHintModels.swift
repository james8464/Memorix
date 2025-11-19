import SwiftUI
import Foundation

// MARK: - Data Models for Hint System

// Represents where we're trying to place a block
struct PlacementMove {
    let block: BlockShape
    let blockIndex: Int  // 0, 1, or 2 - which block from the available set
    let targetRow: Int
    let targetCol: Int
    let anchorRow: Int   // the anchor point of the block shape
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

/// Hint suggestion with the move and why we think it's good
struct HintSuggestion {
    let move: PlacementMove
    let score: Double
    let reasoning: String  // mostly for debugging but could show to user
    
    init(move: PlacementMove, score: Double, reasoning: String) {
        self.move = move
        self.score = score
        self.reasoning = reasoning
    }
}

// Manages the board state when we're evaluating hints
class BoardState {
    private var grid: [[Color?]]
    private let gridSize = 10
    
    init(copying grid: [[Color?]]) {
        // need a deep copy so we don't mess with the original
        self.grid = grid.map { row in
            row.map { cell in cell }
        }
    }
    
    // Check if we can actually place this move
    func canPlace(_ move: PlacementMove) -> Bool {
        for cell in move.block.cells {
            let targetRow = move.targetRow + (cell.row - move.anchorRow)
            let targetCol = move.targetCol + (cell.col - move.anchorCol)
            
            // bounds check first
            guard targetRow >= 0, targetRow < gridSize else { return false }
            guard targetCol >= 0, targetCol < gridSize else { return false }
            
            // make sure it's empty
            if grid[targetRow][targetCol] != nil {
                return false
            }
        }
        return true
    }
    
    // Simulate what happens if we place this block
    func simulatePlace(_ move: PlacementMove) -> BoardState {
        let newBoard = BoardState(copying: grid)
        
        // place each cell of the block
        for cell in move.block.cells {
            let row = move.targetRow + (cell.row - move.anchorRow)
            let col = move.targetCol + (cell.col - move.anchorCol)
            
            // should be safe since we check canPlace first, but just in case
            if row >= 0 && row < gridSize && col >= 0 && col < gridSize {
                newBoard.grid[row][col] = move.block.color
            }
        }
        
        return newBoard
    }
    
    // How many lines would get cleared if we place here?
    func getLineClearCount() -> Int {
        var cleared = 0
        
        // check each row
        for i in 0..<gridSize {
            var rowFull = true
            for j in 0..<gridSize {
                if grid[i][j] == nil {
                    rowFull = false
                    break
                }
            }
            if rowFull {
                cleared += 1
            }
        }
        
        // now check columns
        for j in 0..<gridSize {
            var colFull = true
            for i in 0..<gridSize {
                if grid[i][j] == nil {
                    colFull = false
                    break
                }
            }
            if colFull {
                cleared += 1
            }
        }
        
        return cleared
    }
    
    // Count how many empty cells we have left
    func getEmptySpaces() -> Int {
        var count = 0
        for row in 0..<gridSize {
            for col in 0..<gridSize {
                if grid[row][col] == nil {
                    count += 1
                }
            }
        }
        return count
    }
    
    // Count how many valid placements exist for the remaining blocks
    // This helps us avoid moves that leave us stuck
    func countValidPlacements(for blocks: [BlockShape?]) -> Int {
        var count = 0
        
        let availableBlocks = blocks.compactMap { $0 }
        
        for block in availableBlocks {
            var foundOne = false
            
            // try each position
            for row in 0..<gridSize {
                for col in 0..<gridSize {
                    // try each anchor point
                    for cell in block.cells {
                        let testMove = PlacementMove(
                            block: block,
                            blockIndex: 0, // doesn't matter for counting
                            targetRow: row,
                            targetCol: col,
                            anchorRow: cell.row,
                            anchorCol: cell.col
                        )
                        
                        if canPlace(testMove) {
                            count += 1
                            foundOne = true
                            break
                        }
                    }
                    if foundOne { break }
                }
                if foundOne { break }
            }
        }
        
        return count
    }
    
    // mostly for debugging
    func getGrid() -> [[Color?]] {
        return grid
    }
    
    // Calculate how efficiently we're using space
    // Bigger contiguous empty areas = better, lots of small fragments = bad
    func getSpaceEfficiencyScore() -> Double {
        var visited = Array(repeating: Array(repeating: false, count: gridSize), count: gridSize)
        var areas: [Int] = []
        
        // find all contiguous empty areas
        for row in 0..<gridSize {
            for col in 0..<gridSize {
                if grid[row][col] == nil && !visited[row][col] {
                    let size = dfsEmptyArea(row: row, col: col, visited: &visited)
                    areas.append(size)
                }
            }
        }
        
        // if no empty space, score is 0
        guard !areas.isEmpty else { return 0 }
        
        let totalEmpty = areas.reduce(0, +)
        guard totalEmpty > 0 else { return 0 }
        
        // prefer fewer, larger areas over many small ones
        let avgSize = Double(totalEmpty) / Double(areas.count)
        let penalty = Double(areas.count) * 0.1  // more areas = more penalty
        let bonus = avgSize * 0.5
        
        let score = bonus - penalty
        return max(0, score)  // don't go negative
    }
    
    // DFS to find the size of a contiguous empty area
    private func dfsEmptyArea(row: Int, col: Int, visited: inout [[Bool]]) -> Int {
        // bounds check
        if row < 0 || row >= gridSize { return 0 }
        if col < 0 || col >= gridSize { return 0 }
        
        // already visited or not empty
        if visited[row][col] { return 0 }
        if grid[row][col] != nil { return 0 }
        
        visited[row][col] = true
        var size = 1
        
        // recurse in all 4 directions
        size += dfsEmptyArea(row: row - 1, col: col, visited: &visited)  // up
        size += dfsEmptyArea(row: row + 1, col: col, visited: &visited)  // down
        size += dfsEmptyArea(row: row, col: col - 1, visited: &visited)  // left
        size += dfsEmptyArea(row: row, col: col + 1, visited: &visited)  // right
        
        return size
    }
}
