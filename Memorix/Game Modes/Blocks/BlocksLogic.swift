import SwiftUI

// MARK: - Block Creation Functions

// Create a block shape from type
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

// Create a block shape from type with a specific color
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
    
// Generate random block shapes
func generateRandomBlocks(count: Int = 3) -> [BlockShape] 
{
    let allTypes = BlockShapeType.allCases
    let shuffledTypes = allTypes.shuffled()
    let selectedTypes = Array(shuffledTypes.prefix(count))
    
    var blocks: [BlockShape] = []
    for type in selectedTypes
    {
        let block = createBlock(ofType: type)
        blocks.append(block)
    }
    
    return blocks
}

// Generate random block shapes with unique colors
func generateRandomBlocksWithUniqueColors(count: Int = 3) -> [BlockShape] 
{
    let allTypes = BlockShapeType.allCases
    let shuffledTypes = allTypes.shuffled()
    let selectedTypes = Array(shuffledTypes.prefix(count))
    
    // Get unique colors for the blocks
    let availableColors = AppColors.blockColors.shuffled()
    let selectedColors = Array(availableColors.prefix(count))
    
    var blocks: [BlockShape] = []
    for (index, type) in selectedTypes.enumerated()
    {
        let block = createBlockWithColor(ofType: type, color: selectedColors[index])
        blocks.append(block)
    }
    
    return blocks
}

// Generate a single block with a unique color (excluding specified colors)
func generateBlockWithUniqueColor(excluding excludedColors: [Color]) -> BlockShape 
{
    let allTypes = BlockShapeType.allCases
    let randomType = allTypes.randomElement() ?? .single
    
    // Get available colors (excluding the ones already used)
    let availableColors = AppColors.blockColors.filter { color in
        !excludedColors.contains { excludedColor in
            // Compare colors by their RGB components since Color doesn't conform to Equatable
            color.description == excludedColor.description
        }
    }
    
    // If no colors are available (shouldn't happen with 10 colors), fall back to any color
    let selectedColor = availableColors.randomElement() ?? AppColors.defaultBlockColor
    
    return createBlockWithColor(ofType: randomType, color: selectedColor)
}


