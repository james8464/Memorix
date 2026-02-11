import Foundation
import SwiftUI

// tracks where blocks are placed
class RecordBlockPlacements
{
    // dictionary key is "row,col"
    private var placements: [String: PlacementData] = [:]

    // stores data for one grid position
    struct PlacementData
    {
        var count: Int
        var blockTypes: [BlockShapeType: Int]

        // constructor
        init()
        {
            count = 0
            blockTypes = [:]
        }
    }

    // records a block placement on the grid
    func recordPlacement(row: Int, col: Int, blockType: BlockShapeType)
    {
        let _positionKey = "\(row),\(col)"
        if placements[_positionKey] == nil
        {
            placements[_positionKey] = PlacementData()
        }

        placements[_positionKey]?.count += 1
        placements[_positionKey]?.blockTypes[blockType, default: 0] += 1
    }

    // converts placement data into json for storage
    func PlacementDatatoJSON() -> String
    {
        var _positionsDictionary: [String: [String: Any]] = [:]
        for (_positionKey, _data) in placements
        {
            var _blockTypesDictionary: [String: Int] = [:]
            for (_blockType, _count) in _data.blockTypes
            {
                _blockTypesDictionary[_blockType.rawValue] = _count
            }

            _positionsDictionary[_positionKey] =
            [
                "count": _data.count,
                "types": _blockTypesDictionary
            ]
        }

        let _jsonDictionary: [String: Any] = ["positions": _positionsDictionary]
        do
        {
            let _jsonData = try JSONSerialization.data(withJSONObject: _jsonDictionary, options: [])
            if let _jsonString = String(data: _jsonData, encoding: .utf8)
            {
                return _jsonString
            }
            return "{}"
        }
        catch
        {
            return "{}"
        }
    }

    // rebuilds placement tracker from saved json
    static func fromJSON(_ json: String) -> RecordBlockPlacements?
    {
        guard let _jsonData = json.data(using: .utf8)
        else
        {
            return nil
        }

        do
        {
            guard let _jsonDict = try JSONSerialization.jsonObject(with: _jsonData) as? [String: Any]
            else
            {
                return nil
            }

            guard let _positionsDict = _jsonDict["positions"] as? [String: [String: Any]]
            else
            {
                return nil
            }

            let _tracker = RecordBlockPlacements()
            for (_positionKey, _dataDict) in _positionsDict
            {
                guard let _count = _dataDict["count"] as? Int
                else
                {
                    continue
                }

                guard let _typesDict = _dataDict["types"] as? [String: Int]
                else
                {
                    continue
                }

                var _blockTypes: [BlockShapeType: Int] = [:]
                for (_typeString, _typeCount) in _typesDict
                {
                    if let _blockType = BlockShapeType(rawValue: _typeString)
                    {
                        _blockTypes[_blockType] = _typeCount
                    }
                }

                var _placementData = PlacementData()
                _placementData.count = _count
                _placementData.blockTypes = _blockTypes
                _tracker.placements[_positionKey] = _placementData
            }

            return _tracker
        }
        catch
        {
            print("Error parsing JSON: \(error)")
            return nil
        }
    }

    // returns a 10x10 grid with placement counts
    func getHeatMapData() -> [[Int]] //OBJECTIVE ST-3.3
    {
        var _heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)
        for (_positionKey, _data) in placements
        {
            let _components = _positionKey.split(separator: ",")
            if _components.count != 2
            {
                continue
            }

            guard let _row = Int(_components[0])
            else
            {
                continue
            }

            guard let _col = Int(_components[1])
            else
            {
                continue
            }

            if !(_row >= 0 && _row < 10 && _col >= 0 && _col < 10)
            {
                continue
            }

            _heatMap[_row][_col] = _data.count
        }

        return _heatMap
    }

    // gets total number of blocks placed in the session
    func getTotalPlacements() -> Int
    {
        var _total = 0
        for _data in placements.values
        {
            _total += _data.count
        }

        return _total
    }

    // gets how many times a position was used
    func getPlacementCount(row: Int, col: Int) -> Int
    {
        let _positionKey = "\(row),\(col)"
        if let _count = placements[_positionKey]?.count
        {
            return _count
        }
        return 0
    }

    // gets block types used at a position
    func getBlockTypes(row: Int, col: Int) -> [BlockShapeType: Int]
    {
        let _positionKey = "\(row),\(col)"
        if let _types = placements[_positionKey]?.blockTypes
        {
            return _types
        }
        return [:]
    }

    // resets all stored placement data
    func clear()
    {
        placements.removeAll()
    }
}

// overall analytics calculated for blocks mode
struct BlocksAnalyticsData
{
    let totalSessions: Int
    let averageScore: Double
    let bestScore: Int
    let totalBlocksPlaced: Int
    let totalLinesCleared: Int
    let totalHintsUsed: Int
    let totalQuestionsCorrect: Int
    let totalQuestionsAsked: Int
    let heatMapData: [[Int]]
    let scoreProgression: [Int]
    let recentSessions: [BlocksSessionSummary]
}

// summary shown in the blocks stats list
struct BlocksSessionSummary
{
    let sessionId: Int64
    let score: Int
    let blocksPlaced: Int
    let linesCleared: Int
    let hintsUsed: Int
    let questionsCorrect: Int
    let questionsTotal: Int
    let sessionDate: Date
    let duration: TimeInterval?
}

// full details for one blocks session
struct BlocksSessionDetail
{
    let sessionId: Int64
    let score: Int
    let blocksPlaced: Int
    let linesCleared: Int
    let hintsUsed: Int
    let questionsCorrect: Int
    let questionsTotal: Int
    let startDate: Date
    let endDate: Date?
    let duration: TimeInterval?
    let placementData: String?
    let accuracy: Double
    let hintsEfficiency: Double
}

// helper for turning placement data into colours
struct HeatMapVisualization
{
    let gridSize = 10
    let maxIntensity: Int

    // constructor
    init(heatMapData: [[Int]])
    {
        var _maxValue = 0
        for _row in heatMapData
        {
            for _value in _row
            {
                if _value > _maxValue
                {
                    _maxValue = _value
                }
            }
        }

        if _maxValue > 0
        {
            maxIntensity = _maxValue
        }
        else
        {
            maxIntensity = 1
        }
    }

    // returns intensity from 0 to 1
    func getIntensity(row: Int, col: Int, heatMapData: [[Int]]) -> Double
    {
        let _count = heatMapData[row][col]
        return Double(_count) / Double(maxIntensity)
    }

    // returns a simple colour gradient from low to high usage
    func getColor(row: Int, col: Int, heatMapData: [[Int]]) -> Color
    {
        let _intensity = getIntensity(row: row, col: col, heatMapData: heatMapData)
        if _intensity == 0.0
        {
            return Color.clear
        }
        else if _intensity < 0.3
        {
            return Color.blue.opacity(0.3)
        }
        else if _intensity < 0.6
        {
            return Color.yellow.opacity(0.6)
        }
        else
        {
            return Color.red.opacity(0.8)
        }
    }
}
