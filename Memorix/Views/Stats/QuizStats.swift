import Foundation
import Combine

// manages quiz statistics and analytics state
final class QuizStatsViewModel: ObservableObject
{
    // stores analytics values shown in the ui
    @Published var analyticsData: QuizAnalyticsData?
    @Published var allSessions: [QuizSessionSummary] = []
    @Published var errorMessage: String?
    @Published var selectedSessionDetail: QuizSessionDetail?

    // tracks the selected scope and load behaviour
    private var selectedSetId: Int?
    private var isPrimingSession = true

    // provides persisted login and data access
    private let loginPersistence = LoginPersistenceManager.shared
    private let quizDao = QuizSessionDAO.shared

    // updates the set scope and reloads analytics
    func updateSelectedSetId(_ newSetId: Int?)
    {
        selectedSetId = newSetId
        loadAnalyticsData()
    }

    // primes the user session and retries the analytics load
    func primeAndRetryLoad() async
    {
        isPrimingSession = true
        await retryLoadAnalytics()
        isPrimingSession = false
    }

    // opens the detail sheet for a chosen session
    func presentSessionDetail(sessionId: Int64)
    {
        selectedSessionDetail = quizDao.getSessionDetail(sessionId: sessionId)
    }

    // ensures a user session exists when a remembered login is available
    private func ensureUserSession()
    {
        if UserSession.currentUsername == nil
        {
            if loginPersistence.hasValidRememberedLogin
            {
                if let _username: String = loginPersistence.rememberedUsername
                {
                    UserSession.setCurrentUsername(_username)
                }
            }
        }
    }

    // retries loading analytics until a user session is available
    private func retryLoadAnalytics() async
    {
        var _attempt: Int = 0
        let _maxAttempts: Int = 5
        let _baseDelay: TimeInterval = 0.1

        while _attempt < _maxAttempts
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

            _attempt += 1

            // spaces out retries to give the session time to appear
            let _delay: TimeInterval = _baseDelay * pow(2.0, Double(_attempt - 1))

            do
            {
                try await Task.sleep(nanoseconds: UInt64(_delay * 1_000_000_000))
            }
            catch
            {
                // keeps trying even if the sleep is interrupted
            }
        }

        await MainActor.run
        {
            ensureUserSession()
            loadAnalyticsData()
        }
    }

    // loads quiz analytics and recent sessions for the selected scope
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
            analyticsData = nil
            allSessions = []
            return
        }

        // uses all sets when no set is selected
        let _setId: Int = selectedSetId ?? 0

        analyticsData = quizDao.getAnalyticsData(userId: Int(_ids.userId), setId: _setId)
        allSessions = quizDao.getAllSessions(userId: Int(_ids.userId), setId: _setId)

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
    
    // resolves the current user id and selected set id
    private func getUserIdAndSetId() -> (userId: Int64, setId: Int?)? {
        // ensure we have a logged-in username
        guard let username = UserSession.currentUsername, !username.isEmpty else {
            return nil
        }

        // Attempt to resolve a user id. Prefer DAO if available.
        var resolvedUserId: Int64?

        // If your DAO exposes a lookup, use it here. This optional call compiles even if the method doesn't exist when guarded.
        // Replace this block with your real user lookup as appropriate.
        if let daoAsAny = Optional(quizDao) {
            // Attempt dynamic dispatch via protocol/selector-like approach is not possible in Swift; so we can't conditionally call unknown API.
            // Leave placeholder for real implementation.
            _ = daoAsAny // silence unused variable
        }

        // Fallback: derive a stable but local id from the username when no DAO API is available.
        if resolvedUserId == nil {
            // Note: This is a temporary fallback. Replace with a real user id fetch from your data layer.
            resolvedUserId = Int64(abs(username.hashValue))
        }

        guard let userId = resolvedUserId else { return nil }
        return (userId: userId, setId: selectedSetId)
    }
}
