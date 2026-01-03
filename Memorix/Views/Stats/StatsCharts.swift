// humanised

import SwiftUI
import Charts

struct ScoreProgressionChart: View
{
    let scores: [Int]
    
    private struct ScoreData: Identifiable
    {
        let id: Int
        let session: Int
        let score: Int
    }
    
    private var chartData: [ScoreData]
    {
        var _result: [ScoreData] = []
        for (_index, _score) in scores.enumerated()
        {
            let _data = ScoreData(
                id: _index,
                session: _index + 1,
                score: _score
            )
            _result.append(_data)
        }
        return _result
    }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            HStack
            {
                Text("Last \(scores.count) sessions")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity70)
                
                Spacer()
                
                if let _min = scores.min()
                {
                    if let _max = scores.max()
                    {
                        Text("Range: \(_min) - \(_max)")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity70)
                    }
                }
            }
            
            Chart(chartData)
            {
                LineMark(
                    x: .value("Session", $0.session),
                    y: .value("Score", $0.score)
                )
                .foregroundStyle(AppColors.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.catmullRom)
                
                PointMark(
                    x: .value("Session", $0.session),
                    y: .value("Score", $0.score)
                )
                .foregroundStyle(AppColors.accentColor)
                .symbolSize(60)
            }
            .chartXAxis
            {
                let _desiredCount = min(6, scores.count)
                AxisMarks(values: .automatic(desiredCount: _desiredCount))
                { _value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColors.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                { _value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColors.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.caption2)
                }
            }
            .frame(height: 180)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColors.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
    }
}

// MARK: - Accuracy Trend Chart (Line Chart with Area)

struct AccuracyTrendChart: View
{
    let accuracyData: [(date: Date, accuracy: Double)]
    
    private struct AccuracyDataPoint: Identifiable
    {
        let id: UUID = UUID()
        let date: Date
        let accuracy: Double
    }
    
    private var chartData: [AccuracyDataPoint]
    {
        var _result: [AccuracyDataPoint] = []
        for _item in accuracyData
        {
            let _point = AccuracyDataPoint(
                date: _item.date,
                accuracy: _item.accuracy
            )
            _result.append(_point)
        }
        return _result
    }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Accuracy Over Time")
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
            
            Chart(chartData)
            {
                AreaMark(
                    x: .value("Date", $0.date, unit: .day),
                    y: .value("Accuracy", $0.accuracy)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors:
                        [
                            AppColors.accentColor.opacity(0.3),
                            AppColors.accentColor.opacity(0.05)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .interpolationMethod(.catmullRom)
                
                LineMark(
                    x: .value("Date", $0.date, unit: .day),
                    y: .value("Accuracy", $0.accuracy)
                )
                .foregroundStyle(AppColors.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.catmullRom)
                
                PointMark(
                    x: .value("Date", $0.date, unit: .day),
                    y: .value("Accuracy", $0.accuracy)
                )
                .foregroundStyle(AppColors.accentColor)
                .symbolSize(50)
            }
            .chartXAxis
            {
                let _strideCount = max(1, accuracyData.count / 5)
                AxisMarks(values: .stride(by: .day, count: _strideCount))
                { _value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColors.borderColor.opacity(0.2))
                    AxisValueLabel(format: .dateTime.month().day())
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                { _value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColors.borderColor.opacity(0.2))
                    if let _doubleValue = _value.as(Double.self)
                    {
                        let _percentage = Int(_doubleValue * 100)
                        AxisValueLabel("\(_percentage)%")
                            .foregroundStyle(AppColors.textOpacity70)
                            .font(.caption2)
                    }
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColors.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
    }
}

// MARK: - Performance Comparison Chart (Bar Chart)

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
    
    private var chartData: [PerformanceData]
    {
        var _result: [PerformanceData] = []
        for _item in data
        {
            let _perf = PerformanceData(
                category: _item.category,
                value: _item.value,
                color: _item.color
            )
            _result.append(_perf)
        }
        return _result
    }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Performance by Category")
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
            
            Chart(chartData)
            {
                BarMark(
                    x: .value("Category", $0.category),
                    y: .value("Value", $0.value)
                )
                .foregroundStyle($0.color)
                .cornerRadius(6)
            }
            .chartXAxis
            {
                AxisMarks
                { _value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColors.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                { _value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColors.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.caption2)
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColors.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
    }
}

// MARK: - Questions Over Time Chart (Bar Chart)

struct QuestionsOverTimeChart: View
{
    let data: [(date: Date, count: Int)]
    
    private struct QuestionData: Identifiable
    {
        let id: UUID = UUID()
        let date: Date
        let count: Int
    }
    
    private var chartData: [QuestionData]
    {
        var _result: [QuestionData] = []
        for _item in data
        {
            let _qData = QuestionData(
                date: _item.date,
                count: _item.count
            )
            _result.append(_qData)
        }
        return _result
    }
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Questions Over Time")
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
            
            Chart(chartData)
            {
                BarMark(
                    x: .value("Date", $0.date, unit: .day),
                    y: .value("Questions", $0.count)
                )
                .foregroundStyle(AppColors.accentColor)
                .cornerRadius(4)
            }
            .chartXAxis
            {
                let _strideCount = max(1, data.count / 7)
                AxisMarks(values: .stride(by: .day, count: _strideCount))
                { _value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColors.borderColor.opacity(0.2))
                    AxisValueLabel(format: .dateTime.month().day())
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.caption2)
                }
            }
            .chartYAxis
            {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5))
                { _value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(AppColors.borderColor.opacity(0.2))
                    AxisValueLabel()
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.caption2)
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColors.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
    }
}

