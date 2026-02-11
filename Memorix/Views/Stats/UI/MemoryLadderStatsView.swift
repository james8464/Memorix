import SwiftUI
import Foundation
import SQLite

struct MemoryLadderStatsView: SwiftUI.View //OBJECTIVE ST-1.1
{
    let selectedSetId: Int?

    @StateObject private var vm = MemoryLadderStatsViewModel()
    @ObservedObject private var loginPersistence = LoginPersistence.shared

    init(selectedSetId: Int? = nil) { self.selectedSetId = selectedSetId }

    var body: some SwiftUI.View
    {
        Group
        {
            if let _error = vm.errorMessage
            {
                StatsUnavailableView(message: _error)
            }
            else if let _data = vm.analyticsData
            {
                ScrollView
                {
                    VStack(alignment: .leading, spacing: 24)
                    {
                        StatsHeader(title: "Memory Ladder Analytics", subtitle: "Progress tracking and performance metrics")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 16)], spacing: 16)
                        {
                            StatCard(title: "Total Sessions", value: "\(_data.totalSessions)", icon: "rectangle.stack", color: .blue)
                            StatCard(title: "Total Rounds", value: "\(_data.totalRounds)", icon: "arrow.counterclockwise", color: .green)
                            StatCard(title: "Highest Level", value: "\(_data.highestLevelReached)", icon: "arrow.up.circle.fill", color: .yellow)
                            StatCard(title: "Average Level", value: String(format: "%.1f", _data.averageLevel), icon: "chart.bar.fill", color: .purple)
                            StatCard(title: "Total Score", value: String(format: "%.0f", _data.totalScore), icon: "star.fill", color: .orange)
                            StatCard(title: "Average Score", value: String(format: "%.1f", _data.averageScore), icon: "chart.line.uptrend.xyaxis", color: .cyan)
                        }
                        let _scoreValues = scoreProgressionValues()
                        if _scoreValues.count > 1
                        {
                            StatsSection(title: "Score Progression", subtitle: "Trend over recent sessions")
                            {
                                ScoreProgressionChart(scores: _scoreValues)
                            }
                        }
                        StatsSection(title: "Level Achievement", subtitle: "Peak vs average performance")
                        {
                            HStack
                            {
                                VStack(alignment: .leading, spacing: 6)
                                {
                                    Text("Highest Level").font(.headline).foregroundColor(AppColours.textOpacity70)
                                    Text("Level \(_data.highestLevelReached)").font(.system(size: 32, weight: .bold)).foregroundColor(.yellow)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 6)
                                {
                                    Text("Average Level").font(.headline).foregroundColor(AppColours.textOpacity70)
                                    Text(String(format: "%.1f", _data.averageLevel)).font(.title3.weight(.semibold)).foregroundColor(AppColours.primaryText)
                                }
                            }
                        }
                        if !vm.allSessions.isEmpty
                        {
                            StatsSection(title: "All Sessions", subtitle: "Tap any run for detail")
                            {
                                LazyVStack(spacing: 10)
                                {
                                    ForEach(vm.allSessions, id: \.sessionId)
                                    { session in
                                        Button { vm.presentSessionDetail(sessionId: session.sessionId) } label: { MLSessionRowView(session: session) }
                                            .buttonStyle(SessionRowButtonStyle())
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
                .padding(.vertical)
                .scrollIndicators(.hidden)
            }
            else
            {
                StatsUnavailableView(message: "No analytics data available")
            }
        }
        .task { await runLoadTask() }
        .onChange(of: selectedSetId) { _, _ in vm.loadAnalyticsData(selectedSetId: selectedSetId) }
        .onChange(of: loginPersistence.rememberedUsername) { _, _ in Task { await runLoadTask() } }
        .sheet(isPresented: $vm.showSessionDetail) {
            if let _detail = vm.selectedSessionDetail {
                MLSessionDetailView(session: _detail, isPresented: $vm.showSessionDetail)
                    .frame(width: 800, height: 600)
            }
        }
    }

    private func runLoadTask() async
    {
        vm.isPrimingSession = true
        await vm.retryLoadAnalytics(selectedSetId: selectedSetId)
        vm.isPrimingSession = false
    }

    private func scoreProgressionValues() -> [Int]
    {
        if vm.allSessions.isEmpty
        {
            return []
        }

        let _limit = min(20, vm.allSessions.count)
        let _recent = Array(vm.allSessions.prefix(_limit)).reversed()
        var _values: [Int] = []

        for _session in _recent
        {
            _values.append(Int(_session.totalScore.rounded()))
        }

        return _values
    }
}

struct MLSessionRowView: SwiftUI.View
{
    let session: MLSessionSummary

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .short; f.timeStyle = .short; return f
    }()
    private let durationFormatter: DateComponentsFormatter = {
        let f = DateComponentsFormatter(); f.allowedUnits = [.minute, .second]; f.unitsStyle = .abbreviated; return f
    }()

    var body: some SwiftUI.View
    {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Level \(session.highestLevel)").font(.headline).fontWeight(.semibold).foregroundColor(AppColours.primaryText)
                Text(dateFormatter.string(from: session.sessionDate)).font(.caption).foregroundColor(AppColours.textOpacity70)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 12) {
                    Label("\(session.totalRounds)", systemImage: "arrow.counterclockwise").font(.caption).foregroundColor(AppColours.textOpacity70)
                    Label(String(format: "%.0f", session.totalScore), systemImage: "star").font(.caption).foregroundColor(AppColours.textOpacity70)
                }
                if let duration = session.duration {
                    Text(durationFormatter.string(from: duration) ?? "").font(.caption2).foregroundColor(AppColours.textOpacity70)
                }
            }
        }
        .padding()
        .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
        .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))
    }
}


struct MLSessionDetailView: SwiftUI.View
{
    let session: MLSessionDetail
    @SwiftUI.Binding var isPresented: Bool

    var body: some SwiftUI.View
    {
        SessionDetailContainer(title: "Memory Ladder Session Details", isPresented: $isPresented) {
            HStack {
                Text("Session ID: \(session.sessionId)").font(.subheadline).foregroundColor(AppColours.textOpacity70)
            }
            .padding(.horizontal).padding(.top, 8)
            VStack(alignment: .leading, spacing: 12) {
                Text("Performance").font(.title3).fontWeight(.semibold).foregroundColor(AppColours.primaryText).padding(.horizontal)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                    MetricCard(title: "Highest Level", value: "\(session.highestLevel)", color: .purple)
                    MetricCard(title: "Total Rounds", value: "\(session.totalRounds)", color: .blue)
                    MetricCard(title: "Total Score", value: String(format: "%.1f", session.totalScore), color: .green)
                    MetricCard(title: "Average Score", value: String(format: "%.1f", session.totalScore / Double(session.totalRounds)), color: .orange)
                }
                .padding(.horizontal)
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("Session Info").font(.title3).fontWeight(.semibold).foregroundColor(AppColours.primaryText).padding(.horizontal)
                VStack(alignment: .leading, spacing: 12) {
                    InfoRow(label: "Started", value: dateFormatter.string(from: session.startDate))
                    InfoRow(label: "Ended", value: session.endDate.map(dateFormatter.string) ?? "In Progress")
                    if let duration = session.duration {
                        InfoRow(label: "Duration", value: durationFormatter.string(from: duration) ?? "")
                    }
                    InfoRow(label: "Total Score", value: String(format: "%.1f", session.totalScore))
                }
                .padding()
                .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
                .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))
                .padding(.horizontal)
            }
            if !session.rounds.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Rounds (\(session.rounds.count))").font(.title3).fontWeight(.semibold).foregroundColor(AppColours.primaryText).padding(.horizontal)
                    ForEach(session.rounds, id: \.roundId) { round in
                        RoundRowView(round: round).padding(.horizontal)
                    }
                }
            }
        }
        .background(AppColours.background)
    }

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .short; f.timeStyle = .short; return f
    }()
    private let durationFormatter: DateComponentsFormatter = {
        let f = DateComponentsFormatter(); f.allowedUnits = [.minute, .second]; f.unitsStyle = .abbreviated; return f
    }()
}

fileprivate struct MetricCard: SwiftUI.View
{
    let title: String
    let value: String
    let color: Color

    var body: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(AppColours.textOpacity70)
            Text(value).font(.title2).fontWeight(.bold).foregroundColor(color)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true).fill(Color.clear).glassEffect(.regular, in: .rect(cornerRadius: 20)))
        .overlay(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))
    }
}


fileprivate struct InfoRow: SwiftUI.View {
    let label: String
    let value: String
    var body: some SwiftUI.View {
        HStack {
            Text(label).font(.subheadline).fontWeight(.medium).foregroundColor(AppColours.textOpacity85).frame(width: 100, alignment: .leading)
            Spacer()
            Text(value).font(.subheadline).foregroundColor(AppColours.primaryText)
        }
    }
}


fileprivate struct RoundRowView: SwiftUI.View {
    let round: MLRoundSummary
    var body: some SwiftUI.View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Round \(round.roundId)").font(.subheadline).fontWeight(.medium).foregroundColor(AppColours.primaryText)
                Text("Level: \(round.level) • Accuracy: \(String(format: "%.1f%%", round.accuracy * 100))")
                    .font(.caption)
                    .foregroundColor(round.accuracy >= 0.8 ? AppColours.successColor : round.accuracy >= 0.6 ? AppColours.warningColor : AppColours.errorColor)
            }
            Spacer()
            if let duration = round.duration {
                Text(durationFormatter.string(from: duration) ?? "").font(.caption).foregroundColor(AppColours.textOpacity70)
            }
        }
        .padding()
        .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
        .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))
    }
    private var durationFormatter: DateComponentsFormatter {
        let f = DateComponentsFormatter(); f.allowedUnits = [.minute, .second]; f.unitsStyle = .abbreviated; return f
    }
}
