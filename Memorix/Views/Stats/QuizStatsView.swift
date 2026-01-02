// humanised

import SwiftUI
import Foundation

struct QuizStatsView: View
{
    let selectedSetId: Int?
    @State private var analyticsData: QuizAnalyticsData?
    @State private var allSessions: [QuizSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: QuizSessionDetail? = nil
    @State private var isPrimingSession = true
    @ObservedObject private var loginPersistence = LoginPersistenceManager.shared

    private let quizDao = QuizSessionDAO.shared

    var body: some View
    {
        ScrollView
        {
            VStack(alignment: .leading, spacing: 20)
            {
                if let _error = errorMessage
                {
                    StatsEmptyStateView(
                        title: "Unable to load analytics",
                        message: _error,
                        icon: "exclamationmark.triangle",
                        actionTitle: nil,
                        action: nil
                    )
                }
                else if let _data = analyticsData
                {
                    VStack(alignment: .leading, spacing: 24)
                    {
                        StatsHeader(
                            title: "Quiz Analytics",
                            subtitle: "Session performance and learning insights"
                        )

                    LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 220), spacing: 16)],
                        spacing: 16
                    )
                    {
                        StatCard(title: "Total Sessions", value: "\(_data.totalSessions)", icon: "doc.on.clipboard", color: .blue)
                        StatCard(title: "Total Questions", value: "\(_data.totalQuestions)", icon: "list.number", color: .green)
                        StatCard(title: "Correct", value: "\(_data.totalCorrect)", icon: "checkmark.circle.fill", color: .teal)
                        StatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", _data.averageAccuracy * 100), icon: "target", color: .purple)
                    }

                    if !allSessions.isEmpty
                    {
                            StatsSection(
                                title: "All Sessions",
                                subtitle: "Tap to open details"
                            )
                            {
                                LazyVStack(spacing: 10)
                            {
                                ForEach(allSessions, id: \.sessionId)
                                { _session in
                                    Button(action:
                                    {
                                        presentSessionDetail(sessionId: _session.sessionId)
                                    })
                                    {
                                        HStack
                                        {
                                            VStack(alignment: .leading, spacing: 4)
                                            {
                                                Text("\(_session.questionsTotal) questions")
                                                    .font(.headline)
                                                    .fontWeight(.semibold)
                                                    .foregroundColor(AppColors.primaryText)
                                                Text(DateFormatter.shortDateTime.string(from: _session.sessionDate))
                                                    .font(.caption)
                                                    .foregroundColor(AppColors.textOpacity70)
                                            }
                                            Spacer()
                                            Text(
                                                {
                                                    let _accuracy: Double
                                                    if _session.questionsTotal > 0
                                                    {
                                                        let _correct = Double(_session.questionsCorrect)
                                                        let _total = Double(_session.questionsTotal)
                                                        _accuracy = (_correct / _total) * 100
                                                    }
                                                    else
                                                    {
                                                        _accuracy = 0
                                                    }
                                                    return String(format: "%.0f%%", _accuracy)
                                                }()
                                            )
                                                .font(.caption)
                                                .foregroundColor(AppColors.textOpacity70)
                                        }
                                        .padding()
                                        .background(
                                            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                                                .fill(.ultraThinMaterial)
                                        )
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                                                .stroke(AppColors.borderColor, lineWidth: 1)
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
            // Retry mechanism to handle initialization timing
            isPrimingSession = true
            await retryLoadAnalytics()
            isPrimingSession = false
        }
        .onChange(of: selectedSetId)
        {
            loadAnalyticsData()
        }
        .onChange(of: loginPersistence.rememberedUsername)
        {
            // Retry loading when user session becomes available
            Task
            {
                isPrimingSession = true
                await retryLoadAnalytics()
                isPrimingSession = false
            }
        }
        .sheet(item: $selectedSessionDetail)
        { _detail in
            QuizSessionDetailView(
                session: _detail,
                isPresented: Binding(
                    get:
                    {
                        selectedSessionDetail != nil
                    },
                    set:
                    { _new in
                        if !_new
                        {
                            selectedSessionDetail = nil
                        }
                    }
                )
            )
            .frame(width: 800, height: 600)
        }
    }
    
    // ensures user session is set if there's a remembered login
    private func ensureUserSession()
    {
        if UserSession.currentUsername == nil,
           loginPersistence.hasValidRememberedLogin,
           let username = loginPersistence.rememberedUsername
        {
            UserSession.setCurrentUsername(username)
        }
    }
    
    // retries loading analytics with exponential backoff until user session is available
    private func retryLoadAnalytics() async
    {
        var attempt = 0
        let maxAttempts = 5
        let baseDelay: TimeInterval = 0.1
        
        while attempt < maxAttempts
        {
            // Ensure user session is set
            ensureUserSession()
            
            // Check if user session is now available
            if UserSession.currentUsername != nil
            {
                // User session is available, load analytics
                await MainActor.run
                {
                    loadAnalyticsData()
                }
                return
            }
            
            // Wait before retrying with exponential backoff
            attempt += 1
            let delay = baseDelay * pow(2.0, Double(attempt - 1))
            do
            {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            catch
            {
                // if sleep fails, just continue
            }
        }
        
        // After max attempts, try one more time
        await MainActor.run
        {
            ensureUserSession()
            loadAnalyticsData()
        }
    }

    // loads quiz analytics and recent sessions for the chosen set scope
    private func loadAnalyticsData()
    {
        errorMessage = nil
        
        // Ensure user session is set before checking
        ensureUserSession()

        guard let _ids = getUserIdAndSetId() else
        {
            if isPrimingSession
            {
                return
            }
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
extension QuizSessionDetail: Identifiable
{
    var id: Int64
    {
        sessionId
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

struct QuizSessionDetailView: View
{
    let session: QuizSessionDetail
    @Binding var isPresented: Bool

    var body: some View
    {
        SessionDetailContainer(title: "Quiz Session Details", isPresented: $isPresented)
        {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2), spacing: 16)
            {
                StatCard(title: "Questions", value: "\(session.questionsTotal)", icon: "list.number", color: .blue)
                StatCard(title: "Correct", value: "\(session.questionsCorrect)", icon: "checkmark.circle.fill", color: .green)
                StatCard(title: "Mode", value: session.mode.capitalized, icon: "text.cursor", color: .mint)
                StatCard(title: "Typed Answers", value: "\(session.typedAnswers)", icon: "keyboard", color: .orange)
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
                    InfoRow(label: "Ended", value: session.endedAt.map(DateFormatter.shortDateTime.string) ?? "In Progress")
                    if let _duration = session.duration
                    {
                        InfoRow(label: "Duration", value: DateComponentsFormatter.abbrev.string(from: _duration) ?? "")
                    }
                    InfoRow(label: "Almost Accepted", value: "\(session.almostAccepted)")
                }
                .padding()
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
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

private extension DateComponentsFormatter {
    static let abbrev: DateComponentsFormatter = {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.hour, .minute, .second]
        f.unitsStyle = .abbreviated
        return f
    }()
}


