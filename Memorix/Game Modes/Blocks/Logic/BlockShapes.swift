import SwiftUI
import Foundation


// picks a colour for random block generation
private func getRandomBlockColor() -> SwiftUI.Color
{
    if let _color = AppColours.blockColors.randomElement()
    {
        return _color
    }

    return AppColours.defaultBlockColor
}

// shared block shape interface
protocol BlockShape //OBJECTIVE GM-3.1
{
    var id: UUID { get }
    var cells: [BlockCell] { get }
    var dragPayload: String { get }
    var color: SwiftUI.Color { get }
    var shapeType: BlockShapeType { get }
}

// supported shape types for the blocks mode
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

// single filled cell in a shape definition
struct BlockCell: Equatable, Hashable
{
    let row: Int
    let col: Int

    // constructor
    init(_ row: Int, _ col: Int)
    {
        self.row = row
        self.col = col
    }
}


// position on the main 10x10 grid
struct GridPosition: Equatable, Hashable
{
    let row: Int
    let col: Int

    // constructor
    init(_ row: Int, _ col: Int)
    {
        self.row = row
        self.col = col
    }
}


// base class for random-colour block shapes
class BaseBlockShape: BlockShape
{
    let id = UUID()
    let color: SwiftUI.Color
    let shapeType: BlockShapeType

    var cells: [BlockCell]
    {
        fatalError("Subclasses must implement cells")
    }

    var dragPayload: String
    {
        shapeType.rawValue
    }

    // constructor
    init(shapeType: BlockShapeType)
    {
        self.shapeType = shapeType

        // random colour for the current run
        color = getRandomBlockColor()
    }
}

// concrete shape implementations
class SingleBlock: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0)]
    }

    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .single)
    }
}

class TwoBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1)]
    }


    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .twoHorizontal)
    }
}

class ThreeBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
    }


    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .threeHorizontal)
    }
}

class FourBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
    }


    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .fourHorizontal)
    }
}

class FiveBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
    }


    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .fiveHorizontal)
    }
}

class LBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }

    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .lShape)
    }
}

class TBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
    }

    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .tShape)
    }
}


class SquareBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
    }


    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .square)
    }
}

class ZBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
    }

    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .zShape)
    }
}


class PlusBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
    }

    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .plusShape)
    }
}


class CornerBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
    }


    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .corner)
    }
}

class StepBlockShape: BaseBlockShape
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }

    // constructor
    init()
    {
        // constructor
        super.init(shapeType: .step)
    }
}

// base class for fixed-colour block shapes
class BaseBlockShapeWithColor: BlockShape
{
    let id = UUID()
    let color: SwiftUI.Color
    let shapeType: BlockShapeType

    var cells: [BlockCell]
    {
        fatalError("Subclasses must implement cells")
    }

    var dragPayload: String
    {
        return shapeType.rawValue
    }

    // constructor
    init(shapeType: BlockShapeType, color: Color)
    {
        self.shapeType = shapeType
        self.color = color
    }
}


class SingleBlockWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .single, color: color)
    }
}

class TwoBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .twoHorizontal, color: color)
    }
}

class ThreeBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .threeHorizontal, color: color)
    }
}


class FourBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .fourHorizontal, color: color)
    }
}


class FiveBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .fiveHorizontal, color: color)
    }
}


class LBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .lShape, color: color)
    }
}


class TBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .tShape, color: color)
    }
}

class SquareBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
    }


    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .square, color: color)
    }
}

class ZBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .zShape, color: color)
    }
}

class PlusBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .plusShape, color: color)
    }
}

class CornerBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
    }


    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .corner, color: color)
    }
}

class StepBlockShapeWithColor: BaseBlockShapeWithColor
{
    override var cells: [BlockCell]
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }

    // constructor
    init(color: SwiftUI.Color)
    {
        // constructor
        super.init(shapeType: .step, color: color)
    }
}

// creates a block shape
func createBlock(ofType type: BlockShapeType) -> BlockShape
{
    switch type
    {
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

// creates a block shape with a supplied colour
func createBlockWithColor(ofType type: BlockShapeType, color: Color) -> BlockShape
{
    switch type
    {
    case .single:
        return SingleBlockWithColor(color: color)

    case .twoHorizontal:
        return TwoBlockShapeWithColor(color: color)

    case .threeHorizontal:
        return ThreeBlockShapeWithColor(color: color)

    case .fourHorizontal:
        return FourBlockShapeWithColor(color: color)

    case .fiveHorizontal:
        return FiveBlockShapeWithColor(color: color)

    case .lShape:
        return LBlockShapeWithColor(color: color)

    case .tShape:
        return TBlockShapeWithColor(color: color)

    case .square:
        return SquareBlockShapeWithColor(color: color)

    case .zShape:
        return ZBlockShapeWithColor(color: color)

    case .plusShape:
        return PlusBlockShapeWithColor(color: color)

    case .corner:
        return CornerBlockShapeWithColor(color: color)

    case .step:
        return StepBlockShapeWithColor(color: color)
    }
}
