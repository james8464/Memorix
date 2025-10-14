import SwiftUI

// MARK: - Color System

// Available colors for block shapes
private let blockColors: [Color] = [
    .blue,
    .green,
    .orange,
    .purple,
    .red,
    .pink,
    .cyan,
    .mint,
    .indigo,
    .teal
]

// Function to get a random color for blocks
private func getRandomBlockColor() -> Color {
    return blockColors.randomElement() ?? .blue
}

// MARK: - Block Shape Classes

// Protocol for all block shapes
protocol BlockShape {
    var id: UUID { get }
    var cells: [BlockCell] { get }
    var dragPayload: String { get }
    var color: Color { get }
    var shapeType: BlockShapeType { get }
}

// Enum to define all possible block shape types
enum BlockShapeType: String, CaseIterable {
    case single = "block1"
    case twoHorizontal = "block2"
    case threeHorizontal = "block3"
    case fourHorizontal = "block4"
    case fiveHorizontal = "block5"
    case lShape = "block6"
    case tShape = "block7"
    case square = "block8"
    case zShape = "block9"
    case plusShape = "block10"
    case corner = "block11"
    case step = "block12"
    
    var description: String {
        switch self {
        case .single: return "Single square block"
        case .twoHorizontal: return "Two-block shape (2x1 horizontal)"
        case .threeHorizontal: return "Three-block line (3x1 horizontal)"
        case .fourHorizontal: return "Four-block line (4x1 horizontal)"
        case .fiveHorizontal: return "Five-block line (5x1 horizontal)"
        case .lShape: return "L-shape (3 blocks)"
        case .tShape: return "T-shape (4 blocks)"
        case .square: return "2x2 square (4 blocks)"
        case .zShape: return "Z-shape (4 blocks)"
        case .plusShape: return "Plus-shape (5 blocks)"
        case .corner: return "Corner shape (3 blocks)"
        case .step: return "Step shape (3 blocks)"
        }
    }
}

// Represents a single cell within a block shape
struct BlockCell: Equatable, Hashable {
    let row: Int
    let col: Int
    
    init(_ row: Int, _ col: Int) {
        self.row = row
        self.col = col
    }
}

// Represents a position in the grid for animation tracking
struct GridPosition: Equatable, Hashable {
    let row: Int
    let col: Int
    
    init(_ row: Int, _ col: Int) {
        self.row = row
        self.col = col
    }
}

// MARK: - Block Shape Classes
/*
Block1: Single square block
Block2: Two-block shape (2x1 horizontal)
Block3: Three-block line (3x1 horizontal)
Block4: Four-block line (4x1 horizontal)
Block5: Five-block line (5x1 horizontal)
Block6: L-shape (3 blocks)
Block7: T-shape (4 blocks)
Block8: 2x2 square (4 blocks)
Block9: Z-shape (4 blocks)
Block10: Plus-shape (5 blocks)
Block11: Corner shape (3 blocks)
Block12: Step shape (3 blocks)
*/


// Base class implementing common functionality
class BaseBlockShape: BlockShape {
    let id = UUID()
    let color: Color
    let shapeType: BlockShapeType
    
    // Abstract property - must be overridden by subclasses
    var cells: [BlockCell] {
        fatalError("Subclasses must implement cells")
    }
    
    var dragPayload: String {
        return shapeType.rawValue
    }
    
    init(shapeType: BlockShapeType) {
        self.shapeType = shapeType
        self.color = getRandomBlockColor()
    }
}

// MARK: - Concrete Block Shape Classes

// Single square block
class SingleBlock: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0)]
    }
    
    init() {
        super.init(shapeType: .single)
    }
}

// Two-block shape (2x1 horizontal)
class TwoBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(0, 1)]
    }
    
    init() {
        super.init(shapeType: .twoHorizontal)
    }
}

// Three-block line (3x1 horizontal)
class ThreeBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
    }
    
    init() {
        super.init(shapeType: .threeHorizontal)
    }
}

// Four-block line (4x1 horizontal)
class FourBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
    }
    
    init() {
        super.init(shapeType: .fourHorizontal)
    }
}

// Five-block line (5x1 horizontal)
class FiveBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
    }
    
    init() {
        super.init(shapeType: .fiveHorizontal)
    }
}

// L-shape (3 blocks)
class LBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() {
        super.init(shapeType: .lShape)
    }
}

// T-shape (4 blocks)
class TBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init() {
        super.init(shapeType: .tShape)
    }
}

// 2x2 square (4 blocks)
class SquareBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() {
        super.init(shapeType: .square)
    }
}

// Z-shape (4 blocks)
class ZBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init() {
        super.init(shapeType: .zShape)
    }
}

// Plus-shape (5 blocks)
class PlusBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
    }
    
    init() {
        super.init(shapeType: .plusShape)
    }
}

// Corner shape (3 blocks)
class CornerBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
    }
    
    init() {
        super.init(shapeType: .corner)
    }
}

// Step shape (3 blocks)
class StepBlockShape: BaseBlockShape {
    override var cells: [BlockCell] {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() {
        super.init(shapeType: .step)
    }
}

// MARK: - Factory Pattern for Block Creation

// Factory class for creating block shapes
class BlockShapeFactory {
    static let shared = BlockShapeFactory()
    
    private init() {}
    
    // Factory method to create a block shape from type
    func createBlock(ofType type: BlockShapeType) -> BlockShape {
        switch type {
        case .single:
            return SingleBlock()
        case .twoHorizontal:
            return TwoBlockShape()
        case .threeHorizontal:
            return ThreeBlockShape()
        case .fourHorizontal:
            return FourBlockShape()
        case .fiveHorizontal:
            return FiveBlockShape()
        case .lShape:
            return LBlockShape()
        case .tShape:
            return TBlockShape()
        case .square:
            return SquareBlockShape()
        case .zShape:
            return ZBlockShape()
        case .plusShape:
            return PlusBlockShape()
        case .corner:
            return CornerBlockShape()
        case .step:
            return StepBlockShape()
        }
    }
    
    // Generate random block shapes using factory
    func generateRandomBlocks(count: Int = 3) -> [BlockShape] {
        let availableTypes = BlockShapeType.allCases
        let selectedTypes = Array(availableTypes.shuffled().prefix(count))
        
        return selectedTypes.map { createBlock(ofType: $0) }
    }
}

// MARK: - Game State Management

// Game state manager using Singleton pattern
class GameStateManager: ObservableObject {
    static let shared = GameStateManager()
    
    private init() {}
    
    @Published private var score: Int = 0
    private var linesCleared: Int = 0
    
    func getScore() -> Int { return score }
    func getLinesCleared() -> Int { return linesCleared }
    
    func addScore(_ points: Int) {
        score += points
    }
    
    // Add points for placing a piece (1 point per square)
    func placePiece(_ block: BlockShape) {
        addScore(block.cells.count)
    }
    
    // Add points for clearing lines (10 points per line)
    func clearLines(_ count: Int) {
        linesCleared += count
        addScore(count * 10)
    }
    
    func reset() {
        score = 0
        linesCleared = 0
    }
}

struct BlocksView: View {
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    
    // Simple 10x10 grid. Each cell stores a Color (nil = empty, Color = filled)
    @State private var grid: [[Color?]] = Array(repeating: Array(repeating: nil, count: 10), count: 10)
    @State private var availableBlocks: [BlockShape?] = Array(repeating: nil, count: 3)
    @State private var shakeBlockHolder = false
    @State private var clearingCells: Set<GridPosition> = []
    @StateObject private var gameState = GameStateManager.shared

    // Basic colors that feel at home on macOS and match a calm, neutral palette
    private var _backgroundColor: Color { (AppColors.background as Color? ?? Color.black.opacity(0.95)) }
    private var _boardColor: Color { Color.white.opacity(0.06) }
    private var _cellEmptyColor: Color { Color.white.opacity(0.04) }
    private var _cellFilledColor: Color { .accentColor }

    // Function to generate new blocks when current ones are used up
    private func generateNewBlocks() {
        // Check if all slots are empty
        if availableBlocks.allSatisfy({ $0 == nil }) {
            let newBlocks = BlockShapeFactory.shared.generateRandomBlocks()
            for (index, block) in newBlocks.enumerated() {
                if index < availableBlocks.count {
                    availableBlocks[index] = block
                }
            }
        }
    }
    
    var body: some View {
        ZStack {
            _backgroundColor.ignoresSafeArea()

            VStack(spacing: 18) {
                // Top bar with back button and set name (exact same as FlashcardReview)
                HStack(spacing: 12) {
                    Button(action: { if let onBack { onBack() } else { dismiss() } }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    Text(set.name)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("Score: \(gameState.getScore())")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 10))
                        )
                }

                Spacer(minLength: 8)

                // Centered board - made bigger
                BoardView(grid: $grid,
                          availableBlocks: $availableBlocks,
                          boardColor: _boardColor,
                          cellEmptyColor: _cellEmptyColor,
                          cellFilledColor: _cellFilledColor,
                          onBlocksUsed: generateNewBlocks,
                          onPlacementFailed: { shakeBlockHolder = true },
                          clearingCells: $clearingCells)
                    .frame(width: 520, height: 520) // Fixed width/height so holder centers under board
                    .padding(.horizontal, 0)

                BlockHolder(cellCornerRadius: 6, availableBlocks: $availableBlocks, shake: $shakeBlockHolder)
                    .padding(.top, 8)
                    .frame(width: 520) // Match the board width exactly for proper alignment

                Spacer(minLength: 8)
            }
            .padding(20)
        }
        .navigationTitle("Blocks")
        .onAppear {
            // Initialize blocks when view appears
            if availableBlocks.allSatisfy({ $0 == nil }) {
                generateNewBlocks()
            }
        }
    }
}

// A simple, beginner-friendly board view that draws a 10x10 grid
struct BoardView: View {
    @Binding var grid: [[Color?]]
    @Binding var availableBlocks: [BlockShape?]

    var boardColor: Color
    var cellEmptyColor: Color
    var cellFilledColor: Color
    var onBlocksUsed: () -> Void
    var onPlacementFailed: () -> Void
    @Binding var clearingCells: Set<GridPosition>

    // Rounded corners to match HIG and the rest of the app
    private let _boardCornerRadius: CGFloat = 16
    private let _cellCornerRadius: CGFloat = 6

    // Clears any row or column that is fully filled (no nils) with animation
    private func clearCompletedLines() {
        let _size = 10

        // Track rows and columns to clear
        var _rowsToClear: [Int] = []
        var _colsToClear: [Int] = []

        // Check rows
        for r in 0..<_size {
            var _isFull = true
            for c in 0..<_size {
                if grid[r][c] == nil {
                    _isFull = false
                    break
                }
            }
            if _isFull { _rowsToClear.append(r) }
        }

        // Check columns
        for c in 0..<_size {
            var _isFull = true
            for r in 0..<_size {
                if grid[r][c] == nil {
                    _isFull = false
                    break
                }
            }
            if _isFull { _colsToClear.append(c) }
        }

        // If there are lines to clear, animate them
        if !_rowsToClear.isEmpty || !_colsToClear.isEmpty {
            // Mark cells for clearing animation
            var _cellsToClear: Set<GridPosition> = []
            
            // Add row cells
            for r in _rowsToClear {
                for c in 0..<_size {
                    _cellsToClear.insert(GridPosition(r, c))
                }
            }
            
            // Add column cells
            for c in _colsToClear {
                for r in 0..<_size {
                    _cellsToClear.insert(GridPosition(r, c))
                }
            }
            
            // Start animation
            clearingCells = _cellsToClear
            
            // Clear the cells after animation delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                // Clear rows
                for r in _rowsToClear {
                    for c in 0..<_size {
                        grid[r][c] = nil
                    }
                }

                // Clear columns
                for c in _colsToClear {
                    for r in 0..<_size {
                        grid[r][c] = nil
                    }
                }
                
                // Remove from clearing set
                clearingCells.removeAll()
                
                // Update score through game state manager
                let _totalLinesCleared = _rowsToClear.count + _colsToClear.count
                GameStateManager.shared.clearLines(_totalLinesCleared)
            }
        }
    }

    var body: some View {
        GeometryReader { _proxy in
            // Make the board square and centered
            let _side = min(_proxy.size.width, _proxy.size.height)
            let _cellSpacing: CGFloat = 4
            let _columns = 10
            let _rows = 10
            let _calculatedCellSize = (_side - (CGFloat(_columns + 1) * _cellSpacing)) / CGFloat(_columns)
            let _cellSize = max(_calculatedCellSize, 35) // Match the block size (35px)

            ZStack {
                // Board background
                RoundedRectangle(cornerRadius: _boardCornerRadius, style: .continuous)
                    .fill(boardColor)

                // Grid content
                VStack(spacing: _cellSpacing) {
                    ForEach(0..<_rows, id: \.self) { _row in
                        HStack(spacing: _cellSpacing) {
                            ForEach(0..<_columns, id: \.self) { _col in
                                let _cellColor = grid[_row][_col]
                                let _isFilled = _cellColor != nil
                                let _isClearing = clearingCells.contains(GridPosition(_row, _col))
                                
                                RoundedRectangle(cornerRadius: _cellCornerRadius, style: .continuous)
                                    .fill(_isFilled ? (_cellColor ?? cellFilledColor) : cellEmptyColor)
                                    .frame(width: _cellSize, height: _cellSize)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: _cellCornerRadius, style: .continuous)
                                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                                    )
                                    .scaleEffect(_isClearing ? 0.1 : 1.0)
                                    .opacity(_isClearing ? 0.0 : 1.0)
                                    .animation(.easeInOut(duration: 0.3), value: _isClearing)
                                    .onDrop(of: ["public.text"], isTargeted: nil) { providers in
                                        // Accept block shape payloads
                                        if let provider = providers.first {
                                            _ = provider.loadObject(ofClass: String.self) { str, _ in
                                                guard let payload = str else { return }

                                                // Expected payload format:
                                                // "block:<uuid>:<dragPayload>:<dragSubRow>:<dragSubCol>"
                                                let _parts = payload.split(separator: ":")
                                                guard _parts.count == 5,
                                                      _parts[0] == "block",
                                                      let _draggedBlockId = UUID(uuidString: String(_parts[1])),
                                                      let _draggedSubRow = Int(_parts[3]),
                                                      let _draggedSubCol = Int(_parts[4]) else {
                                                    return
                                                }

                                                // Find the matching block shape by id
                                                if let _blockIndex = availableBlocks.firstIndex(where: { $0?.id == _draggedBlockId }),
                                                   let _block = availableBlocks[_blockIndex] {
                                                    
                                                    // The drop target (row, col) should correspond to the dragged sub-cell.
                                                    // Therefore, anchor placement so that (draggedSubRow, draggedSubCol) maps to (row, col).
                                                    // For each cell (r, c) in the block, placement becomes:
                                                    // targetRow = row + (cell.row - draggedSubRow)
                                                    // targetCol = col + (cell.col - draggedSubCol)

                                                    // Check if all cells can be placed
                                                    var _canPlace = true
                                                    for _cell in _block.cells {
                                                        let _targetRow = _row + (_cell.row - _draggedSubRow)
                                                        let _targetCol = _col + (_cell.col - _draggedSubCol)
                                                        
                                                        if _targetRow >= 10 || _targetCol >= 10 || _targetRow < 0 || _targetCol < 0 {
                                                            _canPlace = false
                                                            break
                                                        }
                                                        
                                                        if grid[_targetRow][_targetCol] != nil {
                                                            _canPlace = false
                                                            break
                                                        }
                                                    }
                                                    
                                                    if _canPlace {
                                                        DispatchQueue.main.async {
                                                            // Place all cells of the block with their color
                                                            for _cell in _block.cells {
                                                                let _targetRow = _row + (_cell.row - _draggedSubRow)
                                                                let _targetCol = _col + (_cell.col - _draggedSubCol)
                                                                grid[_targetRow][_targetCol] = _block.color
                                                            }
                                                            
                                                            // Add score for placing the piece
                                                            GameStateManager.shared.placePiece(_block)
                                                            
                                                            // Clear any completed lines created by this placement
                                                            clearCompletedLines()

                                                            // Remove the used block by setting it to nil
                                                            availableBlocks[_blockIndex] = nil
                                                            
                                                            // Generate new blocks if needed
                                                            onBlocksUsed()
                                                        }
                                                    } else {
                                                        // Placement failed - trigger shake animation
                                                        DispatchQueue.main.async {
                                                            onPlacementFailed()
                                                        }
                                                    }
                                                }
                                            }
                                            return true
                                        }
                                        return false
                                    }
                                    .accessibilityLabel("Cell (\(_row), \(_col))")
                                    .accessibilityValue(_isFilled ? "Filled" : "Empty")
                            }
                        }
                    }
                }
                .padding(_cellSpacing)
            }
            .frame(width: _side, height: _side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct DragPreviewShape: View {
    let block: BlockShape
    let cellCornerRadius: CGFloat
    
    var body: some View {
        let _cellSize: CGFloat = 35
        let _spacing: CGFloat = 2
        
        // Calculate the bounds of the block shape
        let _minRow = block.cells.map(\.row).min() ?? 0
        let _maxRow = block.cells.map(\.row).max() ?? 0
        let _minCol = block.cells.map(\.col).min() ?? 0
        let _maxCol = block.cells.map(\.col).max() ?? 0
        
        let _shapeWidth = CGFloat(_maxCol - _minCol + 1) * _cellSize + CGFloat(_maxCol - _minCol) * _spacing
        let _shapeHeight = CGFloat(_maxRow - _minRow + 1) * _cellSize + CGFloat(_maxRow - _minRow) * _spacing
        
        ZStack {
            ForEach(block.cells, id: \.self) { _cell in
                let _relativeRow = _cell.row - _minRow
                let _relativeCol = _cell.col - _minCol
                
                RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                    .fill(block.color)
                    .frame(width: _cellSize, height: _cellSize)
                    .overlay(
                        RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                    )
                    .position(
                        x: CGFloat(_relativeCol) * (_cellSize + _spacing) + _cellSize / 2,
                        y: CGFloat(_relativeRow) * (_cellSize + _spacing) + _cellSize / 2
                    )
            }
        }
        .frame(width: _shapeWidth, height: _shapeHeight)
        .opacity(0.8) // Slightly transparent during drag
    }
}

struct BlockShapeView: View {
    let block: BlockShape
    let cellCornerRadius: CGFloat
    
    var body: some View {
        GeometryReader { _geometry in
            let _cellSize: CGFloat = 35
            let _spacing: CGFloat = 2
            
            // Calculate the bounds of the block shape
            let _minRow = block.cells.map(\.row).min() ?? 0
            let _maxRow = block.cells.map(\.row).max() ?? 0
            let _minCol = block.cells.map(\.col).min() ?? 0
            let _maxCol = block.cells.map(\.col).max() ?? 0
            
            let _shapeWidth = CGFloat(_maxCol - _minCol + 1) * _cellSize + CGFloat(_maxCol - _minCol) * _spacing
            let _shapeHeight = CGFloat(_maxRow - _minRow + 1) * _cellSize + CGFloat(_maxRow - _minRow) * _spacing
            
            ZStack {
                ForEach(block.cells, id: \.self) { _cell in
                    let _relativeRow = _cell.row - _minRow
                    let _relativeCol = _cell.col - _minCol
                    
                    RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                        .fill(block.color)
                        .frame(width: _cellSize, height: _cellSize)
                        .overlay(
                            RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                        .position(
                            x: CGFloat(_relativeCol) * (_cellSize + _spacing) + _cellSize / 2,
                            y: CGFloat(_relativeRow) * (_cellSize + _spacing) + _cellSize / 2
                        )
                        // Make each sub-cell draggable and encode which sub-cell was dragged
                        .draggable("block:\(block.id.uuidString):\(block.dragPayload):\(_relativeRow):\(_relativeCol)") {
                            // Custom drag preview showing the entire shape
                            DragPreviewShape(block: block, cellCornerRadius: cellCornerRadius)
                        }
                }
            }
            .frame(width: _shapeWidth, height: _shapeHeight)
            .accessibilityLabel("Draggable \(block.dragPayload)")
        }
        .frame(minWidth: 75, minHeight: 50) // Increased minimum width to accommodate larger shapes
    }
}

struct BlockHolder: View {
    var cellCornerRadius: CGFloat
    @Binding var availableBlocks: [BlockShape?]
    @Binding var shake: Bool

    var body: some View {
        // Keep spacing symmetric around the exact center under the board (520pt wide).
        let holderWidth: CGFloat = 520
        let holderHeight: CGFloat = 90
        let slotSpacing: CGFloat = 120 // spacing between slot centers
        let centerX: CGFloat = holderWidth / 2
        let centerY: CGFloat = holderHeight / 2

        return HStack(spacing: slotSpacing) {
            // Left slot
            Group {
                if let block = availableBlocks[0] {
                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius)
                } else {
                    Color.clear.frame(minWidth: 75, minHeight: 50)
                }
            }
            .frame(maxWidth: .infinity)

            // Middle slot (anchored to center of holder)
            Group {
                if let block = availableBlocks[1] {
                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius)
                } else {
                    Color.clear.frame(minWidth: 75, minHeight: 50)
                }
            }
            .frame(maxWidth: .infinity)

            // Right slot
            Group {
                if let block = availableBlocks[2] {
                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius)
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

#Preview("Blocks – 10x10 Board") {
    NavigationStack {
        BlocksView(set: FlashcardSet(name: "Sample Set"))
            .frame(width: 520, height: 660)
            .padding()
    }
}

