// humanised

import SwiftUI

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
    
// generate random block shapes
func generateRandomBlocks(count: Int = 3) -> [BlockShape] 
{
    let _allTypes = BlockShapeType.allCases
    let _shuffledTypes = _allTypes.shuffled()
    let _prefixArray = _shuffledTypes.prefix(count)
    let _selectedTypes = Array(_prefixArray)
    
    var _result: [BlockShape] = []
    for _type in _selectedTypes
    {
        let _block = createBlock(ofType: _type)
        _result.append(_block)
    }
    return _result
}

// generate random block shapes with unique colors
func generateRandomBlocksWithUniqueColors(count: Int = 3) -> [BlockShape] 
{
    let _allTypes = BlockShapeType.allCases
    let _shuffledTypes = _allTypes.shuffled()
    let _prefixArray = _shuffledTypes.prefix(count)
    let _selectedTypes = Array(_prefixArray)
    
    // get unique colors for the blocks - ensure we have enough colors
    let _allAvailableColors = AppColors.blockColors
    let _availableColors = _allAvailableColors.shuffled()
    var _selectedColors: [Color] = []
    
    // ensure we get unique colors by taking from the shuffled array
    let _maxCount = min(count, _availableColors.count)
    for _i in 0..<_maxCount
    {
        _selectedColors.append(_availableColors[_i])
    }
    
    // if we need more colors than available, cycle through them
    while _selectedColors.count < count
    {
        let _colorIndex = _selectedColors.count % _availableColors.count
        _selectedColors.append(_availableColors[_colorIndex])
    }
    
    var _result: [BlockShape] = []
    var _index = 0
    for _type in _selectedTypes
    {
        let _color = _selectedColors[_index]
        let _block = createBlockWithColor(ofType: _type, color: _color)
        _result.append(_block)
        _index += 1
    }
    return _result
}

// generate a single block with a unique color (excluding specified colors)
func generateBlockWithUniqueColor(excluding excludedColors: [Color]) -> BlockShape 
{
    let _allTypes = BlockShapeType.allCases
    var _randomType: BlockShapeType
    if let _type = _allTypes.randomElement()
    {
        _randomType = _type
    }
    else
    {
        _randomType = .single
    }
    
    // get available colors by using a simple approach - just pick a random color
    // that's different from the excluded ones by using index-based selection
    let _allColors = AppColors.blockColors
    var _selectedColor: Color
    if let _color = _allColors.randomElement()
    {
        _selectedColor = _color
    }
    else
    {
        _selectedColor = AppColors.defaultBlockColor
    }
    
    // try to find a color that's not in the excluded list
    // we'll use a simple approach: pick a random color and if it matches any excluded color,
    // try a different one (up to 10 attempts)
    var _attempts = 0
    while excludedColors.contains(_selectedColor) && _attempts < 10
    {
        if let _newColor = _allColors.randomElement()
        {
            _selectedColor = _newColor
        }
        else
        {
            _selectedColor = AppColors.defaultBlockColor
        }
        _attempts += 1
    }
    
    return createBlockWithColor(ofType: _randomType, color: _selectedColor)
}


