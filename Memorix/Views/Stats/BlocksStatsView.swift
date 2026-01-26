import SwiftUI
import Foundation
import Charts

struct BlocksStatsView: SwiftUI.View
{
    let selectedSetId: Int?

    @StateObject private var vm = BlocksStatsViewModel()
    @ObservedObject private var loginPersistence = LoginPersistenceManager.shared

    init(selectedSetId: Int? = nil)
    {
        self.selectedSetId = selectedSetId
    }

    var body: some SwiftUI.View
    {
        Group
        {
            if vm.isPrimingSession && vm.analyticsData == nil && vm.errorMessage == nil
            {
                VStack(spacing: 16)
                {
                    ProgressView()
                        .controlSize(.regular)
                    Text("Loading analytics...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            else if let _error = vm.errorMessage
            {
                StatsEmptyStateView(
                    title: "Unable to load analytics",
                    message: _error,
                    icon: "exclamationmark.triangle",
                    actionTitle: nil,
                    action: nil
                )
            }
            else if let _data = vm.analyticsData
            {
                ScrollView
                {
                    VStack(alignment: .leading, spacing: 20)
                    {
                        VStack(alignment: .leading, spacing: 24)
                        {
                            StatsHeader(title: "Blocks Game Analytics", subtitle: "Performance insights and placement patterns")

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 16)], spacing: 16)
                            {
                                StatCard(title: "Total Sessions", value: "\(_data.totalSessions)", icon: "gamecontroller.fill", color: .blue)
                                StatCard(title: "Best Score", value: "\(_data.bestScore)", icon: "star.fill", color: .yellow)
                                StatCard(title: "Average Score", value: String(format: "%.1f", _data.averageScore), icon: "chart.bar.fill", color: .green)
                                StatCard(title: "Blocks Placed", value: "\(_data.totalBlocksPlaced)", icon: "square.grid.3x3.fill", color: .purple)
                                StatCard(title: "Lines Cleared", value: "\(_data.totalLinesCleared)", icon: "minus.rectangle.fill", color: .orange)
                                StatCard(title: "Hints Used", value: "\(_data.totalHintsUsed)", icon: "lightbulb.fill", color: .cyan)
                            }

                            StatsSection(title: "Placement Heat Map", subtitle: "Cumulative across all sessions")
                            {
                                VStack(alignment: .leading, spacing: 12)
                                {
                                    HeatMapView(heatMapData: _data.heatMapData)
                                    HeatMapLegendView()
                                }
                            }

                            if _data.totalQuestionsAsked > 0
                            {
                                StatsSection(title: "Question Performance", subtitle: "Accuracy across prompts")
                                {
                                    HStack(spacing: 20)
                                    {
                                        VStack(alignment: .leading, spacing: 4)
                                        {
                                            Text("Accuracy")
                                                .font(.headline)
                                                .foregroundColor(AppColors.textOpacity70)
                                            Text("\(Int((Double(_data.totalQuestionsCorrect) / Double(_data.totalQuestionsAsked)) * 100))%")
                                                .font(.system(size: 34, weight: .bold))
                                                .foregroundColor(.green)
                                        }

                                        Spacer(minLength: 12)

                                        VStack(alignment: .trailing, spacing: 4)
                                        {
                                            Text("Questions")
                                                .font(.headline)
                                                .foregroundColor(AppColors.textOpacity70)
                                            Text("\(_data.totalQuestionsCorrect)/\(_data.totalQuestionsAsked)")
                                                .font(.title3.weight(.semibold))
                                                .foregroundColor(AppColors.primaryText)
                                        }
                                    }
                                }
                            }

                            if _data.scoreProgression.count > 1
                            {
                                StatsSection(title: "Score Progression", subtitle: "Trend over recent sessions")
                                {
                                    ScoreProgressionChart(scores: _data.scoreProgression)
                                }
                            }

                            if !vm.allSessions.isEmpty
                            {
                                StatsSection(title: "All Sessions", subtitle: "Tap to open details")
                                {
                                    LazyVStack(spacing: 10)
                                    {
                                        ForEach(vm.allSessions, id: \.sessionId)
                                        { _session in
                                            Button(action: { vm.presentSessionDetail(sessionId: _session.sessionId) })
                                            {
                                                SessionRowView(session: _session)
                                            }
                                            .buttonStyle(SessionRowButtonStyle())
                                            .contentShape(Rectangle())
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
                .scrollIndicators(.never)
            }
            else if !vm.isPrimingSession
            {
                StatsEmptyStateView(
                    title: "Unable to load analytics",
                    message: "No analytics data available",
                    icon: "exclamationmark.triangle",
                    actionTitle: nil,
                    action: nil
                )
            }
        }
        .task
        {
            vm.isPrimingSession = true
            await vm.retryLoadAnalytics(selectedSetId: selectedSetId)
        }
        .onChange(of: selectedSetId)
        { _ in
            vm.isPrimingSession = true
            vm.loadAnalytics(selectedSetId: selectedSetId)
        }
        .onChange(of: loginPersistence.rememberedUsername)
        { _, _ in
            Task
            {
                vm.isPrimingSession = true
                await vm.retryLoadAnalytics(selectedSetId: selectedSetId)
            }
        }
        .sheet(item: $vm.selectedSessionDetail)
        { _detail in
            BlocksSessionDetailView(sessionDetail: _detail, isPresented: Binding(
                get: { vm.selectedSessionDetail != nil },
                set: { _new in if !_new { vm.selectedSessionDetail = nil } }
            ))
            .frame(width: 800, height: 600)
        }
    }
}

// MARK: - Supporting Views

struct SessionRowButtonStyle: SwiftUI.ButtonStyle
{
    func makeBody(configuration: Configuration) -> some SwiftUI.View
    {
        configuration.label
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(AppColors.selectionBackground)
                    .opacity(configuration.isPressed ? 0.08 : 0.0)
            )
    }
}

struct StatCard: SwiftUI.View
{
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 10)
        {
            HStack
            {
                ZStack
                {
                    Circle()
                        .fill(color.opacity(0.18))
                        .frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .foregroundColor(color)
                        .font(.title3.weight(.semibold))
                }

                Spacer()

                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(AppColors.textOpacity70)
            }

            Text(value)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundColor(AppColors.primaryText)
                .lineLimit(1)

            GeometryReader
            { geometry in
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(color.opacity(0.75 * 0.35))
                    .frame(width: geometry.size.width, height: 4)
            }
            .frame(height: 4)
        }
        .padding(16)
        .appleGlassBackground(cornerRadius: 18, material: .ultraThinMaterial)
    }
}

struct HeatMapView: SwiftUI.View
{
    let heatMapData: [[Int]]

    private let gridSize = 10
    private let cellSize: CGFloat = 28
    private let spacing: CGFloat = 4

    private var maxValue: Int
    {
        heatMapData.flatMap { $0 }.max() ?? 1
    }

    @Environment(\.colorScheme) private var colorScheme

    static func legendColors(for colorScheme: ColorScheme) -> [Color]
    {
        let isLight = colorScheme == .light
        return [
            isLight ? Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.15) : Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.25),
            isLight ? Color(red: 0.0, green: 0.65, blue: 0.9).opacity(0.25) : Color(red: 0.0, green: 0.65, blue: 0.9).opacity(0.35),
            isLight ? Color(red: 0.0, green: 0.78, blue: 0.33).opacity(0.3) : Color(red: 0.0, green: 0.78, blue: 0.33).opacity(0.4),
            isLight ? Color(red: 1.0, green: 0.8, blue: 0.0).opacity(0.4) : Color(red: 1.0, green: 0.8, blue: 0.0).opacity(0.5),
            isLight ? Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.5) : Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.6),
            isLight ? Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.6) : Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.7)
        ]
    }

    var body: some SwiftUI.View
    {
        VStack(spacing: spacing)
        {
            HStack(spacing: spacing)
            {
                Spacer().frame(width: 24)

                ForEach(0..<gridSize, id: \.self)
                { _col in
                    Text("\(_col)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(AppColors.tertiaryText)
                        .frame(width: cellSize, height: cellSize)
                }
            }

            ForEach(0..<gridSize, id: \.self)
            { _row in
                HStack(spacing: spacing)
                {
                    Text("\(_row)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(AppColors.tertiaryText)
                        .frame(width: 24, height: cellSize)

                    ForEach(0..<gridSize, id: \.self)
                    { _col in
                        let _value = heatMapData[_row][_col]
                        let _intensity = maxValue > 0 ? Double(_value) / Double(maxValue) : 0.0

                        ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                            .fill(heatMapColor(intensity: _intensity))
                            .frame(width: cellSize, height: cellSize)
                            .overlay(
                                Group
                                {
                                    if _value > 0
                                    {
                                        Text("\(_value)")
                                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                                            .foregroundStyle(textColorForIntensity(_intensity))
                                    }
                                }
                            )
                    }
                }
            }
        }
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .stroke(AppColors.borderColor.opacity(0.5), lineWidth: 0.5)
        )
    }

    private func heatMapColor(intensity: Double) -> Color
    {
        if intensity == 0.0 { return AppColors.cardBackground }

        let isLight = colorScheme == .light

        if intensity < 0.15
        {
            return isLight ? Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.15) : Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.25)
        }
        else if intensity < 0.3
        {
            return isLight ? Color(red: 0.0, green: 0.65, blue: 0.9).opacity(0.25) : Color(red: 0.0, green: 0.65, blue: 0.9).opacity(0.35)
        }
        else if intensity < 0.5
        {
            return isLight ? Color(red: 0.0, green: 0.78, blue: 0.33).opacity(0.3) : Color(red: 0.0, green: 0.78, blue: 0.33).opacity(0.4)
        }
        else if intensity < 0.7
        {
            return isLight ? Color(red: 1.0, green: 0.8, blue: 0.0).opacity(0.4) : Color(red: 1.0, green: 0.8, blue: 0.0).opacity(0.5)
        }
        else if intensity < 0.85
        {
            return isLight ? Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.5) : Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.6)
        }

        return isLight ? Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.6) : Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.7)
    }

    private func textColorForIntensity(_ intensity: Double) -> Color
    {
        if intensity > 0.5 { return Color(NSColor.labelColor) }
        return AppColors.primaryText
    }
}

struct HeatMapLegendView: SwiftUI.View
{
    @Environment(\.colorScheme) private var colorScheme

    var body: some SwiftUI.View
    {
        HStack(spacing: 12)
        {
            Text("Less")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(AppColors.tertiaryText)

            GeometryReader
            { _ in
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                    .fill(
                        LinearGradient(
                            colors: HeatMapView.legendColors(for: colorScheme),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 12)
            }
            .frame(height: 12)

            Text("More")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(AppColors.tertiaryText)
        }
        .padding(.horizontal, 4)
    }
}

struct SessionRowView: SwiftUI.View
{
    let session: BlocksSessionSummary

    private var dateFormatter: DateFormatter
    {
        let _f = DateFormatter()
        _f.dateStyle = .short
        _f.timeStyle = .short
        return _f
    }

    private var durationFormatter: DateComponentsFormatter
    {
        let _f = DateComponentsFormatter()
        _f.allowedUnits = [.minute, .second]
        _f.unitsStyle = .abbreviated
        return _f
    }

    var body: some SwiftUI.View
    {
        HStack
        {
            VStack(alignment: .leading, spacing: 4)
            {
                Text("Score: \(session.score)")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)

                Text(dateFormatter.string(from: session.sessionDate))
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4)
            {
                HStack(spacing: 12)
                {
                    Label("\(session.blocksPlaced)", systemImage: "square.grid.3x3")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)

                    Label("\(session.linesCleared)", systemImage: "minus.rectangle")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)

                    if session.hintsUsed > 0
                    {
                        Label("\(session.hintsUsed)", systemImage: "lightbulb")
                            .font(.caption)
                            .foregroundColor(AppColors.textOpacity70)
                    }
                }

                if let _duration = session.duration
                {
                    Text(durationFormatter.string(from: _duration) ?? "")
                        .font(.caption2)
                        .foregroundColor(AppColors.textOpacity70)
                }
            }
        }
        .padding()
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
}

struct BlocksSessionDetailView: SwiftUI.View
{
    let sessionDetail: BlocksSessionDetail
    @SwiftUI.Binding var isPresented: Bool

    private var dateFormatter: DateFormatter
    {
        let _f = DateFormatter()
        _f.dateStyle = .medium
        _f.timeStyle = .short
        return _f
    }

    private var durationFormatter: DateComponentsFormatter
    {
        let _f = DateComponentsFormatter()
        _f.allowedUnits = [.hour, .minute, .second]
        _f.unitsStyle = .abbreviated
        return _f
    }

    var body: some SwiftUI.View
    {
        SessionDetailContainer(title: "Blocks Session Details", isPresented: $isPresented)
        {
            HStack
            {
                Text("Session ID: \(sessionDetail.sessionId)")
                    .font(.subheadline)
                    .foregroundColor(AppColors.textOpacity70)
            }
            .padding(.horizontal)
            .padding(.top, 8)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12)
            {
                StatCard(title: "Score", value: "\(sessionDetail.score)", icon: "star.fill", color: .yellow)
                StatCard(title: "Blocks Placed", value: "\(sessionDetail.blocksPlaced)", icon: "square.grid.3x3.fill", color: .purple)
                StatCard(title: "Lines Cleared", value: "\(sessionDetail.linesCleared)", icon: "minus.rectangle.fill", color: .orange)
                StatCard(title: "Hints Used", value: "\(sessionDetail.hintsUsed)", icon: "lightbulb.fill", color: .cyan)
                StatCard(title: "Accuracy", value: String(format: "%.1f%%", sessionDetail.accuracy * 100), icon: "target", color: .purple)
                StatCard(title: "Hints Efficiency", value: String(format: "%.2f", sessionDetail.hintsEfficiency), icon: "chart.bar.fill", color: .cyan)
            }
            .padding(.horizontal)

            VStack(alignment: .leading, spacing: 12)
            {
                Text("Session Information")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                    .padding(.horizontal)

                VStack(alignment: .leading, spacing: 12)
                {
                    InfoRowView(label: "Started", value: dateFormatter.string(from: sessionDetail.startDate))

                    if let _endDate = sessionDetail.endDate
                    {
                        InfoRowView(label: "Ended", value: dateFormatter.string(from: _endDate))
                    }

                    if let _duration = sessionDetail.duration
                    {
                        InfoRowView(label: "Duration", value: durationFormatter.string(from: _duration) ?? "")
                    }

                    InfoRowView(label: "Questions", value: "\(sessionDetail.questionsCorrect)/\(sessionDetail.questionsTotal)")
                }
                .padding()
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .padding(.horizontal)
            }

            if let _placementDataJSON = sessionDetail.placementData, !_placementDataJSON.isEmpty
            {
                if let _tracker = PlacementTracker.fromJSON(_placementDataJSON)
                {
                    let _heatMapData = _tracker.getHeatMapData()
                    let _maxValue = _heatMapData.flatMap { $0 }.max() ?? 1

                    if _maxValue > 0
                    {
                        VStack(alignment: .leading, spacing: 12)
                        {
                            Text("Placement Heat Map")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(AppColors.primaryText)
                                .padding(.horizontal)

                            HeatMapView(heatMapData: _heatMapData)
                                .padding(.horizontal)

                            HStack(spacing: 8)
                            {
                                Text("Low")
                                    .font(.caption)
                                    .foregroundColor(AppColors.textOpacity70)

                                Rectangle()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color.blue.opacity(0.3), Color.yellow.opacity(0.6), Color.red.opacity(0.8)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(height: 16)
                                    .cornerRadius(8)

                                Text("High")
                                    .font(.caption)
                                    .foregroundColor(AppColors.textOpacity70)
                            }
                            .padding(.horizontal)
                            .padding(.bottom, 8)
                        }
                        .padding(.vertical, 8)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 16))
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                        .padding(.horizontal)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(AppColors.background)
    }

    private struct InfoRowView: SwiftUI.View
    {
        let label: String
        let value: String

        var body: some SwiftUI.View
        {
            HStack
            {
                Text(label)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(AppColors.textOpacity85)
                    .frame(width: 100, alignment: .leading)
                Spacer()
                Text(value)
                    .font(.subheadline)
                    .foregroundColor(AppColors.primaryText)
            }
        }
    }
}

extension BlocksSessionDetail: Identifiable
{
    var id: Int64 { sessionId }
}
