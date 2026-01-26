import Foundation
import SwiftUI



//tracks where blocks are placed during a session
class PlacementTracker
{
    private var placements: [String: PlacementData] = [:]
    
    //stores data for one grid position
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
    
    //record a block placement at a grid position
    func recordPlacement(row: Int, col: Int, blockType: BlockShapeType)
    {
        let key = "\(row),\(col)"
        
        if placements[key] == nil
        {
            placements[key] = PlacementData()
        }
        
        placements[key]?.count += 1
        placements[key]?.blockTypes[blockType, default: 0] += 1
    }
    
    //convert placement data into json for storage
    func toJSON() -> String
    {
        var jsonDict: [String: Any] = [:]
        var positionsDict: [String: [String: Any]] = [:]
        
        for (key, data) in placements
        {
            var blockTypesDict: [String: Int] = [:]
            for (blockType, count) in data.blockTypes
            {
                blockTypesDict[blockType.rawValue] = count
            }
            
            positionsDict[key] =
            [
                "count": data.count,
                "types": blockTypesDict
            ]
        }
        
        jsonDict["positions"] = positionsDict
        
        do
        {
            let jsonData = try JSONSerialization.data(
                withJSONObject: jsonDict,
                options: []
            )
            return String(data: jsonData, encoding: .utf8) ?? "{}"
        }
        catch
        {
            return "{}"
        }
    }
    
    //rebuild placement tracker from saved json
    static func fromJSON(_ json: String) -> PlacementTracker?
    {
        guard let jsonData = json.data(using: .utf8) else
        {
            return nil
        }
        
        do
        {
            guard let jsonDict = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                  let positionsDict = jsonDict["positions"] as? [String: [String: Any]]
            else
            {
                return nil
            }
            
            let tracker = PlacementTracker()
            
            for (key, dataDict) in positionsDict
            {
                guard let count = dataDict["count"] as? Int,
                      let typesDict = dataDict["types"] as? [String: Int]
                else
                {
                    continue
                }
                
                var blockTypes: [BlockShapeType: Int] = [:]
                for (typeString, typeCount) in typesDict
                {
                    if let blockType = BlockShapeType(rawValue: typeString)
                    {
                        blockTypes[blockType] = typeCount
                    }
                }
                
                tracker.placements[key] = PlacementData()
                tracker.placements[key]?.count = count
                tracker.placements[key]?.blockTypes = blockTypes
            }
            
            return tracker
        }
        catch
        {
            print("[BlocksAnalytics] Error parsing JSON: \(error)")
            return nil
        }
    }
    
    //returns a 10x10 grid with placement counts
    func getHeatMapData() -> [[Int]]
    {
        var heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)
        
        for (key, data) in placements
        {
            let components = key.split(separator: ",")
            guard components.count == 2,
                  let row = Int(components[0]),
                  let col = Int(components[1]),
                  row >= 0 && row < 10 && col >= 0 && col < 10
            else
            {
                continue
            }
            
            heatMap[row][col] = data.count
        }
        
        return heatMap
    }
    
    //total number of blocks placed in the session
    func getTotalPlacements() -> Int
    {
        var total = 0
        for data in placements.values
        {
            total += data.count
        }
        return total
    }
    
    //get how many times a position was used
    func getPlacementCount(row: Int, col: Int) -> Int
    {
        let key = "\(row),\(col)"
        return placements[key]?.count ?? 0
    }
    
    //get block types used at a position
    func getBlockTypes(row: Int, col: Int) -> [BlockShapeType: Int]
    {
        let key = "\(row),\(col)"
        return placements[key]?.blockTypes ?? [:]
    }
    
    //reset all stored placement data
    func clear()
    {
        placements.removeAll()
    }
}


//overall analytics calculated for blocks mode

//overall analytics calculated for blocks mode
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

//summary shown in the blocks stats list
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

//full details for one blocks session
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


//helper for turning placement data into colours

//helper for turning placement data into colours
struct HeatMapVisualization
{
    let gridSize = 10
    let maxIntensity: Int
    
    init(heatMapData: [[Int]])
    {
        var maxValue = 0
        for row in heatMapData
        {
            for value in row
            {
                if value > maxValue
                {
                    maxValue = value
                }
            }
        }
        self.maxIntensity = maxValue > 0 ? maxValue : 1
    }
    
    //returns intensity from 0 to 1
    func getIntensity(row: Int, col: Int, heatMapData: [[Int]]) -> Double
    {
        guard row >= 0 && row < gridSize && col >= 0 && col < gridSize else
        {
            return 0.0
        }
        
        let count = heatMapData[row][col]
        return maxIntensity > 0 ? Double(count) / Double(maxIntensity) : 0.0
    }
    
    //simple colour gradient based on intensity
    func getColor(row: Int, col: Int, heatMapData: [[Int]]) -> Color
    {
        let intensity = getIntensity(row: row, col: col, heatMapData: heatMapData)
        
        if intensity == 0.0
        {
            return Color.clear
        }
        else if intensity < 0.3
        {
            return Color.blue.opacity(0.3)
        }
        else if intensity < 0.6
        {
            return Color.yellow.opacity(0.6)
        }
        else
        {
            return Color.red.opacity(0.8)
        }
    }
}
