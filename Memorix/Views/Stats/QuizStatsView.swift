import SwiftUI
import Foundation

struct QuizStatsView: View
{
    let selectedSetId: Int?
    @State private var analyticsData: QuizAnalyticsData?
    @State private var allSessions: [QuizSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: QuizSessionDetail? = nil

    private let quizDao = QuizSessionDAO.shared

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
                        Text("Quiz Analytics")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        Text("Session performance and learning insights")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)

                    LazyVGrid(
                        columns: [GridItem(.flexible()), GridItem(.flexible())],
                        spacing: 16
                    )
                    {
                        StatCard(title: "Total Sessions", value: "\(data.totalSessions)", icon: "doc.on.clipboard", color: .blue)
                        StatCard(title: "Total Questions", value: "\(data.totalQuestions)", icon: "list.number", color: .green)
                        StatCard(title: "Correct", value: "\(data.totalCorrect)", icon: "checkmark.circle.fill", color: .teal)
                        StatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", data.averageAccuracy * 100), icon: "target", color: .purple)
                    }
                    .padding(.horizontal)

                    if !allSessions.isEmpty
                    {
                        VStack(alignment: .leading, spacing: 12)
                        {
                            Text("All Sessions")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)

                            LazyVStack(spacing: 8)
                            {
                                ForEach(allSessions, id: \.sessionId) { session in
                                    Button(action:
                                    {
                                        presentSessionDetail(sessionId: session.sessionId)
                                    })
                                    {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("\(session.questionsTotal) questions")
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
                                                    session.questionsTotal > 0
                                                        ? Double(session.questionsCorrect) / Double(session.questionsTotal) * 100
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
            QuizSessionDetailView(
                session: detail,
                isPresented: Binding(
                    get: { selectedSessionDetail != nil },
                    set: { if !$0 { selectedSessionDetail = nil } }
                )
            )
            .frame(width: 800, height: 600)
        }
    }

    // loads quiz analytics and recent sessions for the chosen set scope
    private func loadAnalyticsData()
    {
        errorMessage = nil

        guard let _ids = getUserIdAndSetId() else
        {
            errorMessage = "No user logged in"
            return
        }

        let _setId = selectedSetId ?? 0   // nil means All Sets

        analyticsData = quizDao.getAnalyticsData(
            userId: Int(_ids.userId),
            setId: _setId
        )

        allSessions = quizDao.getAllSessions(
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

    // fetches a quiz session and opens the detail sheet
    private func presentSessionDetail(sessionId: Int64)
    {
        selectedSessionDetail = quizDao.getSessionDetail(sessionId: sessionId)
    }
}
extension QuizSessionDetail: Identifiable { var id: Int64 { sessionId } }


private extension DateFormatter {
    static let shortDateTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()
}

struct QuizSessionDetailView: View {
    let session: QuizSessionDetail
    @Binding var isPresented: Bool

    var body: some View {
        SessionDetailContainer(title: "Quiz Session Details", isPresented: $isPresented) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2), spacing: 16) {
                StatCard(title: "Questions", value: "\(session.questionsTotal)", icon: "list.number", color: .blue)
                StatCard(title: "Correct", value: "\(session.questionsCorrect)", icon: "checkmark.circle.fill", color: .green)
                StatCard(title: "Mode", value: session.mode.capitalized, icon: "text.cursor", color: .mint)
                StatCard(title: "Typed Answers", value: "\(session.typedAnswers)", icon: "keyboard", color: .orange)
            }
            .padding(.horizontal)

            VStack(alignment: .leading, spacing: 12) {
                Text("Session Information")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                    .padding(.horizontal)
                VStack(alignment: .leading, spacing: 12) {
                    InfoRow(label: "Started", value: DateFormatter.shortDateTime.string(from: session.startedAt))
                    InfoRow(label: "Ended", value: session.endedAt.map(DateFormatter.shortDateTime.string) ?? "In Progress")
                    if let duration = session.duration { InfoRow(label: "Duration", value: DateComponentsFormatter.abbrev.string(from: duration) ?? "") }
                    InfoRow(label: "Almost Accepted", value: "\(session.almostAccepted)")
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

    private struct InfoRow: View {
        let label: String
        let value: String
        var body: some View {
            HStack {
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

private extension DateComponentsFormatter {
    static let abbrev: DateComponentsFormatter = {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.hour, .minute, .second]
        f.unitsStyle = .abbreviated
        return f
    }()
}


