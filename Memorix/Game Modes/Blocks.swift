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
    // Simple 10x10 grid. Each cell stores a Color (nil = empty, Color = filled)
    @State private var grid: [[Color?]] = Array(repeating: Array(repeating: nil, count: 10), count: 10)
    @State private var availableBlocks: [BlockShape] = BlockShapeFactory.shared.generateRandomBlocks()
    @State private var shakeBlockHolder = false
    @State private var clearingCells: Set<GridPosition> = []
    @StateObject private var gameState = GameStateManager.shared

    // Basic colors that feel at home on macOS and match a calm, neutral palette
    private var backgroundColor: Color { Color(.windowBackgroundColor) }
    private var boardColor: Color { Color.secondary.opacity(0.15) }
    private var cellEmptyColor: Color { Color.primary.opacity(0.06) }
    private var cellFilledColor: Color { .accentColor }

    // Function to generate new blocks when current ones are used up
    private func generateNewBlocks() {
        if availableBlocks.isEmpty {
            availableBlocks = BlockShapeFactory.shared.generateRandomBlocks()
        }
    }
    
    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            VStack(spacing: 16) {
                // Title and score display
                VStack(spacing: 4) {
                    Text("Blocks")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    
                    Text("Score: \(gameState.getScore())")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                // Centered board
                BoardView(grid: $grid,
                          availableBlocks: $availableBlocks,
                          boardColor: boardColor,
                          cellEmptyColor: cellEmptyColor,
                          cellFilledColor: cellFilledColor,
                          onBlocksUsed: generateNewBlocks,
                          onPlacementFailed: { shakeBlockHolder = true },
                          clearingCells: $clearingCells)
                    .frame(maxWidth: 420, maxHeight: 420) // Keeps the board nicely sized
                    .padding(.horizontal)

                BlockHolder(cellCornerRadius: 6, availableBlocks: $availableBlocks, shake: $shakeBlockHolder)
                    .padding(.top, 8)

                Text("Drag shapes below onto the grid to place them.")
                    .font(.system(.callout, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle("Blocks")
    }
}

// A simple, beginner-friendly board view that draws a 10x10 grid
struct BoardView: View {
    @Binding var grid: [[Color?]]
    @Binding var availableBlocks: [BlockShape]

    var boardColor: Color
    var cellEmptyColor: Color
    var cellFilledColor: Color
    var onBlocksUsed: () -> Void
    var onPlacementFailed: () -> Void
    @Binding var clearingCells: Set<GridPosition>

    // Rounded corners to match HIG and the rest of the app
    private let boardCornerRadius: CGFloat = 16
    private let cellCornerRadius: CGFloat = 6

    // Clears any row or column that is fully filled (no nils) with animation
    private func clearCompletedLines() {
        let size = 10

        // Track rows and columns to clear
        var rowsToClear: [Int] = []
        var colsToClear: [Int] = []

        // Check rows
        for r in 0..<size {
            var isFull = true
            for c in 0..<size {
                if grid[r][c] == nil {
                    isFull = false
                    break
                }
            }
            if isFull { rowsToClear.append(r) }
        }

        // Check columns
        for c in 0..<size {
            var isFull = true
            for r in 0..<size {
                if grid[r][c] == nil {
                    isFull = false
                    break
                }
            }
            if isFull { colsToClear.append(c) }
        }

        // If there are lines to clear, animate them
        if !rowsToClear.isEmpty || !colsToClear.isEmpty {
            // Mark cells for clearing animation
            var cellsToClear: Set<GridPosition> = []
            
            // Add row cells
            for r in rowsToClear {
                for c in 0..<size {
                    cellsToClear.insert(GridPosition(r, c))
                }
            }
            
            // Add column cells
            for c in colsToClear {
                for r in 0..<size {
                    cellsToClear.insert(GridPosition(r, c))
                }
            }
            
            // Start animation
            clearingCells = cellsToClear
            
            // Clear the cells after animation delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                // Clear rows
                for r in rowsToClear {
                    for c in 0..<size {
                        grid[r][c] = nil
                    }
                }

                // Clear columns
                for c in colsToClear {
                    for r in 0..<size {
                        grid[r][c] = nil
                    }
                }
                
                // Remove from clearing set
                clearingCells.removeAll()
                
                // Update score through game state manager
                let totalLinesCleared = rowsToClear.count + colsToClear.count
                GameStateManager.shared.clearLines(totalLinesCleared)
            }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            // Make the board square and centered
            let side = min(proxy.size.width, proxy.size.height)
            let cellSpacing: CGFloat = 4
            let columns = 10
            let rows = 10
            let cellSize = (side - (CGFloat(columns + 1) * cellSpacing)) / CGFloat(columns)

            ZStack {
                // Board background
                RoundedRectangle(cornerRadius: boardCornerRadius, style: .continuous)
                    .fill(boardColor)

                // Grid content
                VStack(spacing: cellSpacing) {
                    ForEach(0..<rows, id: \.self) { row in
                        HStack(spacing: cellSpacing) {
                            ForEach(0..<columns, id: \.self) { col in
                                let cellColor = grid[row][col]
                                let isFilled = cellColor != nil
                                let isClearing = clearingCells.contains(GridPosition(row, col))
                                
                                RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                    .fill(isFilled ? (cellColor ?? cellFilledColor) : cellEmptyColor)
                                    .frame(width: cellSize, height: cellSize)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                                    )
                                    .scaleEffect(isClearing ? 0.1 : 1.0)
                                    .opacity(isClearing ? 0.0 : 1.0)
                                    .animation(.easeInOut(duration: 0.3), value: isClearing)
                                    .onDrop(of: ["public.text"], isTargeted: nil) { providers in
                                        // Accept block shape payloads
                                        if let provider = providers.first {
                                            _ = provider.loadObject(ofClass: String.self) { str, _ in
                                                guard let payload = str else { return }

                                                // Expected payload format:
                                                // "block:<uuid>:<dragPayload>:<dragSubRow>:<dragSubCol>"
                                                let parts = payload.split(separator: ":")
                                                guard parts.count == 5,
                                                      parts[0] == "block",
                                                      let draggedBlockId = UUID(uuidString: String(parts[1])),
                                                      let draggedSubRow = Int(parts[3]),
                                                      let draggedSubCol = Int(parts[4]) else {
                                                    return
                                                }

                                                // Find the matching block shape by id
                                                if let blockIndex = availableBlocks.firstIndex(where: { $0.id == draggedBlockId }) {
                                                    let block = availableBlocks[blockIndex]
                                                    
                                                    // The drop target (row, col) should correspond to the dragged sub-cell.
                                                    // Therefore, anchor placement so that (draggedSubRow, draggedSubCol) maps to (row, col).
                                                    // For each cell (r, c) in the block, placement becomes:
                                                    // targetRow = row + (cell.row - draggedSubRow)
                                                    // targetCol = col + (cell.col - draggedSubCol)

                                                    // Check if all cells can be placed
                                                    var canPlace = true
                                                    for cell in block.cells {
                                                        let targetRow = row + (cell.row - draggedSubRow)
                                                        let targetCol = col + (cell.col - draggedSubCol)
                                                        
                                                        if targetRow >= 10 || targetCol >= 10 || targetRow < 0 || targetCol < 0 {
                                                            canPlace = false
                                                            break
                                                        }
                                                        
                                                        if grid[targetRow][targetCol] != nil {
                                                            canPlace = false
                                                            break
                                                        }
                                                    }
                                                    
                                                    if canPlace {
                                                        DispatchQueue.main.async {
                                                            // Place all cells of the block with their color
                                                            for cell in block.cells {
                                                                let targetRow = row + (cell.row - draggedSubRow)
                                                                let targetCol = col + (cell.col - draggedSubCol)
                                                                grid[targetRow][targetCol] = block.color
                                                            }
                                                            
                                                            // Add score for placing the piece
                                                            GameStateManager.shared.placePiece(block)
                                                            
                                                            // Clear any completed lines created by this placement
                                                            clearCompletedLines()

                                                            // Remove the used block
                                                            availableBlocks.remove(at: blockIndex)
                                                            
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
}

struct DragPreviewShape: View {
    let block: BlockShape
    let cellCornerRadius: CGFloat
    
    var body: some View {
        let cellSize: CGFloat = 28
        let spacing: CGFloat = 2
        
        // Calculate the bounds of the block shape
        let minRow = block.cells.map(\.row).min() ?? 0
        let maxRow = block.cells.map(\.row).max() ?? 0
        let minCol = block.cells.map(\.col).min() ?? 0
        let maxCol = block.cells.map(\.col).max() ?? 0
        
        let shapeWidth = CGFloat(maxCol - minCol + 1) * cellSize + CGFloat(maxCol - minCol) * spacing
        let shapeHeight = CGFloat(maxRow - minRow + 1) * cellSize + CGFloat(maxRow - minRow) * spacing
        
        ZStack {
            ForEach(block.cells, id: \.self) { cell in
                let relativeRow = cell.row - minRow
                let relativeCol = cell.col - minCol
                
                RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                    .fill(block.color)
                    .frame(width: cellSize, height: cellSize)
                    .overlay(
                        RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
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
    
    var body: some View {
        GeometryReader { geometry in
            let cellSize: CGFloat = 28
            let spacing: CGFloat = 2
            
            // Calculate the bounds of the block shape
            let minRow = block.cells.map(\.row).min() ?? 0
            let maxRow = block.cells.map(\.row).max() ?? 0
            let minCol = block.cells.map(\.col).min() ?? 0
            let maxCol = block.cells.map(\.col).max() ?? 0
            
            let shapeWidth = CGFloat(maxCol - minCol + 1) * cellSize + CGFloat(maxCol - minCol) * spacing
            let shapeHeight = CGFloat(maxRow - minRow + 1) * cellSize + CGFloat(maxRow - minRow) * spacing
            
            ZStack {
                ForEach(block.cells, id: \.self) { cell in
                    let relativeRow = cell.row - minRow
                    let relativeCol = cell.col - minCol
                    
                    RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                        .fill(block.color)
                        .frame(width: cellSize, height: cellSize)
                        .overlay(
                            RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                        .position(
                            x: CGFloat(relativeCol) * (cellSize + spacing) + cellSize / 2,
                            y: CGFloat(relativeRow) * (cellSize + spacing) + cellSize / 2
                        )
                        // Make each sub-cell draggable and encode which sub-cell was dragged
                        .draggable("block:\(block.id.uuidString):\(block.dragPayload):\(relativeRow):\(relativeCol)") {
                            // Custom drag preview showing the entire shape
                            DragPreviewShape(block: block, cellCornerRadius: cellCornerRadius)
                        }
                }
            }
            .frame(width: shapeWidth, height: shapeHeight)
            .accessibilityLabel("Draggable \(block.dragPayload)")
        }
        .frame(minWidth: 40, minHeight: 40) // Minimum frame size to prevent overlap
    }
}

struct BlockHolder: View {
    var cellCornerRadius: CGFloat
    @Binding var availableBlocks: [BlockShape]
    @Binding var shake: Bool

    var body: some View {
        HStack(spacing: 24) {
            ForEach(availableBlocks, id: \.id) { block in
                BlockShapeView(block: block, cellCornerRadius: cellCornerRadius)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 12)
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
        BlocksView()
            .frame(width: 420, height: 560)
            .padding()
    }
}
