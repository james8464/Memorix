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

    var _selectedColors: [Color] = []
    let _maxCount = min(count, _availableColors.count)

    // assigns unique colours where possible
    for _i in 0..<_maxCount
    {
        _selectedColors.append(_availableColors[_i])
    }


    // reuses colours if more blocks are needed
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

    var _selectedColor: Color
    if let _color = _allColors.randomElement()
    {
        _selectedColor = _color
    }
    else
    {
        _selectedColor = AppColours.defaultBlockColor
    }

    // retries colour selection until an unused colour is found
    var _attempts = 0
    while excludedColors.contains(_selectedColor) && _attempts < 10
    {
        if let _newColor = _allColors.randomElement()
        {
            _selectedColor = _newColor
        }
        else
        {
            _selectedColor = AppColours.defaultBlockColor
        }
        _attempts += 1
    }


    return createBlockWithColor(ofType: _randomType, color: _selectedColor)
}
