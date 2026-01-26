import SwiftUI


struct PlacementMove
{
    let block: BlockShape
    let blockIndex: Int
    let targetRow: Int
    let targetCol: Int
    let anchorRow: Int
    let anchorCol: Int
}

struct HintSuggestion
{
    let move: PlacementMove
    let score: Double
}

class BoardState
{
    private var grid: [[Color?]]
    private let gridSize = 10
    
    init(copying grid: [[Color?]])
    {
        //deep copy so original grid is not changed
        var newGrid: [[Color?]] = []
        
        for row in grid
        {
            var newRow: [Color?] = []
            for cell in row
            {
                newRow.append(cell)
            }
            newGrid.append(newRow)
        }
        
        self.grid = newGrid
    }
    
    //check if a move can be placed
    func canPlace(_ move: PlacementMove) -> Bool
    {
        for cell in move.block.cells
        {
            let rowOffset = cell.row - move.anchorRow
            let colOffset = cell.col - move.anchorCol
            let targetRow = move.targetRow + rowOffset
            let targetCol = move.targetCol + colOffset
            
            //bounds check
            if targetRow < 0 || targetRow >= gridSize
            {
                return false
            }
            
            if targetCol < 0 || targetCol >= gridSize
            {
                return false
            }
            
            //must be empty
            if grid[targetRow][targetCol] != nil
            {
                return false
            }
        }
        return true
    }
    
    //simulate placing a move and return a new board
    func simulatePlace(_ move: PlacementMove) -> BoardState
    {
        let newBoard = BoardState(copying: grid)
        
        //place each cell
        for cell in move.block.cells
        {
            let rowOffset = cell.row - move.anchorRow
            let colOffset = cell.col - move.anchorCol
            let row = move.targetRow + rowOffset
            let col = move.targetCol + colOffset
            
            //extra safety check
            if row >= 0 && row < gridSize && col >= 0 && col < gridSize
            {
                newBoard.grid[row][col] = move.block.color
            }
        }
        
        return newBoard
    }
    
    //count how many lines are full
    func getLineClearCount() -> Int
    {
        var cleared = 0
        
        //check rows
        for i in 0..<gridSize
        {
            var rowFull = true
            for j in 0..<gridSize
            {
                if grid[i][j] == nil
                {
                    rowFull = false
                    break
                }
            }
            if rowFull
            {
                cleared += 1
            }
        }
        
        //check columns
        for j in 0..<gridSize
        {
            var colFull = true
            for i in 0..<gridSize
            {
                if grid[i][j] == nil
                {
                    colFull = false
                    break
                }
            }
            if colFull
            {
                cleared += 1
            }
        }
        
        return cleared
    }
    
    //count empty cells
    func getEmptySpaces() -> Int
    {
        var count = 0
        for row in 0..<gridSize
        {
            for col in 0..<gridSize
            {
                if grid[row][col] == nil
                {
                    count += 1
                }
            }
        }
        return count
    }
    
    //count how many valid placements exist for the remaining blocks
    func countValidPlacements(for blocks: [BlockShape?]) -> Int
    {
        var count = 0
        
        //remove nil blocks
        var availableBlocks: [BlockShape] = []
        for block in blocks
        {
            if let validBlock = block
            {
                availableBlocks.append(validBlock)
            }
        }
        
        for block in availableBlocks
        {
            var hasPlacement = false
            var row = 0

            while row < gridSize && !hasPlacement
            {
                var col = 0
                while col < gridSize && !hasPlacement
                {
                    var cellIndex = 0
                    while cellIndex < block.cells.count && !hasPlacement
                    {
                        let cell = block.cells[cellIndex]
                        let testMove = PlacementMove(
                            block: block,
                            blockIndex: 0,

                            //block index not needed for counting
                            targetRow: row,
                            targetCol: col,
                            anchorRow: cell.row,
                            anchorCol: cell.col
                        )

                        if canPlace(testMove)
                        {
                            count += 1
                            hasPlacement = true
                        }

                        cellIndex += 1
                    }

                    col += 1
                }

                row += 1
            }
        }
        
        return count
    }
    
    //debug helper for inspecting the grid
    func getGrid() -> [[Color?]]
    {
        return grid
    }
    
    //score how fragmented the empty space is
    func getSpaceEfficiencyScore() -> Double
    {
        //track visited cells
        var visited: [[Bool]] = []
        for _ in 0..<gridSize
        {
            var row: [Bool] = []
            for _ in 0..<gridSize
            {
                row.append(false)
            }
            visited.append(row)
        }
        
        var areas: [Int] = []
        
        //find connected empty areas
        for row in 0..<gridSize
        {
            for col in 0..<gridSize
            {
                if grid[row][col] == nil && !visited[row][col]
                {
                    let size = dfsEmptyArea(row: row, col: col, visited: &visited)
                    areas.append(size)
                }
            }
        }
        
        //no empty space
        if areas.isEmpty
        {
            return 0
        }
        
        //total empty cells
        var totalEmpty = 0
        for area in areas
        {
            totalEmpty += area
        }
        
        if totalEmpty <= 0
        {
            return 0
        }
        
        //prefer fewer larger areas
        let areaCount = Double(areas.count)
        let totalEmptyDouble = Double(totalEmpty)
        let avgSize = totalEmptyDouble / areaCount
        let penalty = areaCount * 0.1
        //more areas gives a larger penalty
        let bonus = avgSize * 0.5
        
        let score = bonus - penalty
        
        //dont go negative
        if score < 0
        {
            return 0
        }
        return score
    }
    
    //dfs to get size of one empty area
    private func dfsEmptyArea(row: Int, col: Int, visited: inout [[Bool]]) -> Int
    {
        //bounds check
        if row < 0 || row >= gridSize
        {
            return 0
        }
        if col < 0 || col >= gridSize
        {
            return 0
        }
        
        //already visited or not empty
        if visited[row][col]
        {
            return 0
        }
        if grid[row][col] != nil
        {
            return 0
        }
        
        //mark visited
        visited[row][col] = true
        var size = 1
        
        //check 4 directions
        let upSize = dfsEmptyArea(row: row - 1, col: col, visited: &visited)
        let downSize = dfsEmptyArea(row: row + 1, col: col, visited: &visited)
        let leftSize = dfsEmptyArea(row: row, col: col - 1, visited: &visited)
        let rightSize = dfsEmptyArea(row: row, col: col + 1, visited: &visited)
        
        size += upSize
        size += downSize
        size += leftSize
        size += rightSize
        
        return size
    }
}
