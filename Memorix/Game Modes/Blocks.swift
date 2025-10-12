import SwiftUI

// MARK: - Block Shape Classes

// Protocol for all block shapes
protocol BlockShape {
    var id: UUID { get }
    var cells: [BlockCell] { get }
    var dragPayload: String { get }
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

// Single square block
class SingleBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "single_block"
    
    init() {
        self.cells = [BlockCell(0, 0)]
    }
}

// Two-block shape (2x1 horizontal)
class TwoBlockShape: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "two_block"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1)]
    }
}

// Three-block line (3x1 horizontal)
class ThreeLineBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "three_line"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
    }
}

// Four-block line (4x1 horizontal)
class FourLineBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "four_line"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
    }
}

// Five-block line (5x1 horizontal)
class FiveLineBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "five_line"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
    }
}

// L-shape (3 blocks)
class LShapeBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "l_shape"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
}

// T-shape (4 blocks)
class TShapeBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "t_shape"
    
    init() {
        self.cells = [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
    }
}

// 2x2 square (4 blocks)
class SquareBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "square"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
    }
}

// Z-shape (4 blocks)
class ZShapeBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "z_shape"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
    }
}

// Plus-shape (5 blocks)
class PlusShapeBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "plus_shape"
    
    init() {
        self.cells = [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
    }
}

// Corner shape (3 blocks)
class CornerBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "corner"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
    }
}

// Step shape (3 blocks)
class StepBlock: BlockShape {
    let id = UUID()
    let cells: [BlockCell]
    let dragPayload = "step"
    
    init() {
        self.cells = [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
}

// MARK: - Shape Generation

// All available block shape types
private let allBlockTypes: [BlockShape.Type] = [
    SingleBlock.self,
    TwoBlockShape.self,
    ThreeLineBlock.self,
    FourLineBlock.self,
    FiveLineBlock.self,
    LShapeBlock.self,
    TShapeBlock.self,
    SquareBlock.self,
    ZShapeBlock.self,
    PlusShapeBlock.self,
    CornerBlock.self,
    StepBlock.self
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
        case is SingleBlock.Type:
            result.append(SingleBlock())
        case is TwoBlockShape.Type:
            result.append(TwoBlockShape())
        case is ThreeLineBlock.Type:
            result.append(ThreeLineBlock())
        case is FourLineBlock.Type:
            result.append(FourLineBlock())
        case is FiveLineBlock.Type:
            result.append(FiveLineBlock())
        case is LShapeBlock.Type:
            result.append(LShapeBlock())
        case is TShapeBlock.Type:
            result.append(TShapeBlock())
        case is SquareBlock.Type:
            result.append(SquareBlock())
        case is ZShapeBlock.Type:
            result.append(ZShapeBlock())
        case is PlusShapeBlock.Type:
            result.append(PlusShapeBlock())
        case is CornerBlock.Type:
            result.append(CornerBlock())
        case is StepBlock.Type:
            result.append(StepBlock())
        default:
            break
        }
    }
    
    return result
}

struct BlocksView: View {
    // Simple 10x10 grid. Each cell is a Bool for now (empty = false, filled = true)
    @State private var grid: [[Bool]] = Array(repeating: Array(repeating: false, count: 10), count: 10)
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

                BlockHolder(cellColor: cellFilledColor, cellCornerRadius: 6, availableBlocks: $availableBlocks)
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
    @Binding var grid: [[Bool]]
    @Binding var availableBlocks: [BlockShape]

    var boardColor: Color
    var cellEmptyColor: Color
    var cellFilledColor: Color
    var onBlocksUsed: () -> Void

    // Rounded corners to match HIG and the rest of the app
    private let boardCornerRadius: CGFloat = 16
    private let cellCornerRadius: CGFloat = 6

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
                                let isFilled = grid[row][col]
                                RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                    .fill(isFilled ? cellFilledColor : cellEmptyColor)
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
                                                
                                                // Find the matching block shape
                                                if let blockIndex = availableBlocks.firstIndex(where: { $0.dragPayload == payload }) {
                                                    let block = availableBlocks[blockIndex]
                                                    
                                                    // Check if all cells can be placed
                                                    var canPlace = true
                                                    for cell in block.cells {
                                                        let targetRow = row + cell.row
                                                        let targetCol = col + cell.col
                                                        
                                                        if targetRow >= 10 || targetCol >= 10 || targetRow < 0 || targetCol < 0 {
                                                            canPlace = false
                                                            break
                                                        }
                                                        
                                                        if grid[targetRow][targetCol] {
                                                            canPlace = false
                                                            break
                                                        }
                                                    }
                                                    
                                                    if canPlace {
                                                        DispatchQueue.main.async {
                                                            // Place all cells of the block
                                                            for cell in block.cells {
                                                                let targetRow = row + cell.row
                                                                let targetCol = col + cell.col
                                                                grid[targetRow][targetCol] = true
                                                            }
                                                            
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
    let cellColor: Color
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
                        .fill(cellColor)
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
            .draggable(block.dragPayload)
            .accessibilityLabel("Draggable \(block.dragPayload)")
        }
        .frame(minWidth: 40, minHeight: 40) // Minimum frame size to prevent overlap
    }
}

struct BlockHolder: View {
    var cellColor: Color
    var cellCornerRadius: CGFloat
    @Binding var availableBlocks: [BlockShape]

    var body: some View {
        HStack(spacing: 24) {
            ForEach(availableBlocks, id: \.id) { block in
                BlockShapeView(block: block, cellColor: cellColor, cellCornerRadius: cellCornerRadius)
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
