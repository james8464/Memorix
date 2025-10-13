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


// Block1: Single square block
class Block1: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block1"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0)]
        self.color = getRandomBlockColor()
    }
}

// Block2: Two-block shape (2x1 horizontal)
class Block2: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block2"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1)]
        self.color = getRandomBlockColor()
    }
}

// Block3: Three-block line (3x1 horizontal)
class Block3: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block3"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
        self.color = getRandomBlockColor()
    }
}

// Block4: Four-block line (4x1 horizontal)
class Block4: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block4"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
        self.color = getRandomBlockColor()
    }
}

// Block5: Five-block line (5x1 horizontal)
class Block5: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block5"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
        self.color = getRandomBlockColor()
    }
}

// Block6: L-shape (3 blocks)
class Block6: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block6"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
        self.color = getRandomBlockColor()
    }
}

// Block7: T-shape (4 blocks)
class Block7: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block7"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
        self.color = getRandomBlockColor()
    }
}

// Block8: 2x2 square (4 blocks)
class Block8: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block8"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
        self.color = getRandomBlockColor()
    }
}

// Block9: Z-shape (4 blocks)
class Block9: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block9"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
        self.color = getRandomBlockColor()
    }
}

// Block10: Plus-shape (5 blocks)
class Block10: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block10"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
        self.color = getRandomBlockColor()
    }
}

// Block11: Corner shape (3 blocks)
class Block11: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block11"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
        self.color = getRandomBlockColor()
    }
}

// Block12: Step shape (3 blocks)
class Block12: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "block12"
    let color: Color
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
        self.color = getRandomBlockColor()
    }
}

// MARK: - Shape Generation

// All available block shape types
private let allBlockTypes: [BlockShape.Type] = [
    Block1.self,
    Block2.self,
    Block3.self,
    Block4.self,
    Block5.self,
    Block6.self,
    Block7.self,
    Block8.self,
    Block9.self,
    Block10.self,
    Block11.self,
    Block12.self
]

// Function to generate random block shapes
private func generateRandomBlocks(count: Int = 3) -> [BlockShape] {
    var selectedTypes: [BlockShape.Type] = []
    var result: [BlockShape] = []
    
    // Ensure we don't select more types than available
    let maxTypes = min(count, allBlockTypes.count)
    
    // Randomly select unique block types
    while selectedTypes.count < maxTypes {
        let randomType = allBlockTypes.randomElement()!
        if !selectedTypes.contains(where: { $0 == randomType }) {
            selectedTypes.append(randomType)
        }
    }
    
    // Create instances of the selected types
    for type in selectedTypes {
        switch type {
        case is Block1.Type:
            result.append(Block1())
        case is Block2.Type:
            result.append(Block2())
        case is Block3.Type:
            result.append(Block3())
        case is Block4.Type:
            result.append(Block4())
        case is Block5.Type:
            result.append(Block5())
        case is Block6.Type:
            result.append(Block6())
        case is Block7.Type:
            result.append(Block7())
        case is Block8.Type:
            result.append(Block8())
        case is Block9.Type:
            result.append(Block9())
        case is Block10.Type:
            result.append(Block10())
        case is Block11.Type:
            result.append(Block11())
        case is Block12.Type:
            result.append(Block12())
        default:
            break
        }
    }
    
    return result
}

struct BlocksView: View {
    // Simple 10x10 grid. Each cell stores a Color (nil = empty, Color = filled)
    @State private var grid: [[Color?]] = Array(repeating: Array(repeating: nil, count: 10), count: 10)
    @State private var availableBlocks: [BlockShape] = generateRandomBlocks()

    // Basic colors that feel at home on macOS and match a calm, neutral palette
    private var backgroundColor: Color { Color(.windowBackgroundColor) }
    private var boardColor: Color { Color.secondary.opacity(0.15) }
    private var cellEmptyColor: Color { Color.primary.opacity(0.06) }
    private var cellFilledColor: Color { .accentColor }

    // Function to generate new blocks when current ones are used up
    private func generateNewBlocks() {
        if availableBlocks.isEmpty {
            availableBlocks = generateRandomBlocks()
        }
    }
    
    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            VStack(spacing: 16) {
                // Title to match the rest of the app
                Text("Blocks")
                    .font(.system(size: 28, weight: .bold, design: .rounded))

                // Centered board
                BoardView(grid: $grid,
                          availableBlocks: $availableBlocks,
                          boardColor: boardColor,
                          cellEmptyColor: cellEmptyColor,
                          cellFilledColor: cellFilledColor,
                          onBlocksUsed: generateNewBlocks)
                    .frame(maxWidth: 420, maxHeight: 420) // Keeps the board nicely sized
                    .padding(.horizontal)

                BlockHolder(cellCornerRadius: 6, availableBlocks: $availableBlocks)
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

    // Rounded corners to match HIG and the rest of the app
    private let boardCornerRadius: CGFloat = 16
    private let cellCornerRadius: CGFloat = 6

    // Clears any row or column that is fully filled (no nils)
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
                                RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                    .fill(isFilled ? (cellColor ?? cellFilledColor) : cellEmptyColor)
                                    .frame(width: cellSize, height: cellSize)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                                    )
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
                                                            
                                                            // Clear any completed lines created by this placement
                                                            clearCompletedLines()

                                                            // Remove the used block
                                                            availableBlocks.remove(at: blockIndex)
                                                            
                                                            // Generate new blocks if needed
                                                            onBlocksUsed()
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
                        .draggable("block:\(block.id.uuidString):\(block.dragPayload):\(relativeRow):\(relativeCol)")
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

    var body: some View {
        HStack(spacing: 24) {
            ForEach(availableBlocks, id: \.id) { block in
                BlockShapeView(block: block, cellCornerRadius: cellCornerRadius)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 12)
    }
}

#Preview("Blocks – 10x10 Board") {
    NavigationStack {
        BlocksView()
            .frame(width: 420, height: 560)
            .padding()
    }
}
