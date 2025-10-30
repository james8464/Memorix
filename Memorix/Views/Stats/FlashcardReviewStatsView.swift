import SwiftUI
import Foundation

struct FlashcardReviewStatsView: View
{
    let selectedSetId: Int?

    @State private var analyticsData: FRAnalyticsData?
    @State private var allSessions: [FRSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: FRSessionDetail? = nil

    private let frDao = FRSessionDAO.shared

    var body: some View
    {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let error = errorMessage {
                    StatsEmptyStateView(
                        title: "Unable to load analytics",
                        message: error,
                        icon: "exclamationmark.triangle",
                        actionTitle: nil,
                        action: nil
                    )
                } else if let data = analyticsData {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Flashcard Review Analytics")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        Text("Review performance and progress insights")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        StatCard(title: "Total Sessions", value: "\(data.totalSessions)", icon: "rectangle.stack", color: .blue)
                        StatCard(title: "Cards Reviewed", value: "\(data.totalReviewed)", icon: "square.on.square", color: .green)
                        StatCard(title: "Correct", value: "\(data.totalCorrect)", icon: "checkmark.seal.fill", color: .teal)
                        StatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", data.averageAccuracy * 100), icon: "target", color: .purple)
                    }
                    .padding(.horizontal)

                    if !allSessions.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("All Sessions")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)

                            LazyVStack(spacing: 8) {
                                ForEach(allSessions, id: \.sessionId) { session in
                                    Button(action: {
                                        presentSessionDetail(sessionId: session.sessionId)
                                    }) {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("\(session.cardsReviewed) cards")
                                                    .font(.headline)
                                                    .fontWeight(.semibold)
                                                    .foregroundColor(AppColors.primaryText)
                                                Text(DateFormatter.shortDateTime.string(from: session.sessionDate))
                                                    .font(.caption)
                                                    .foregroundColor(AppColors.textOpacity70)
                                            }
                                            Spacer()
                                            Text(
                                                String(
                                                    format: "%.0f%%",
                                                    session.cardsReviewed > 0
                                                        ? Double(session.correct) / Double(session.cardsReviewed) * 100
                                                        : 0
                                                )
                                            )
                                                .font(.caption)
                                                .foregroundColor(AppColors.textOpacity70)
                                        }
                                        .padding()
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(Color.clear)
                                                .glassEffect(.regular, in: .rect(cornerRadius: 12))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .stroke(AppColors.borderColor, lineWidth: 1)
                                        )
                                    }
                                    .buttonStyle(SessionRowButtonStyle())
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                } else {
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
        .onAppear
        {
            loadAnalyticsData()
        }
        .onChange(of: selectedSetId)
        {
            loadAnalyticsData()
        }
        .sheet(item: $selectedSessionDetail)
        { detail in
            FRSessionDetailView(
                session: detail,
                isPresented: isDetailPresented
            )
            .frame(width: 800, height: 600)
        }
    }

    // loads flashcard review analytics and the recent sessions grid
    private func loadAnalyticsData()
    {
        errorMessage = nil

        guard let _ids = getUserIdAndSetId() else
        {
            errorMessage = "No user logged in"
            return
        }

        let _setId = selectedSetId ?? 0   // nil means All Sets

        analyticsData = frDao.getAnalyticsData(
            userId: Int(_ids.userId),
            setId: _setId
        )

        allSessions = frDao.getAllSessions(
            userId: Int(_ids.userId),
            setId: _setId
        )

        if let _data = analyticsData, _data.totalSessions == 0
        {
            errorMessage = "No analytics data available"
            analyticsData = nil
            allSessions = []
        }
        else if analyticsData == nil
        {
            errorMessage = "No analytics data available"
        }
    }

    // fetches a review session and opens its detail sheet
    private func presentSessionDetail(sessionId: Int64)
    {
        selectedSessionDetail = frDao.getSessionDetail(sessionId: sessionId)
    }
}
private extension FlashcardReviewStatsView
{
    // returns a binding that toggles the detail sheet presentation
    var isDetailPresented: Binding<Bool>
    {
        Binding(
            get:
            {
                self.selectedSessionDetail != nil
            },
            set:
            { _new in
                if !_new
                {
                    self.selectedSessionDetail = nil
                }
            }
        )
    }
}

extension FRSessionDetail: Identifiable
{
    var id: Int64 { sessionId }
}


struct FRSessionDetailView: View
{
    let session: FRSessionDetail
    @Binding var isPresented: Bool

    var body: some View
    {
        SessionDetailContainer(
            title: "Review Session Details",
            isPresented: $isPresented
        )
        {
            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: 16),
                    count: 2
                ),
                spacing: 16
            )
            {
                StatCard(
                    title: "Reviewed",
                    value: "\(session.cardsReviewed)",
                    icon: "square.on.square",
                    color: .blue
                )

                StatCard(
                    title: "Correct",
                    value: "\(session.correct)",
                    icon: "checkmark.seal.fill",
                    color: .green
                )

                StatCard(
                    title: "Incorrect",
                    value: "\(session.incorrect)",
                    icon: "xmark.circle.fill",
                    color: .red
                )

                StatCard(
                    title: "Avg Difficulty",
                    value: String(format: "%.1f", session.avgDifficulty),
                    icon: "chart.bar.fill",
                    color: .purple
                )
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
                    InfoRow(
                        label: "Started",
                        value: DateFormatter.shortDateTime.string(from: session.startedAt)
                    )

                    InfoRow(
                        label: "Ended",
                        value: session.endedAt.map(DateFormatter.shortDateTime.string) ?? "In Progress"
                    )

                    if let _duration = session.duration
                    {
                        InfoRow(
                            label: "Duration",
                            value: DateComponentsFormatter.abbrev.string(from: _duration) ?? ""
                        )
                    }

                    InfoRow(
                        label: "Scheduled Tomorrow",
                        value: "\(session.scheduledTomorrow)"
                    )
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 24))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .padding(.horizontal)
            }
        }
    }

    private struct InfoRow: View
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
}

private extension DateFormatter {
    static let shortDateTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()
}

private extension DateComponentsFormatter {
    static let abbrev: DateComponentsFormatter = {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.hour, .minute, .second]
        f.unitsStyle = .abbreviated
        return f
    }()
}


