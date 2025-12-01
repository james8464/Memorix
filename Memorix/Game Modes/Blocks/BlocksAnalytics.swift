import Foundation
import SwiftUI

// MARK: - Placement Analytics

class PlacementTracker
{
    private var placements: [String: PlacementData] = [:]
    
    struct PlacementData
    {
        var count: Int
        var blockTypes: [BlockShapeType: Int]
        
        init()
        {
            self.count = 0
            self.blockTypes = [:]
        }
    }
    
    func recordPlacement(row: Int, col: Int, blockType: BlockShapeType)
    {
        let _key = "\(row),\(col)"
        
        if placements[_key] == nil
        {
            placements[_key] = PlacementData()
        }
        
        placements[_key]?.count += 1
        placements[_key]?.blockTypes[blockType, default: 0] += 1
    }
    
    // convert to JSON for storing in the database
    func toJSON() -> String
    {
        var _jsonDict: [String: Any] = [:]
        var _positionsDict: [String: [String: Any]] = [:]
        
        for (_key, _data) in placements
        {
            var _blockTypesDict: [String: Int] = [:]
            for (_blockType, _count) in _data.blockTypes
            {
                _blockTypesDict[_blockType.rawValue] = _count
            }
            
            _positionsDict[_key] =
            [
                "count": _data.count,
                "types": _blockTypesDict
            ]
        }
        
        _jsonDict["positions"] = _positionsDict
        
        do
        {
            let _jsonData = try JSONSerialization.data(
                withJSONObject: _jsonDict,
                options: []
            )
            return String(data: _jsonData, encoding: .utf8) ?? "{}"
        }
        catch
        {
            return "{}"
        }
    }
    
    static func fromJSON(_ json: String) -> PlacementTracker?
    {
        guard let _jsonData = json.data(using: .utf8) else
        {
            return nil
        }
        
        do
        {
            guard let _jsonDict = try JSONSerialization.jsonObject(with: _jsonData) as? [String: Any],
                  let _positionsDict = _jsonDict["positions"] as? [String: [String: Any]]
            else
            {
                return nil
            }
            
            let _tracker = PlacementTracker()
            
            for (_key, _dataDict) in _positionsDict
            {
                guard let _count = _dataDict["count"] as? Int,
                      let _typesDict = _dataDict["types"] as? [String: Int]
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
                
                _tracker.placements[_key] = PlacementData()
                _tracker.placements[_key]?.count = _count
                _tracker.placements[_key]?.blockTypes = _blockTypes
            }
            
            return _tracker
        }
        catch
        {
            print("[BlocksAnalytics] Error parsing JSON: \(error)")
            return nil
        }
    }
    
    // returns a 10x10 grid with placement counts
    func getHeatMapData() -> [[Int]]
    {
        var _heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)
        
        for (_key, _data) in placements
        {
            let _components = _key.split(separator: ",")
            guard _components.count == 2,
                  let _row = Int(_components[0]),
                  let _col = Int(_components[1]),
                  _row >= 0 && _row < 10 && _col >= 0 && _col < 10
            else
            {
                continue
            }
            
            _heatMap[_row][_col] = _data.count
        }
        
        return _heatMap
    }
    
    func getTotalPlacements() -> Int
    {
        return placements.values.reduce(0)
        {
            $0 + $1.count
        }
    }
    
    func getPlacementCount(row: Int, col: Int) -> Int
    {
        let _key = "\(row),\(col)"
        return placements[_key]?.count ?? 0
    }
    
    func getBlockTypes(row: Int, col: Int) -> [BlockShapeType: Int]
    {
        let _key = "\(row),\(col)"
        return placements[_key]?.blockTypes ?? [:]
    }
    
    func clear()
    {
        placements.removeAll()
    }
}

// MARK: - Analytics Data Models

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

// MARK: - Heat Map Visualization Helper

struct HeatMapVisualization
{
    let gridSize = 10
    let maxIntensity: Int
    
    init(heatMapData: [[Int]])
    {
        self.maxIntensity = heatMapData.flatMap
        {
            $0
        }.max() ?? 1
    }
    
    // returns normalized intensity 0.0 to 1.0
    func getIntensity(row: Int, col: Int, heatMapData: [[Int]]) -> Double
    {
        guard row >= 0 && row < gridSize && col >= 0 && col < gridSize else
        {
            return 0.0
        }
        
        let _count = heatMapData[row][col]
        return maxIntensity > 0 ? Double(_count) / Double(maxIntensity) : 0.0
    }
    
    // color gradient: blue (low) -> yellow (medium) -> red (high)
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
