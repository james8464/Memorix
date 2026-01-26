
import SwiftUI

struct BoardView: View
{
    @Binding var grid: [[Color?]]
    @Binding var availableBlocks: [BlockShape?]

    var boardColor: Color
    var cellEmptyColor: Color
    var cellFilledColor: Color
    var onPlacementFailed: () -> Void
    @Binding var clearingCells: Set<GridPosition>
    @Binding var currentHint: HintSuggestion?
    var onBlockPlaced: () -> Void
    var onLinesCleared: (Int) -> Void
    var placementTracker: PlacementTracker

    private let boardCornerRadius: CGFloat = 16
    private let cellCornerRadius: CGFloat = 6

    private func isHintCell(row: Int, col: Int) -> Bool
    {
        guard let hint = currentHint else { return false }
        return hint.move.block.cells.contains
        {
            let targetRow = hint.move.targetRow + ($0.row - hint.move.anchorRow)
            let targetCol = hint.move.targetCol + ($0.col - hint.move.anchorCol)
            return targetRow == row && targetCol == col
        }
    }

    private func getHintColor() -> Color
    {
        currentHint?.move.block.color ?? Color.yellow
    }

    private func clearCompletedLines()
    {
        let _gridSize = 10

        let _rowsToClear = (0..<_gridSize).filter { _row in (0..<_gridSize).allSatisfy { _col in grid[_row][_col] != nil } }
        let _colsToClear = (0..<_gridSize).filter { _col in (0..<_gridSize).allSatisfy { _row in grid[_row][_col] != nil } }
        guard !_rowsToClear.isEmpty || !_colsToClear.isEmpty else { return }

        var cellsToClear: Set<GridPosition> = []
        _rowsToClear.forEach { _row in (0..<_gridSize).forEach { cellsToClear.insert(GridPosition(_row, $0)) } }
        _colsToClear.forEach { _col in (0..<_gridSize).forEach { cellsToClear.insert(GridPosition($0, _col)) } }
        clearingCells = cellsToClear

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3)
        {
            _rowsToClear.forEach { _row in (0..<_gridSize).forEach { grid[_row][$0] = nil } }
            _colsToClear.forEach { _col in (0..<_gridSize).forEach { grid[$0][_col] = nil } }
            clearingCells.removeAll()
            let _totalLinesCleared = _rowsToClear.count + _colsToClear.count
            GameStateManager.shared.clearLines(_totalLinesCleared)
            onLinesCleared(_totalLinesCleared)
        }
    }

    var body: some View
    {
        GeometryReader { geometry in
            // Make the board square and centered
            let side = min(geometry.size.width, geometry.size.height)
            let cellSpacing: CGFloat = 4
            let calculatedCellSize = (side - (CGFloat(10 + 1) * cellSpacing)) / CGFloat(10)
            let cellSize = max(calculatedCellSize, 35) // Match the block size (35px)

            ZStack
            {
                // Board background
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(boardColor)

                // Grid content
                VStack(spacing: cellSpacing)
                {
                    ForEach(0..<10, id: \.self) { row in
                        HStack(spacing: cellSpacing)
                        {
                            ForEach(0..<10, id: \.self) { col in
                                let cellColor = grid[row][col]
                                let isFilled = cellColor != nil
                                let isClearing = clearingCells.contains(GridPosition(row, col))
                                let isHint = isHintCell(row: row, col: col)
                                
                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                    .fill(isFilled ? (cellColor ?? cellFilledColor) : cellEmptyColor)
                                    .frame(width: cellSize, height: cellSize)
                                    .overlay(
                                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                            .stroke(AppColors.inputBorder, lineWidth: 1)
                                    )
                                    .overlay(
                                        // Hint highlighting overlay
                                        Group {
                                            if isHint {
                                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                    .fill(getHintColor().opacity(0.3))
                                                    .overlay(
                                                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                            .stroke(getHintColor(), lineWidth: 2)
                                                    )
                                                    .scaleEffect(1.05)
                                                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isHint)
                                            }
                                        }
                                    )
                                    .scaleEffect(isClearing ? 0.1 : (isHint ? 1.05 : 1.0))
                                    .opacity(isClearing ? 0.0 : 1.0)
                                    .animation(.easeInOut(duration: 0.3), value: isClearing)
                                    .animation(isHint ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .easeOut(duration: 0.2), value: isHint)
                                    .onDrop(of: ["public.text"], isTargeted: nil) { providers in
                                        return handleBlockDrop(providers: providers, targetRow: row, targetCol: col)
                                    }
                                    .accessibilityLabel("Cell (\(row), \(col))")
                                    .accessibilityValue(isFilled ? "Filled" : "Empty")
                            }
                        }
                    }
                }
                .padding(cellSpacing)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .aspectRatio(1, contentMode: .fit)
    }
    
    // Handle dropping a block on the grid
    private func handleBlockDrop(providers: [NSItemProvider], targetRow: Int, targetCol: Int) -> Bool
    {
        guard let provider = providers.first else { return false }

        _ = provider.loadObject(ofClass: String.self)
        {
            str, _ in
            guard let payload = str else { return }
            let parts = payload.split(separator: ":")
            guard parts.count == 5,
                  parts[0] == "block",
                  let draggedBlockId = UUID(uuidString: String(parts[1])),
                  let draggedSubRow = Int(parts[3]),
                  let draggedSubCol = Int(parts[4]),
                  let blockIndex = availableBlocks.firstIndex(where: { $0?.id == draggedBlockId }),
                  let block = availableBlocks[blockIndex]
            else { return }

            if canPlaceBlock(block: block, targetRow: targetRow, targetCol: targetCol, draggedSubRow: draggedSubRow, draggedSubCol: draggedSubCol)
            {
                DispatchQueue.main.async
                {
                    placeBlock(block: block, targetRow: targetRow, targetCol: targetCol, draggedSubRow: draggedSubRow, draggedSubCol: draggedSubCol)
                    block.cells.forEach
                    {
                        let finalRow = targetRow + ($0.row - draggedSubRow)
                        let finalCol = targetCol + ($0.col - draggedSubCol)
                        placementTracker.recordPlacement(row: finalRow, col: finalCol, blockType: block.shapeType)
                    }
                    GameStateManager.shared.placePiece(block)
                    Sound.blockPlaced()
                    clearCompletedLines()
                    availableBlocks[blockIndex] = nil
                    onBlockPlaced()
                }
            }
            else
            {
                DispatchQueue.main.async { onPlacementFailed() }
            }
        }
        return true
    }

    private func canPlaceBlock(block: BlockShape, targetRow: Int, targetCol: Int, draggedSubRow: Int, draggedSubCol: Int) -> Bool
    {
        for cell in block.cells
        {
            let targetRowForCell = targetRow + (cell.row - draggedSubRow)
            let targetColForCell = targetCol + (cell.col - draggedSubCol)
            if !(0..<10).contains(targetRowForCell) || !(0..<10).contains(targetColForCell) { return false }
            if grid[targetRowForCell][targetColForCell] != nil { return false }
        }
        return true
    }

    private func placeBlock(block: BlockShape, targetRow: Int, targetCol: Int, draggedSubRow: Int, draggedSubCol: Int)
    {
        block.cells.forEach
        {
            let targetRowForCell = targetRow + ($0.row - draggedSubRow)
            let targetColForCell = targetCol + ($0.col - draggedSubCol)
            grid[targetRowForCell][targetColForCell] = block.color
        }
    }
}

struct DragPreviewShape: View {
    let block: BlockShape
    let cellCornerRadius: CGFloat
    
    var body: some View {
        let cellSize: CGFloat = 35
        let spacing: CGFloat = 2
        let minRow = block.cells.map(\.row).min() ?? 0
        let maxRow = block.cells.map(\.row).max() ?? 0
        let minCol = block.cells.map(\.col).min() ?? 0
        let maxCol = block.cells.map(\.col).max() ?? 0
        let shapeWidth = CGFloat(maxCol - minCol + 1) * cellSize + CGFloat(maxCol - minCol) * spacing
        let shapeHeight = CGFloat(maxRow - minRow + 1) * cellSize + CGFloat(maxRow - minRow) * spacing

        ZStack
        {
            ForEach(block.cells, id: \.self) { cell in
                let relativeRow = cell.row - minRow
                let relativeCol = cell.col - minCol

                ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                    .fill(block.color)
                    .frame(width: cellSize, height: cellSize)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                    )
                    .position(
                        x: CGFloat(relativeCol) * (cellSize + spacing) + cellSize / 2,
                        y: CGFloat(relativeRow) * (cellSize + spacing) + cellSize / 2
                    )
            }
        }
        .frame(width: shapeWidth, height: shapeHeight)
        .opacity(0.8) // Slightly transparent during drag
    }
}

struct BlockShapeView: View {
    let block: BlockShape
    let cellCornerRadius: CGFloat
    let isHintBlock: Bool
    
    var body: some View {
        GeometryReader { geometry in
            let cellSize: CGFloat = 35
            let spacing: CGFloat = 2
            let minRow = block.cells.map(\.row).min() ?? 0
            let maxRow = block.cells.map(\.row).max() ?? 0
            let minCol = block.cells.map(\.col).min() ?? 0
            let maxCol = block.cells.map(\.col).max() ?? 0
            let shapeWidth = CGFloat(maxCol - minCol + 1) * cellSize + CGFloat(maxCol - minCol) * spacing
            let shapeHeight = CGFloat(maxRow - minRow + 1) * cellSize + CGFloat(maxRow - minRow) * spacing

            ZStack
            {
                ForEach(block.cells, id: \.self) { cell in
                    let relativeRow = cell.row - minRow
                    let relativeCol = cell.col - minCol

                    ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                        .fill(block.color)
                        .frame(width: cellSize, height: cellSize)
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                        .overlay(
                            // Hint highlighting for suggested block
                            Group {
                                if isHintBlock {
                                    ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                                        .fill(block.color.opacity(0.2))
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                                                .stroke(block.color, lineWidth: 2)
                                        )
                                        .scaleEffect(1.1)
                                        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isHintBlock)
                                }
                            }
                        )
                        .scaleEffect(isHintBlock ? 1.05 : 1.0)
                        .animation(isHintBlock ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .easeOut(duration: 0.2), value: isHintBlock)
                        .position(
                            x: CGFloat(relativeCol) * (cellSize + spacing) + cellSize / 2,
                            y: CGFloat(relativeRow) * (cellSize + spacing) + cellSize / 2
                        )
                        // Make each sub-cell draggable and encode which sub-cell was dragged
                        .draggable("block:\(block.id.uuidString):\(block.dragPayload):\(relativeRow):\(relativeCol)")
                        {
                            // Custom drag preview showing the entire shape
                            DragPreviewShape(block: block, cellCornerRadius: cellCornerRadius)
                        }
                }
            }
            .frame(width: shapeWidth, height: shapeHeight)
            .accessibilityLabel("Draggable \(block.dragPayload)")
        }
        .frame(minWidth: 75, minHeight: 50) // Increased minimum width to accommodate larger shapes
    }
}

struct BlockHolder: View {
    var cellCornerRadius: CGFloat
    @Binding var availableBlocks: [BlockShape?]
    @Binding var shake: Bool
    @Binding var currentHint: HintSuggestion?

    var body: some View {
        // Keep spacing symmetric under the board (520pt wide)
        let holderWidth: CGFloat = 520
        let holderHeight: CGFloat = 90
        let slotSpacing: CGFloat = 120 // spacing between slot centers

        HStack(spacing: slotSpacing) {
            // Left slot
            Group {
                if let block = availableBlocks[0] {
                    BlockShapeView(
                        block: block,
                        cellCornerRadius: cellCornerRadius,
                        isHintBlock: currentHint?.move.blockIndex == 0
                    )
                } else {
                    Color.clear.frame(minWidth: 75, minHeight: 50)
                }
            }
            .frame(maxWidth: .infinity)

            // Middle slot (anchored to center of holder)
            Group {
                if let block = availableBlocks[1] {
                    BlockShapeView(
                        block: block,
                        cellCornerRadius: cellCornerRadius,
                        isHintBlock: currentHint?.move.blockIndex == 1
                    )
                } else {
                    Color.clear.frame(minWidth: 75, minHeight: 50)
                }
            }
            .frame(maxWidth: .infinity)

            // Right slot
            Group {
                if let block = availableBlocks[2] {
                    BlockShapeView(
                        block: block,
                        cellCornerRadius: cellCornerRadius,
                        isHintBlock: currentHint?.move.blockIndex == 2
                    )
                } else {
                    Color.clear.frame(minWidth: 75, minHeight: 50)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(width: holderWidth, height: holderHeight) // Fix the container size so positions match the board
        .padding(.vertical, 6)
        .offset(x: shake ? -5 : 0)
        .animation(.easeInOut(duration: 0.1).repeatCount(3, autoreverses: true), value: shake)
        .onChange(of: shake) { _, newValue in
            if newValue {
                // Reset shake after animation completes
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    shake = false
                }
            }
        }
    }
}


