import Foundation
import Combine
import SQLite

// manages quiz statistics and analytics state
final class QuizStatsViewModel: ObservableObject //OBJECTIVE ST-1.1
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
    private let loginPersistence = LoginPersistence.shared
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
        let _setId: Int
        if let _selectedSetId = selectedSetId
        {
            _setId = _selectedSetId
        }
        else
        {
            _setId = 0
        }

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

    // resolves the current user id and latest set id for the logged in user
    private func getUserIdAndSetId() -> (userId: Int64, setId: Int64)?
    {
        guard let _username: String = UserSession.currentUsername else
        {
            return nil
        }

        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return nil
        }

        guard let _database: Connection = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }

        let _userSql: String =
            """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1
            """

        let _userStatement = try? _database.prepare(_userSql, [_username])
        let _userRow = _userStatement?.makeIterator().next()

        guard let _userIdValue = _userRow?.first as? Int64 else
        {
            return nil
        }

        let _setSql: String =
            """
            SELECT id
            FROM flashcard_sets
            WHERE user_id = ?
            ORDER BY id DESC
            LIMIT 1
            """

        let _setStatement = try? _database.prepare(_setSql, [_userIdValue])
        let _setRow = _setStatement?.makeIterator().next()
        let _setId: Int64
        if let _resolvedSetId = _setRow?.first as? Int64
        {
            _setId = _resolvedSetId
        }
        else
        {
            _setId = 0
        }

        return (_userIdValue, _setId)
    }
}
