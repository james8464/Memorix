import SwiftUI
import Charts

struct ScoreProgressionChart: View //OBJECTIVE ST-1.1, ST-3.2
{
    let scores: [Int]
    
    private struct ScoreData: Identifiable { let id: Int; let session: Int; let score: Int }
    
    private var chartData: [ScoreData] { scores.enumerated().map { ScoreData(id: $0.offset, session: $0.offset + 1, score: $0.element) } }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            HStack
            {
                Text("Last \(scores.count) sessions")
                    .font(.caption)
                    .foregroundStyle(AppColours.textOpacity70)
                
                Spacer()
                
                if let minValue = scores.min(), let maxValue = scores.max()
                {
                    Text("Range: \(minValue) - \(maxValue)")
                        .font(.caption)
                        .foregroundStyle(AppColours.textOpacity70)
                }
            }
            
            Chart(chartData)
            {
                LineMark(x: .value("Session", $0.session), y: .value("Score", $0.score))
                    .foregroundStyle(AppColours.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                
                PointMark(x: .value("Session", $0.session), y: .value("Score", $0.score))
                    .foregroundStyle(AppColours.accentColor)
                    .symbolSize(60)
            }
            .chartXAxis
            {
                let desiredCount = min(6, scores.count)
                AxisMarks(values: .automatic(desiredCount: desiredCount))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColours.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColours.textOpacity70)
                        .font(.caption2)
                }
            }
            .frame(height: 180)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColours.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
    }
}

struct AccuracyProgressionChart: View
{
    let accuracies: [Double]
    
    private struct AccuracyData: Identifiable { let id: Int; let session: Int; let accuracy: Double }
    
    private var chartData: [AccuracyData]
    {
        accuracies.enumerated().map { AccuracyData(id: $0.offset, session: $0.offset + 1, accuracy: $0.element) }
    }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            HStack
            {
                Text("Last \(accuracies.count) sessions")
                    .font(.caption)
                    .foregroundStyle(AppColours.textOpacity70)
                
                Spacer()
                
                if let minValue = accuracies.min(), let maxValue = accuracies.max()
                {
                    Text("Range: \(Int(minValue))% - \(Int(maxValue))%")
                        .font(.caption)
                        .foregroundStyle(AppColours.textOpacity70)
                }
            }
            
            Chart(chartData)
            {
                LineMark(x: .value("Session", $0.session), y: .value("Accuracy", $0.accuracy))
                    .foregroundStyle(AppColours.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                
                PointMark(x: .value("Session", $0.session), y: .value("Accuracy", $0.accuracy))
                    .foregroundStyle(AppColours.accentColor)
                    .symbolSize(60)
            }
            .chartXAxis
            {
                let desiredCount = min(6, accuracies.count)
                AxisMarks(values: .automatic(desiredCount: desiredCount))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColours.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    if let doubleValue = $0.as(Double.self)
                    {
                        AxisValueLabel("\(Int(doubleValue))%")
                            .foregroundStyle(AppColours.textOpacity70)
                            .font(.caption2)
                    }
                    else
                    {
                        AxisValueLabel()
                            .foregroundStyle(AppColours.textOpacity70)
                            .font(.caption2)
                    }
                }
            }
            .chartYScale(domain: 0...100)
            .frame(height: 180)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColours.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
    }
}

struct AccuracyTrendChart: View
{
    let accuracyData: [(date: Date, accuracy: Double)]
    
    private struct AccuracyDataPoint: Identifiable
    {
        let id: UUID = UUID()
        let date: Date
        let accuracy: Double
    }
    
    private var chartData: [AccuracyDataPoint] { accuracyData.map { AccuracyDataPoint(date: $0.date, accuracy: $0.accuracy) } }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Accuracy Over Time")
                .font(.headline)
                .foregroundStyle(AppColours.primaryText)
            
            Chart(chartData)
            {
                AreaMark(x: .value("Date", $0.date, unit: .day), y: .value("Accuracy", $0.accuracy))
                    .foregroundStyle(LinearGradient(colors: [AppColours.accentColor.opacity(0.3), AppColours.accentColor.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                
                LineMark(x: .value("Date", $0.date, unit: .day), y: .value("Accuracy", $0.accuracy))
                    .foregroundStyle(AppColours.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                
                PointMark(x: .value("Date", $0.date, unit: .day), y: .value("Accuracy", $0.accuracy))
                    .foregroundStyle(AppColours.accentColor)
                    .symbolSize(50)
            }
            .chartXAxis
            {
                let strideCount = max(1, accuracyData.count / 5)
                AxisMarks(values: .stride(by: .day, count: strideCount))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    AxisValueLabel(format: .dateTime.month().day())
                        .foregroundStyle(AppColours.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    if let doubleValue = $0.as(Double.self) {
                        AxisValueLabel("\(Int(doubleValue * 100))%")
                            .foregroundStyle(AppColours.textOpacity70)
                            .font(.caption2)
                    }
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColours.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
    }
}

struct PerformanceComparisonChart: View
{
    let data: [(category: String, value: Double, color: Color)]
    
    private struct PerformanceData: Identifiable
    {
        let id: UUID = UUID()
        let category: String
        let value: Double
        let color: Color
    }
    
    private var chartData: [PerformanceData] { data.map { PerformanceData(category: $0.category, value: $0.value, color: $0.color) } }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Performance by Category")
                .font(.headline)
                .foregroundStyle(AppColours.primaryText)
            
            Chart(chartData)
            {
                BarMark(x: .value("Category", $0.category), y: .value("Value", $0.value))
                    .foregroundStyle($0.color)
                    .cornerRadius(6)
            }
            .chartXAxis
            {
                AxisMarks
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColours.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColours.textOpacity70)
                        .font(.caption2)
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColours.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
    }
}


struct QuestionsOverTimeChart: View
{
    let data: [(date: Date, count: Int)]
    
    private struct QuestionData: Identifiable
    {
        let id: UUID = UUID()
        let date: Date
        let count: Int
    }
    
    private var chartData: [QuestionData] { data.map { QuestionData(date: $0.date, count: $0.count) } }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Questions Over Time")
                .font(.headline)
                .foregroundStyle(AppColours.primaryText)
            
            Chart(chartData)
            {
                BarMark(x: .value("Date", $0.date, unit: .day), y: .value("Questions", $0.count))
                    .foregroundStyle(AppColours.accentColor)
                    .cornerRadius(4)
            }
            .chartXAxis
            {
                let strideCount = max(1, data.count / 7)
                AxisMarks(values: .stride(by: .day, count: strideCount))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    AxisValueLabel(format: .dateTime.month().day())
                        .foregroundStyle(AppColours.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColours.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColours.textOpacity70)
                        .font(.caption2)
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColours.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
    }
}
