import SwiftUI
import Foundation

// MARK: - Colors

// Get a random color for blocks
private func getRandomBlockColor() -> Color 
{
    if let randomColor = AppColors.blockColors.randomElement()
    {
        return randomColor
    }
    else
    {
        return AppColors.defaultBlockColor
    }
}

// MARK: - Block Shapes

// What all block shapes need to have
protocol BlockShape 
{
    var id: UUID { get }
    var cells: [BlockCell] { get }
    var dragPayload: String { get }
    var color: Color { get }
    var shapeType: BlockShapeType { get }
}

// All the different types of block shapes
enum BlockShapeType: String, CaseIterable 
{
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
    
    var description: String 
    {
        switch self 
        {
        case .single: 
            return "Single square block"
        case .twoHorizontal: 
            return "Two-block shape (2x1 horizontal)"
        case .threeHorizontal: 
            return "Three-block line (3x1 horizontal)"
        case .fourHorizontal: 
            return "Four-block line (4x1 horizontal)"
        case .fiveHorizontal: 
            return "Five-block line (5x1 horizontal)"
        case .lShape: 
            return "L-shape (3 blocks)"
        case .tShape: 
            return "T-shape (4 blocks)"
        case .square: 
            return "2x2 square (4 blocks)"
        case .zShape: 
            return "Z-shape (4 blocks)"
        case .plusShape: 
            return "Plus-shape (5 blocks)"
        case .corner: 
            return "Corner shape (3 blocks)"
        case .step: 
            return "Step shape (3 blocks)"
        }
    }
}

// One cell in a block shape
struct BlockCell: Equatable, Hashable 
{
    let row: Int
    let col: Int
    
    init(_ row: Int, _ col: Int) 
    {
        self.row = row
        self.col = col
    }
}

// A position in the grid for animations
struct GridPosition: Equatable, Hashable 
{
    let row: Int
    let col: Int
    
    init(_ row: Int, _ col: Int) 
    {
        self.row = row
        self.col = col
    }
}

// MARK: - Block Shape Classes

// Base class for all block shapes
class BaseBlockShape: BlockShape 
{
    let id = UUID()
    let color: Color
    let shapeType: BlockShapeType
    
    // Each shape must say what cells it has
    var cells: [BlockCell] 
    {
        fatalError("Subclasses must implement cells")
    }
    
    var dragPayload: String 
    {
        return shapeType.rawValue
    }
    
    init(shapeType: BlockShapeType) 
    {
        self.shapeType = shapeType
        self.color = getRandomBlockColor()
    }
}

// MARK: - Individual Block Shapes

// Single square block
class SingleBlock: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0)]
    }
    
    init() 
    {
        super.init(shapeType: .single)
    }
}

// Two-block shape (2x1 horizontal)
class TwoBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .twoHorizontal)
    }
}

// Three-block line (3x1 horizontal)
class ThreeBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
    }
    
    init() 
    {
        super.init(shapeType: .threeHorizontal)
    }
}

// Four-block line (4x1 horizontal)
class FourBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
    }
    
    init() 
    {
        super.init(shapeType: .fourHorizontal)
    }
}

// Five-block line (5x1 horizontal)
class FiveBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
    }
    
    init() 
    {
        super.init(shapeType: .fiveHorizontal)
    }
}

// L-shape (3 blocks)
class LBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .lShape)
    }
}

// T-shape (4 blocks)
class TBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init() 
    {
        super.init(shapeType: .tShape)
    }
}

// 2x2 square (4 blocks)
class SquareBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .square)
    }
}

// Z-shape (4 blocks)
class ZBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init() 
    {
        super.init(shapeType: .zShape)
    }
}

// Plus-shape (5 blocks)
class PlusBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .plusShape)
    }
}

// Corner shape (3 blocks)
class CornerBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .corner)
    }
}

// Step shape (3 blocks)
class StepBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .step)
    }
}

// MARK: - Block Shape Classes with Specific Colors

// Base class for block shapes with specific colors
class BaseBlockShapeWithColor: BlockShape 
{
    let id = UUID()
    let color: Color
    let shapeType: BlockShapeType
    
    // Each shape must say what cells it has
    var cells: [BlockCell] 
    {
        fatalError("Subclasses must implement cells")
    }
    
    var dragPayload: String 
    {
        return shapeType.rawValue
    }
    
    init(shapeType: BlockShapeType, color: Color) 
    {
        self.shapeType = shapeType
        self.color = color
    }
}

// Color-specific block shapes
class SingleBlockWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .single, color: color)
    }
}

class TwoBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .twoHorizontal, color: color)
    }
}

class ThreeBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .threeHorizontal, color: color)
    }
}

class FourBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .fourHorizontal, color: color)
    }
}

class FiveBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .fiveHorizontal, color: color)
    }
}

class LBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .lShape, color: color)
    }
}

class TBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .tShape, color: color)
    }
}

class SquareBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .square, color: color)
    }
}

class ZBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .zShape, color: color)
    }
}

class PlusBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .plusShape, color: color)
    }
}

class CornerBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .corner, color: color)
    }
}

class StepBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .step, color: color)
    }
}


