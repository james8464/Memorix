import SwiftUI
import Foundation

struct FlashcardReviewStatsView: SwiftUI.View
{
    let selectedSetId: Int?

    @StateObject private var vm = FlashcardReviewStatsViewModel()
    @ObservedObject private var loginPersistence = LoginPersistenceManager.shared

    init(selectedSetId: Int? = nil)
    {
        self.selectedSetId = selectedSetId
    }

    var body: some SwiftUI.View
    {
        ScrollView
        {
            VStack(alignment: .leading, spacing: 20)
            {
                if let _error = vm.errorMessage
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
                    VStack(alignment: .leading, spacing: 24)
                    {
                        StatsHeader(
                            title: "Flashcard Review Analytics",
                            subtitle: "Review performance and progress insights"
                        )

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 220), spacing: 16)],
                            spacing: 16
                        )
                        {
                            StatCard(title: "Total Sessions", value: "\(_data.totalSessions)", icon: "rectangle.stack", color: .blue)
                            StatCard(title: "Cards Reviewed", value: "\(_data.totalReviewed)", icon: "square.on.square", color: .green)
                            StatCard(title: "Correct", value: "\(_data.totalCorrect)", icon: "checkmark.seal.fill", color: .teal)
                            StatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", _data.averageAccuracy * 100), icon: "target", color: .purple)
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
                                            HStack
                                            {
                                                VStack(alignment: .leading, spacing: 4)
                                                {
                                                    Text("\(_session.cardsReviewed) cards")
                                                        .font(.headline)
                                                        .fontWeight(.semibold)
                                                        .foregroundColor(AppColors.primaryText)

                                                    Text(DateFormatter.shortDateTime.string(from: _session.sessionDate))
                                                        .font(.caption)
                                                        .foregroundColor(AppColors.textOpacity70)
                                                }

                                                Spacer()

                                                Text(sessionAccuracyText(_session))
                                                    .font(.caption)
                                                    .foregroundColor(AppColors.textOpacity70)
                                            }
                                            .padding()
                                            .background(
                                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                                    .fill(Color.clear)
                                                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
                                            )
                                            .overlay(
                                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                                    .stroke(AppColors.borderColor, lineWidth: 1)
                                            )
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
                else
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
            .padding(.vertical)
        }
        .scrollIndicators(.never)
        .task
        {
            vm.isPrimingSession = true
            await vm.retryLoadAnalytics(selectedSetId: selectedSetId)
            vm.isPrimingSession = false
        }
        .onChange(of: selectedSetId)
        { _, _ in
            vm.loadAnalyticsData(selectedSetId: selectedSetId)
        }
        .onChange(of: loginPersistence.rememberedUsername)
        { _, _ in
            Task
            {
                vm.isPrimingSession = true
                await vm.retryLoadAnalytics(selectedSetId: selectedSetId)
                vm.isPrimingSession = false
            }
        }
        .sheet(item: $vm.selectedSessionDetail)
        { _detail in
            FRSessionDetailView(session: _detail, isPresented: isDetailPresented)
                .frame(width: 800, height: 600)
        }
    }

    private func sessionAccuracyText(_ session: FRSessionSummary) -> String
    {
        let accuracy: Double
        if session.cardsReviewed > 0
        {
            accuracy = (Double(session.correct) / Double(session.cardsReviewed)) * 100
        }
        else
        {
            accuracy = 0
        }
        return String(format: "%.0f%%", accuracy)
    }
}

private extension FlashcardReviewStatsView
{
    var isDetailPresented: Binding<Bool>
    {
        Binding(
            get: { vm.selectedSessionDetail != nil },
            set:
            { _new in
                if !_new
                {
                    vm.selectedSessionDetail = nil
                }
            }
        )
    }
}

extension FRSessionDetail: Identifiable
{
    var id: Int64
    {
        sessionId
    }
}

struct FRSessionDetailView: SwiftUI.View
{
    let session: FRSessionDetail
    @Binding var isPresented: Bool

    var body: some SwiftUI.View
    {
        SessionDetailContainer(title: "Review Session Details", isPresented: $isPresented)
        {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2),
                spacing: 16
            )
            {
                StatCard(title: "Reviewed", value: "\(session.cardsReviewed)", icon: "square.on.square", color: .blue)
                StatCard(title: "Correct", value: "\(session.correct)", icon: "checkmark.seal.fill", color: .green)
                StatCard(title: "Incorrect", value: "\(session.incorrect)", icon: "xmark.circle.fill", color: .red)
                StatCard(title: "Avg Difficulty", value: String(format: "%.1f", session.avgDifficulty), icon: "chart.bar.fill", color: .purple)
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
                    InfoRow(label: "Started", value: DateFormatter.shortDateTime.string(from: session.startedAt))

                    InfoRow(
                        label: "Ended",
                        value: {
                            if let endedAt = session.endedAt
                            {
                                return DateFormatter.shortDateTime.string(from: endedAt)
                            }
                            return "In Progress"
                        }()
                    )

                    if let _duration = session.duration
                    {
                        InfoRow(label: "Duration", value: DateComponentsFormatter.abbrev.string(from: _duration) ?? "")
                    }

                    InfoRow(label: "Scheduled Tomorrow", value: "\(session.scheduledTomorrow)")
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
        }
    }

    private struct InfoRow: SwiftUI.View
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
                    .frame(width: 140, alignment: .leading)

                Spacer()

                Text(value)
                    .font(.subheadline)
                    .foregroundColor(AppColors.primaryText)
            }
        }
    }
}

private extension DateFormatter
{
    static let shortDateTime: DateFormatter =
    {
        let _f = DateFormatter()
        _f.dateStyle = .short
        _f.timeStyle = .short
        return _f
    }()
}

private extension DateComponentsFormatter
{
    static let abbrev: DateComponentsFormatter =
    {
        let _f = DateComponentsFormatter()
        _f.allowedUnits = [.hour, .minute, .second]
        _f.unitsStyle = .abbreviated
        return _f
    }()
}
