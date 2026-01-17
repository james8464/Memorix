import SwiftUI
import Foundation

struct FlashcardReviewStatsView: SwiftUI.View
{
    let selectedSetId: Int?

    @State private var analyticsData: FRAnalyticsData?
    @State private var allSessions: [FRSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: FRSessionDetail? = nil
    @State private var isPrimingSession = true
    @ObservedObject private var loginPersistence = LoginPersistenceManager.shared

    private let frDao = FRSessionDAO.shared

    var body: some SwiftUI.View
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
                                                Text("\(_session.cardsReviewed) cards")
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
                                                    if _session.cardsReviewed > 0
                                                    {
                                                        let _correct = Double(_session.correct)
                                                        let _reviewed = Double(_session.cardsReviewed)
                                                        _accuracy = (_correct / _reviewed) * 100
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
                                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                .fill(Color.clear)
                                                .glassEffect(.regular, in: .rect(cornerRadius: 12))
                                        )
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                .stroke(AppColors.borderColor, lineWidth: 1)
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
            Task
            {
                isPrimingSession = true
                await retryLoadAnalytics()
                isPrimingSession = false
            }
        }
        .sheet(item: $selectedSessionDetail)
        { _detail in
            FRSessionDetailView(
                session: _detail,
                isPresented: isDetailPresented
            )
            .frame(width: 800, height: 600)
        }
    }
    
    private func ensureUserSession()
    {
        if UserSession.currentUsername == nil,
           loginPersistence.hasValidRememberedLogin,
           let username = loginPersistence.rememberedUsername
        {
            UserSession.setCurrentUsername(username)
        }
    }
    
    private func retryLoadAnalytics() async
    {
        var attempt = 0
        let maxAttempts = 5
        let baseDelay: TimeInterval = 0.1
        
        while attempt < maxAttempts
        {
            ensureUserSession()
            
            if UserSession.currentUsername != nil
            {
                await MainActor.run
                {
                    loadAnalyticsData()
                }
                return
            }
            
            attempt += 1
            let delay = baseDelay * pow(2.0, Double(attempt - 1))
            do
            {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            catch
            {
            }
        }
        
        await MainActor.run
        {
            ensureUserSession()
            loadAnalyticsData()
        }
    }

    private func loadAnalyticsData()
    {
        errorMessage = nil
        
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

    private func presentSessionDetail(sessionId: Int64)
    {
        selectedSessionDetail = frDao.getSessionDetail(sessionId: sessionId)
    }
}
private extension FlashcardReviewStatsView
{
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
                        value: {
                            if let endedAt = session.endedAt {
                                return DateFormatter.shortDateTime.string(from: endedAt)
                            } else {
                                return "In Progress"
                            }
                        }()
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
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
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


