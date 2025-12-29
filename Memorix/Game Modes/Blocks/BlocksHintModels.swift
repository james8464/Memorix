// humanised

import SwiftUI
import Foundation

struct PlacementMove
{
    let block: BlockShape
    let blockIndex: Int
    let targetRow: Int
    let targetCol: Int
    let anchorRow: Int
    let anchorCol: Int
    
    init(block: BlockShape, blockIndex: Int, targetRow: Int, targetCol: Int, anchorRow: Int, anchorCol: Int)
    {
        self.block = block
        self.blockIndex = blockIndex
        self.targetRow = targetRow
        self.targetCol = targetCol
        self.anchorRow = anchorRow
        self.anchorCol = anchorCol
    }
}

struct HintSuggestion
{
    let move: PlacementMove
    let score: Double
    
    init(move: PlacementMove, score: Double)
    {
        self.move = move
        self.score = score
    }
}

class BoardState
{
    private var grid: [[Color?]]
    private let gridSize = 10
    
    init(copying grid: [[Color?]])
    {
        // deep copy to avoid mutating the original
        var _newGrid: [[Color?]] = []
        
        for _row in grid
        {
            var _newRow: [Color?] = []
            for _cell in _row
            {
                _newRow.append(_cell)
            }
            _newGrid.append(_newRow)
        }
        
        self.grid = _newGrid
    }
    
    // check if we can actually place this move
    func canPlace(_ move: PlacementMove) -> Bool
    {
        for _cell in move.block.cells
        {
            let _rowOffset = _cell.row - move.anchorRow
            let _colOffset = _cell.col - move.anchorCol
            let _targetRow = move.targetRow + _rowOffset
            let _targetCol = move.targetCol + _colOffset
            
            // bounds check first
            if _targetRow < 0 || _targetRow >= gridSize
            {
                return false
            }
            
            if _targetCol < 0 || _targetCol >= gridSize
            {
                return false
            }
            
            // make sure it's empty
            if grid[_targetRow][_targetCol] != nil
            {
                return false
            }
        }
        return true
    }
    
    // simulate what happens if we place this block
    func simulatePlace(_ move: PlacementMove) -> BoardState
    {
        let _newBoard = BoardState(copying: grid)
        
        // place each cell of the block
        for _cell in move.block.cells
        {
            let _rowOffset = _cell.row - move.anchorRow
            let _colOffset = _cell.col - move.anchorCol
            let _row = move.targetRow + _rowOffset
            let _col = move.targetCol + _colOffset
            
            // should be safe since we check canPlace first, but just in case
            if _row >= 0 && _row < gridSize && _col >= 0 && _col < gridSize
            {
                _newBoard.grid[_row][_col] = move.block.color
            }
        }
        
        return _newBoard
    }
    
    // how many lines would get cleared if we place here?
    func getLineClearCount() -> Int
    {
        var _cleared = 0
        
        // check each row
        for _i in 0..<gridSize
        {
            var _rowFull = true
            for _j in 0..<gridSize
            {
                if grid[_i][_j] == nil
                {
                    _rowFull = false
                    break
                }
            }
            if _rowFull
            {
                _cleared += 1
            }
        }
        
        // now check columns
        for _j in 0..<gridSize
        {
            var _colFull = true
            for _i in 0..<gridSize
            {
                if grid[_i][_j] == nil
                {
                    _colFull = false
                    break
                }
            }
            if _colFull
            {
                _cleared += 1
            }
        }
        
        return _cleared
    }
    
    // count how many empty cells we have left
    func getEmptySpaces() -> Int
    {
        var _count = 0
        for _row in 0..<gridSize
        {
            for _col in 0..<gridSize
            {
                if grid[_row][_col] == nil
                {
                    _count += 1
                }
            }
        }
        return _count
    }
    
    // count how many valid placements exist for the remaining blocks
    // this helps us avoid moves that leave us stuck
    func countValidPlacements(for blocks: [BlockShape?]) -> Int
    {
        var _count = 0
        
        // filter out nil blocks
        var _availableBlocks: [BlockShape] = []
        for _block in blocks
        {
            if let _validBlock = _block
            {
                _availableBlocks.append(_validBlock)
            }
        }
        
        for _block in _availableBlocks
        {
            var _foundOne = false
            
            // try each position
            for _row in 0..<gridSize
            {
                for _col in 0..<gridSize
                {
                    // try each anchor point
                    for _cell in _block.cells
                    {
                        let _testMove = PlacementMove(
                            block: _block,
                            blockIndex: 0, // doesn't matter for counting
                            targetRow: _row,
                            targetCol: _col,
                            anchorRow: _cell.row,
                            anchorCol: _cell.col
                        )
                        
                        if canPlace(_testMove)
                        {
                            _count += 1
                            _foundOne = true
                            break
                        }
                    }
                    if _foundOne
                    {
                        break
                    }
                }
                if _foundOne
                {
                    break
                }
            }
        }
        
        return _count
    }
    
    // mostly for debugging
    func getGrid() -> [[Color?]]
    {
        return grid
    }
    
    // calculate how efficiently we're using space
    // bigger contiguous empty areas = better, lots of small fragments = bad
    func getSpaceEfficiencyScore() -> Double
    {
        // create a visited array to track which cells we've checked
        var _visited: [[Bool]] = []
        for _ in 0..<gridSize
        {
            var _row: [Bool] = []
            for _ in 0..<gridSize
            {
                _row.append(false)
            }
            _visited.append(_row)
        }
        
        var _areas: [Int] = []
        
        // find all contiguous empty areas
        for _row in 0..<gridSize
        {
            for _col in 0..<gridSize
            {
                if grid[_row][_col] == nil && !_visited[_row][_col]
                {
                    let _size = dfsEmptyArea(row: _row, col: _col, visited: &_visited)
                    _areas.append(_size)
                }
            }
        }
        
        // if no empty space, score is 0
        if _areas.isEmpty
        {
            return 0
        }
        
        // add up all the empty areas
        var _totalEmpty = 0
        for _area in _areas
        {
            _totalEmpty += _area
        }
        
        if _totalEmpty <= 0
        {
            return 0
        }
        
        // prefer fewer, larger areas over many small ones
        let _areaCount = Double(_areas.count)
        let _totalEmptyDouble = Double(_totalEmpty)
        let _avgSize = _totalEmptyDouble / _areaCount
        let _penalty = _areaCount * 0.1  // more areas = more penalty
        let _bonus = _avgSize * 0.5
        
        let _score = _bonus - _penalty
        
        // don't go negative
        if _score < 0
        {
            return 0
        }
        return _score
    }
    
    // DFS to find the size of a contiguous empty area
    // this recursively checks all connected empty cells
    private func dfsEmptyArea(row: Int, col: Int, visited: inout [[Bool]]) -> Int
    {
        // bounds check
        if row < 0 || row >= gridSize
        {
            return 0
        }
        if col < 0 || col >= gridSize
        {
            return 0
        }
        
        // already visited or not empty
        if visited[row][col]
        {
            return 0
        }
        if grid[row][col] != nil
        {
            return 0
        }
        
        // mark this cell as visited
        visited[row][col] = true
        var _size = 1
        
        // recurse in all 4 directions
        let _upSize = dfsEmptyArea(row: row - 1, col: col, visited: &visited)  // up
        let _downSize = dfsEmptyArea(row: row + 1, col: col, visited: &visited)  // down
        let _leftSize = dfsEmptyArea(row: row, col: col - 1, visited: &visited)  // left
        let _rightSize = dfsEmptyArea(row: row, col: col + 1, visited: &visited)  // right
        
        _size += _upSize
        _size += _downSize
        _size += _leftSize
        _size += _rightSize
        
        return _size
    }
}
