
import SwiftUI
import Foundation

struct TicTacToeStatsView: View
{
    let selectedSetId: Int?
    @StateObject private var viewModel: TicTacToeStatsViewModel
    @ObservedObject private var loginPersistence = LoginPersistenceManager.shared

    init(selectedSetId: Int? = nil)
    {
        self.selectedSetId = selectedSetId
        _viewModel = StateObject(wrappedValue: TicTacToeStatsViewModel(selectedSetId: selectedSetId))
    }

    var body: some View
    {
        Group
        {
            if let _error = viewModel.errorMessage
            {
                StatsUnavailableView(message: _error)
            }
            else if let _data = viewModel.analyticsData
            {
                ScrollView
                {
                    VStack(alignment: .leading, spacing: 24)
                    {
                        StatsHeader(
                            title: "TicTacToe Analytics",
                            subtitle: "Game performance and learning insights"
                        )

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 220), spacing: 16)],
                            spacing: 16
                        )
                        {
                            TTTStatCard(title: "Total Sessions", value: "\(_data.totalSessions)", icon: "gamecontroller.fill", color: .blue)
                            TTTStatCard(title: "Total Games", value: "\(_data.totalGames)", icon: "checkmark.circle.fill", color: .green)
                            TTTStatCard(title: "Wins", value: "\(_data.wins)", icon: "crown.fill", color: .yellow)
                            TTTStatCard(title: "Losses", value: "\(_data.losses)", icon: "xmark.circle.fill", color: .red)
                            TTTStatCard(title: "Draws", value: "\(_data.draws)", icon: "equal.circle.fill", color: .gray)
                            TTTStatCard(title: "Win Rate", value: winRateText(from: _data), icon: "percent", color: .purple)
                            TTTStatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", _data.averageAccuracy * 100), icon: "target", color: .cyan)
                            TTTStatCard(title: "Avg Moves", value: String(format: "%.1f", _data.averageMoves), icon: "arrow.triangle.2.circlepath", color: .orange)
                        }

                        let _accuracyValues = accuracyProgressionValues()
                        if _accuracyValues.count > 1
                        {
                            StatsSection(
                                title: "Accuracy Trend",
                                subtitle: "Recent game accuracy"
                            )
                            {
                                AccuracyProgressionChart(accuracies: _accuracyValues)
                            }
                        }

                        if !viewModel.allSessions.isEmpty
                        {
                            StatsSection(
                                title: "All Sessions",
                                subtitle: "Tap to open details"
                            )
                            {
                                LazyVStack(spacing: 10)
                                {
                                    ForEach(viewModel.allSessions, id: \.sessionId)
                                    { _session in
                                        Button(action:
                                        {
                                            viewModel.presentSessionDetail(sessionId: _session.sessionId)
                                        })
                                        {
                                            TTTSessionRowView(session: _session)
                                        }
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
                .scrollIndicators(.never)
            }
            else
            {
                StatsUnavailableView(message: "No analytics data available")
            }
        }
        .task
        {
            // primes user session and then loads analytics
            await viewModel.primeAndRetryLoad()
        }
        .onChange(of: selectedSetId)
        { _, _newSetId in
            viewModel.updateSelectedSetId(_newSetId)
        }
        .onChange(of: loginPersistence.rememberedUsername)
        { _, _ in
            // reloads when a remembered session becomes available
            Task
            {
                await viewModel.primeAndRetryLoad()
            }
        }
        .sheet(item: $viewModel.selectedSessionDetail)
        { _detail in
            TTTSessionDetailView(
                session: _detail,
                isPresented: Binding(
                    get:
                    {
                        viewModel.selectedSessionDetail != nil
                    },
                    set:
                    { _new in
                        if !_new
                        {
                            viewModel.selectedSessionDetail = nil
                        }
                    }
                )
            )
            .frame(width: 800, height: 600)
        }
    }

    // builds the win rate label for the stat card
    private func winRateText(from data: TTTAnalyticsData) -> String
    {
        if data.totalGames <= 0
        {
            return "0%"
        }

        let _wins = Double(data.wins)
        let _total = Double(data.totalGames)
        let _percentage = (_wins / _total) * 100
        return String(format: "%.1f%%", _percentage)
    }

    private func accuracyProgressionValues() -> [Double]
    {
        if viewModel.allSessions.isEmpty
        {
            return []
        }

        let _limit = min(20, viewModel.allSessions.count)
        let _recent = Array(viewModel.allSessions.prefix(_limit)).reversed()
        var _values: [Double] = []

        for _session in _recent
        {
            _values.append(_session.averageAccuracy * 100.0)
        }

        return _values
    }
}

struct TTTSessionRowView: View
{
    let session: TTTSessionSummary

    var body: some View
    {
        HStack
        {
            VStack(alignment: .leading, spacing: 4)
            {
                Text("\(session.totalGames) games")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)

                Text(DateFormatter.shortDateTime.string(from: session.sessionDate))
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4)
            {
                if let _depth = session.aiDepth
                {
                    Label("Depth: \(_depth)", systemImage: "brain")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                }

                if let _duration = session.duration
                {
                    Text(DateComponentsFormatter.abbrev.string(from: _duration) ?? "")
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

fileprivate struct TTTStatCard: View
{
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View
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

            ProgressView(value: 1.0)
                .progressViewStyle(.linear)
                .tint(color.opacity(0.75))
                .opacity(0.35)
        }
        .padding(16)
        .appleGlassBackground(cornerRadius: 18, material: .ultraThinMaterial)
    }
}

struct TTTSessionDetailView: View
{
    let session: TTTSessionDetail
    @Binding var isPresented: Bool

    private var gamesPlayed: Int
    {
        session.games.count
    }

    private var wins: Int
    {
        session.games.filter { $0.result == "win" }.count
    }

    private var losses: Int
    {
        session.games.filter { $0.result == "loss" }.count
    }

    private var draws: Int
    {
        session.games.filter { $0.result == "draw" }.count
    }

    private var winRate: Double
    {
        if gamesPlayed == 0
        {
            return 0.0
        }
        return Double(wins) / Double(gamesPlayed) * 100.0
    }

    private var averageAccuracy: Double
    {
        if session.games.isEmpty
        {
            return 0.0
        }

        let _total = session.games.map { $0.humanAccuracy }.reduce(0, +)
        return _total / Double(session.games.count)
    }

    private var aiDepthString: String
    {
        session.aiDepth.map(String.init) ?? "N/A"
    }

    var body: some View
    {
        SessionDetailContainer(title: "TicTacToe Session Details", isPresented: $isPresented)
        {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2), spacing: 16)
            {
                TTTStatCard(title: "Games Played", value: "\(gamesPlayed)", icon: "gamecontroller.fill", color: .blue)
                TTTStatCard(title: "Wins", value: "\(wins)", icon: "crown.fill", color: .yellow)
                TTTStatCard(title: "Losses", value: "\(losses)", icon: "xmark.circle.fill", color: .red)
                TTTStatCard(title: "Draws", value: "\(draws)", icon: "equal.circle.fill", color: .gray)
                TTTStatCard(title: "Win Rate", value: String(format: "%.1f%%", winRate), icon: "percent", color: .purple)
                TTTStatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", averageAccuracy * 100), icon: "target", color: .cyan)
                TTTStatCard(title: "AI Depth", value: aiDepthString, icon: "brain", color: .mint)
            }
            .padding(.horizontal)

            VStack(alignment: .leading, spacing: 16)
            {
                Text("Session Information")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                    .padding(.horizontal)

                VStack(spacing: 12)
                {
                    InfoRowView(label: "Started", value: DateFormatter.shortDateTime.string(from: session.startDate))
                    InfoRowView(label: "Ended", value: session.endDate.map(DateFormatter.shortDateTime.string) ?? "In Progress")

                    if let _duration = session.duration
                    {
                        InfoRowView(label: "Duration", value: DateComponentsFormatter.abbrev.string(from: _duration) ?? "")
                    }

                    InfoRowView(label: "AI Depth", value: aiDepthString)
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

            if !session.games.isEmpty
            {
                VStack(alignment: .leading, spacing: 16)
                {
                    Text("Games (\(session.games.count))")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(AppColors.primaryText)
                        .padding(.horizontal)

                    ForEach(session.games, id: \.gameId)
                    { _game in
                        GameRow(game: _game)
                            .padding(.horizontal)
                    }
                }
            }
        }
        .frame(width: 800, height: 600)
    }

    fileprivate struct InfoRowView: View
    {
        let label: String
        let value: String

        var body: some View
        {
            HStack
            {
                Text(label)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(AppColors.textOpacity85)
                    .frame(width: 140, alignment: .leading)

                Spacer()

                Text(value)
                    .font(.subheadline)
                    .foregroundColor(AppColors.primaryText)
            }
        }
    }

    fileprivate struct GameRow: View
    {
        let game: TTTGameSummary

        var body: some View
        {
            HStack(spacing: 16)
            {
                VStack(alignment: .leading, spacing: 4)
                {
                    Text("Game \(game.gameId)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(AppColors.primaryText)

                    Text("Result: \(game.result.capitalized)")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                }

                Spacer()

                if let _duration = game.duration
                {
                    Text(DateComponentsFormatter.abbrev.string(from: _duration) ?? "")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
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
}

extension TTTSessionDetail: Identifiable
{
    var id: Int64
    {
        sessionId
    }
}

private extension DateFormatter
{
    static let shortDateTime: DateFormatter =
    {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()
}

private extension DateComponentsFormatter
{
    static let abbrev: DateComponentsFormatter =
    {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.minute, .second]
        f.unitsStyle = .abbreviated
        return f
    }()
}
