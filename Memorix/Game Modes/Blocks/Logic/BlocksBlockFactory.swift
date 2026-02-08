import SwiftUI
import SQLite

// creates a block shape (without a colour at the moment)
func createBlock(ofType type: BlockShapeType) -> BlockShape
{
    // selects the correct block shape for the given type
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


// creates a coloured block shape
func createBlockWithColor(ofType type: BlockShapeType, color: Color) -> BlockShape
{
    // selects the correct coloured block shape for the given type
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
