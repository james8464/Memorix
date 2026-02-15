import SwiftUI
import SQLite


// builds a random selection of block shapes
func generateRandomBlocks(count: Int = 3) -> [BlockShape] //OBJECTIVE GM-3.4
{
    let _allTypes = BlockShapeType.allCases
    let _shuffledTypes = _allTypes.shuffled()
    let _selectedTypes = Array(_shuffledTypes.prefix(count))


    var _result: [BlockShape] = []

    // creates a block for each selected type
    for _type in _selectedTypes
    {
        let _block = createBlock(ofType: _type)
        _result.append(_block)
    }

    return _result
}

// builds random blocks with evenly distributed colours
func generateRandomBlocksWithUniqueColors(count: Int = 3) -> [BlockShape]
{
    let _allTypes = BlockShapeType.allCases
    let _selectedTypes = Array(_allTypes.shuffled().prefix(count))
    let _availableColors = AppColours.blockColors.shuffled()

    var _result: [BlockShape] = []
    for _index in 0..<_selectedTypes.count
    {
        let _type = _selectedTypes[_index]
        let _color: Color
        if _availableColors.isEmpty
        {
            _color = AppColours.defaultBlockColor
        }
        else if _index < _availableColors.count
        {
            _color = _availableColors[_index]
        }
        else
        {
            let _repeatIndex = _index % _availableColors.count
            _color = _availableColors[_repeatIndex]
        }

        let _block = createBlockWithColor(ofType: _type, color: _color)
        _result.append(_block)
    }

    return _result
}

// creates a block with a colour not already used
func generateBlockWithUniqueColor(excluding excludedColors: [Color]) -> BlockShape
{
    let _allTypes = BlockShapeType.allCases

    let _randomType: BlockShapeType
    if let _type = _allTypes.randomElement()
    {
        _randomType = _type
    }
    else
    {
        _randomType = .single
    }


    let _allColors = AppColours.blockColors
    var _availableColors: [Color] = []
    for _color in _allColors
    {
        if !excludedColors.contains(_color)
        {
            _availableColors.append(_color)
        }
    }

    let _selectedColor: Color
    if let _color = _availableColors.randomElement()
    {
        _selectedColor = _color
    }
    else if let _color = _allColors.randomElement()
    {
        _selectedColor = _color
    }
    else
    {
        _selectedColor = AppColours.defaultBlockColor
    }
    return createBlockWithColor(ofType: _randomType, color: _selectedColor)
}
