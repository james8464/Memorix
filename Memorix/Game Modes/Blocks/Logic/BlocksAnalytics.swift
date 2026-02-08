import Foundation
import SwiftUI

// track where blocks are placed
class RecordBlockPlacements
{
    // dictionary key is "row,col"
    private var placements: [String: PlacementData] = [:]

    // store data for grid positions
    struct PlacementData
    {
        var count: Int
        var blockTypes: [BlockShapeType: Int]

        // sets up instance
        init()
        {
            count = 0
            blockTypes = [:]
        }
    }


    // record a block placement on the grid
    func recordPlacement(row: Int, col: Int, blockType: BlockShapeType)
    {
        // simple string key for dictionary lookup
        let _positionKey = "\(row),\(col)"

        // lazy create for first use
        if placements[_positionKey] == nil
        {
            placements[_positionKey] = PlacementData()
        }

        // update count and per-shape totals
        placements[_positionKey]?.count += 1
        placements[_positionKey]?.blockTypes[blockType, default: 0] += 1
    }

    // converts placement data into json for storage
    func PlacementDatatoJSON() -> String
    {
        // outer wrapper used by the database column
        var _jsonDictionary: [String: Any] = [:]

        // each key maps to counts and type breakdown
        var _positionsDictionary: [String: [String: Any]] = [:]

        for (_positionKey, _data) in placements
        {
            // stringify enum keys for json
            var _blockTypesDictionary: [String: Int] = [:]
            for (_blockType, _count) in _data.blockTypes
            {
                _blockTypesDictionary[_blockType.rawValue] = _count
            }

            // pack into a simple json-friendly object
            _positionsDictionary[_positionKey] = ["count": _data.count, "types": _blockTypesDictionary]
        }

        // store under a stable root key
        _jsonDictionary["positions"] = _positionsDictionary

        do
        {
            // convert dictionary to json string
            let _jsonData = try JSONSerialization.data(withJSONObject: _jsonDictionary, options: [])

            return String(data: _jsonData, encoding: .utf8) ?? "{}"
        }
        catch
        {
            // safe fallback for corrupted structures
            return "{}"
        }
    }

    // rebuilds placement tracker from saved json
    static func fromJSON(_ json: String) -> RecordBlockPlacements?
    {
        // converts string into raw data
        guard let _jsonData = json.data(using: .utf8)
        else
        {
            return nil
        }

        do
        {
            // parses the json object back into dictionaries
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

            // new tracker gets filled from the saved values
            let _tracker = RecordBlockPlacements()

            for (_positionKey, _dataDict) in _positionsDict
            {
                // expects a saved count and per-type totals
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

                // converts string keys back into enums
                var _blockTypes: [BlockShapeType: Int] = [:]
                for (_typeString, _typeCount) in _typesDict
                {
                    if let _blockType = BlockShapeType(rawValue: _typeString)
                    {
                        _blockTypes[_blockType] = _typeCount
                    }
                }

                // stores the rebuilt entry
                _tracker.placements[_positionKey] = PlacementData()
                _tracker.placements[_positionKey]?.count = _count
                _tracker.placements[_positionKey]?.blockTypes = _blockTypes
            }

            return _tracker
        }
        catch
        {
            // keeps errors out of normal game flow
            print("[BlocksAnalytics] Error parsing JSON: \(error)")
            return nil
        }
    }


    // returns a 10x10 grid with placement counts
    func getHeatMapData() -> [[Int]]
    {
        // one cell per board slot
        var _heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)

        for (_positionKey, _data) in placements
        {
            // parses the stored "row,col" key
            let _components = _positionKey.split(separator: ",")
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
            if !(_components.count == 2)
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


    // total num of blocks placed in the session
    func getTotalPlacements() -> Int
    {
        // sums each stored position counter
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
        return placements[_positionKey]?.count ?? 0
    }

    // gets block types used at a position
    func getBlockTypes(row: Int, col: Int) -> [BlockShapeType: Int]
    {
        let _positionKey = "\(row),\(col)"
        return placements[_positionKey]?.blockTypes ?? [:]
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


    // sets up instance
    init(heatMapData: [[Int]])
    {
        // finds the highest count to scale the gradient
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

        maxIntensity = _maxValue > 0 ? _maxValue : 1
    }


    // returns intensity from 0 to 1
    func getIntensity(row: Int, col: Int, heatMapData: [[Int]]) -> Double
    {
        // avoids index errors

        // normalised intensity for opacity
        let _count = heatMapData[row][col]
        return maxIntensity > 0 ? Double(_count) / Double(maxIntensity) : 0.0
    }

    // simple colour gradient based on intensity
    func getColor(row: Int, col: Int, heatMapData: [[Int]]) -> Color
    {
        let _intensity = getIntensity(row: row, col: col, heatMapData: heatMapData)

        // transparent for no placements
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
