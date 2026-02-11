import SwiftUI


// single move for placing a block
struct PlacementMove //OBJECTIVE GM-3.1
{
    let block: BlockShape
    let blockIndex: Int
    let targetRow: Int
    let targetCol: Int
    let anchorRow: Int
    let anchorCol: Int
}

// hint output for the view layer
struct HintSuggestion
{
    let move: PlacementMove
    let score: Double
}

// lightweight board copy for hint scoring
class BoardState
{
    // grid uses nil for empty cells
    private var grid: [[Color?]]
    private let gridSize = 10

    // constructor
    init(copying grid: [[Color?]])
    {
        // deep copy so original grid is not changed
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

    // checks if a move can be placed
    func canPlace(_ move: PlacementMove) -> Bool
    {
        // anchor offsets used to line up the shape
        for _cell in move.block.cells
        {
            // offsets keep the shape anchored correctly
            let _rowOffset = _cell.row - move.anchorRow
            let _colOffset = _cell.col - move.anchorCol
            let _targetRow = move.targetRow + _rowOffset
            let _targetCol = move.targetCol + _colOffset

            // bounds check
            if _targetRow < 0 || _targetRow >= gridSize
            {
                return false
            }

            if _targetCol < 0 || _targetCol >= gridSize
            {
                return false
            }


            // must be empty
            if grid[_targetRow][_targetCol] != nil
            {
                return false
            }
        }
        return true
    }


    // simulates placing a move and returns a new board
    func simulatePlace(_ move: PlacementMove) -> BoardState
    {
        // new board is a copy so the original is unchanged
        let _newBoard = BoardState(copying: grid)

        // places each cell on the simulated grid
        for _cell in move.block.cells
        {
            let _rowOffset = _cell.row - move.anchorRow
            let _colOffset = _cell.col - move.anchorCol
            let _row = move.targetRow + _rowOffset
            let _col = move.targetCol + _colOffset

            // extra bounds guard
            if _row >= 0 && _row < gridSize && _col >= 0 && _col < gridSize
            {
                _newBoard.grid[_row][_col] = move.block.color
            }
        }

        return _newBoard
    }


    // counts how many lines are full
    func getLineClearCount() -> Int
    {
        var _cleared = 0

        // checks rows
        for _rowIndex in 0..<gridSize
        {
            var _rowFull = true
            for _colIndex in 0..<gridSize
            {
                if grid[_rowIndex][_colIndex] == nil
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

        // checks columns
        for _colIndex in 0..<gridSize
        {
            var _colFull = true
            for _rowIndex in 0..<gridSize
            {
                if grid[_rowIndex][_colIndex] == nil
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

    // counts empty cells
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

    // counts how many valid placements exist for the remaining blocks
    func countValidPlacements(for blocks: [BlockShape?]) -> Int
    {
        var _count = 0

        // removes nil blocks for simpler loops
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
            // counts each block at most once
            var _hasPlacement = false
            var _row = 0

            while _row < gridSize && !_hasPlacement
            {
                var _col = 0
                while _col < gridSize && !_hasPlacement
                {
                    var _cellIndex = 0
                    while _cellIndex < _block.cells.count && !_hasPlacement
                    {
                        // block index not needed for scoring
                        let _cell = _block.cells[_cellIndex]
                        let _testMove = PlacementMove(block: _block, blockIndex: 0, targetRow: _row, targetCol: _col, anchorRow: _cell.row, anchorCol: _cell.col)

                        if canPlace(_testMove)
                        {
                            _count += 1
                            _hasPlacement = true
                        }

                        _cellIndex += 1
                    }

                    _col += 1
                }

                _row += 1
            }
        }

        return _count
    }


    // debug helper for inspecting the grid
    func getGrid() -> [[Color?]]
    {
        return grid
    }

    // scores how fragmented the empty space is
    func getSpaceEfficiencyScore() -> Double
    {
        // tracks visited cells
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

        // stores sizes of each empty region
        var _areas: [Int] = []

        // finds connected empty areas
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

        // no empty space
        if _areas.isEmpty
        {
            return 0
        }

        // total empty cells
        var _totalEmpty = 0
        for _area in _areas
        {
            _totalEmpty += _area
        }

        if _totalEmpty <= 0
        {
            return 0
        }

        // prefers fewer larger areas
        let _areaCount = Double(_areas.count)
        let _totalEmptyDouble = Double(_totalEmpty)
        let _averageSize = _totalEmptyDouble / _areaCount

        // penalty gets bigger as fragmentation increases
        let _penalty = _areaCount * 0.1
        let _bonus = _averageSize * 0.5

        let _score = _bonus - _penalty

        // avoids negative scores
        if _score < 0
        {
            return 0
        }

        return _score
    }

    // dfs to get size of one empty area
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

        // marks visited
        visited[row][col] = true
        var _size = 1

        // checks 4 directions
        let _upSize = dfsEmptyArea(row: row - 1, col: col, visited: &visited)
        let _downSize = dfsEmptyArea(row: row + 1, col: col, visited: &visited)
        let _leftSize = dfsEmptyArea(row: row, col: col - 1, visited: &visited)
        let _rightSize = dfsEmptyArea(row: row, col: col + 1, visited: &visited)

        _size += _upSize
        _size += _downSize
        _size += _leftSize
        _size += _rightSize

        return _size
    }
}
