import Foundation
import SwiftUI

// MARK: - Placement Analytics

/// Tracks block placement data for analytics and heat map visualization
class PlacementTracker {
    private var placements: [String: PlacementData] = [:]
    
    struct PlacementData {
        var count: Int
        var blockTypes: [BlockShapeType: Int]
        
        init() {
            self.count = 0
            self.blockTypes = [:]
        }
    }
    
    /// Record a block placement at the specified position
    func recordPlacement(row: Int, col: Int, blockType: BlockShapeType) {
        let key = "\(row),\(col)"
        
        if placements[key] == nil {
            placements[key] = PlacementData()
        }
        
        placements[key]?.count += 1
        placements[key]?.blockTypes[blockType, default: 0] += 1
    }
    
    /// Convert placement data to compact JSON string for database storage
    func toJSON() -> String {
        var jsonDict: [String: Any] = [:]
        var positionsDict: [String: [String: Any]] = [:]
        
        for (key, data) in placements {
            var blockTypesDict: [String: Int] = [:]
            for (blockType, count) in data.blockTypes {
                blockTypesDict[blockType.rawValue] = count
            }
            
            positionsDict[key] = [
                "count": data.count,
                "types": blockTypesDict
            ]
        }
        
        jsonDict["positions"] = positionsDict
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: jsonDict, options: [])
            return String(data: jsonData, encoding: .utf8) ?? "{}"
        } catch {
            print("[BlocksAnalytics] Error converting to JSON: \(error)")
            return "{}"
        }
    }
    
    /// Reconstruct PlacementTracker from JSON string
    static func fromJSON(_ json: String) -> PlacementTracker? {
        guard let jsonData = json.data(using: .utf8) else { return nil }
        
        do {
            guard let jsonDict = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                  let positionsDict = jsonDict["positions"] as? [String: [String: Any]] else {
                return nil
            }
            
            let tracker = PlacementTracker()
            
            for (key, dataDict) in positionsDict {
                guard let count = dataDict["count"] as? Int,
                      let typesDict = dataDict["types"] as? [String: Int] else {
                    continue
                }
                
                var blockTypes: [BlockShapeType: Int] = [:]
                for (typeString, typeCount) in typesDict {
                    if let blockType = BlockShapeType(rawValue: typeString) {
                        blockTypes[blockType] = typeCount
                    }
                }
                
                tracker.placements[key] = PlacementData()
                tracker.placements[key]?.count = count
                tracker.placements[key]?.blockTypes = blockTypes
            }
            
            return tracker
        } catch {
            print("[BlocksAnalytics] Error parsing JSON: \(error)")
            return nil
        }
    }
    
    /// Get heat map data as a 10x10 grid of placement counts
    func getHeatMapData() -> [[Int]] {
        var heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)
        
        for (key, data) in placements {
            let components = key.split(separator: ",")
            guard components.count == 2,
                  let row = Int(components[0]),
                  let col = Int(components[1]),
                  row >= 0 && row < 10 && col >= 0 && col < 10 else {
                continue
            }
            
            heatMap[row][col] = data.count
        }
        
        return heatMap
    }
    
    /// Get total number of placements recorded
    func getTotalPlacements() -> Int {
        return placements.values.reduce(0) { $0 + $1.count }
    }
    
    /// Get placement count for a specific position
    func getPlacementCount(row: Int, col: Int) -> Int {
        let key = "\(row),\(col)"
        return placements[key]?.count ?? 0
    }
    
    /// Get block type distribution for a specific position
    func getBlockTypes(row: Int, col: Int) -> [BlockShapeType: Int] {
        let key = "\(row),\(col)"
        return placements[key]?.blockTypes ?? [:]
    }
    
    /// Clear all placement data
    func clear() {
        placements.removeAll()
    }
}

// MARK: - Analytics Data Models

/// Represents aggregated analytics data for a user's Blocks sessions
struct BlocksAnalyticsData {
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

/// Summary of a single Blocks session for analytics
struct BlocksSessionSummary {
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

/// Detailed information for a single Blocks session
struct BlocksSessionDetail {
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

/// Helper for generating heat map visualization data
struct HeatMapVisualization {
    let gridSize = 10
    let maxIntensity: Int
    
    init(heatMapData: [[Int]]) {
        self.maxIntensity = heatMapData.flatMap { $0 }.max() ?? 1
    }
    
    /// Get normalized intensity (0.0 to 1.0) for a position
    func getIntensity(row: Int, col: Int, heatMapData: [[Int]]) -> Double {
        guard row >= 0 && row < gridSize && col >= 0 && col < gridSize else {
            return 0.0
        }
        
        let count = heatMapData[row][col]
        return maxIntensity > 0 ? Double(count) / Double(maxIntensity) : 0.0
    }
    
    /// Get color for a position based on intensity
    func getColor(row: Int, col: Int, heatMapData: [[Int]]) -> Color {
        let intensity = getIntensity(row: row, col: col, heatMapData: heatMapData)
        
        // Color gradient from blue (low) to red (high)
        if intensity == 0.0 {
            return Color.clear
        } else if intensity < 0.3 {
            return Color.blue.opacity(0.3)
        } else if intensity < 0.6 {
            return Color.yellow.opacity(0.6)
        } else {
            return Color.red.opacity(0.8)
        }
    }
}
