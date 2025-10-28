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
    
    return selectedTypes.map { createBlock(ofType: $0) }
}

// Generate random block shapes with unique colors
func generateRandomBlocksWithUniqueColors(count: Int = 3) -> [BlockShape] 
{
    let allTypes = BlockShapeType.allCases
    let shuffledTypes = allTypes.shuffled()
    let selectedTypes = Array(shuffledTypes.prefix(count))
    
    // Get unique colors for the blocks - ensure we have enough colors
    let availableColors = AppColors.blockColors.shuffled()
    var selectedColors: [Color] = []
    
    // Ensure we get unique colors by taking from the shuffled array
    for i in 0..<min(count, availableColors.count) {
        selectedColors.append(availableColors[i])
    }
    
    // If we need more colors than available, cycle through them
    while selectedColors.count < count {
        let colorIndex = selectedColors.count % availableColors.count
        selectedColors.append(availableColors[colorIndex])
    }
    
    return selectedTypes.enumerated().map { index, type in
        createBlockWithColor(ofType: type, color: selectedColors[index])
    }
}

// Generate a single block with a unique color (excluding specified colors)
func generateBlockWithUniqueColor(excluding excludedColors: [Color]) -> BlockShape 
{
    let randomType = BlockShapeType.allCases.randomElement() ?? .single
    
    // Get available colors by using a simple approach - just pick a random color
    // that's different from the excluded ones by using index-based selection
    let allColors = AppColors.blockColors
    var selectedColor = allColors.randomElement() ?? AppColors.defaultBlockColor
    
    // Try to find a color that's not in the excluded list
    // We'll use a simple approach: pick a random color and if it matches any excluded color,
    // try a different one (up to 10 attempts)
    var attempts = 0
    while excludedColors.contains(selectedColor) && attempts < 10 {
        selectedColor = allColors.randomElement() ?? AppColors.defaultBlockColor
        attempts += 1
    }
    
    return createBlockWithColor(ofType: randomType, color: selectedColor)
}


