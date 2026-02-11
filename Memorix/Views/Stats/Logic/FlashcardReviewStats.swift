import Foundation
import SQLite

// manages flashcard review statistics and analytics data for the view
final class FlashcardReviewStatsViewModel: ObservableObject //OBJECTIVE ST-1.1
{
    // stores the analytics data for flashcard review
    @Published var analyticsData: FRAnalyticsData? = nil

    // holds all session summaries
    @Published var allSessions: [FRSessionSummary] = []

    // contains error messages to display
    @Published var errorMessage: String? = nil

    // stores the detail of the selected session
    @Published var selectedSessionDetail: FRSessionDetail? = nil

    // indicates if it is the initial loading session
    @Published var isPrimingSession: Bool = true

    private let frDao: FRSessionDAO = FRSessionDAO.shared
    private let loginPersistence: LoginPersistence = LoginPersistence.shared

    // retries loading analytics until a user session is available or max attempts reached
    func retryLoadAnalytics(selectedSetId: Int?) async
    {
        var _attempt: Int = 0
        let _maxAttempts: Int = 5
        let _baseDelay: TimeInterval = 0.1

        while _attempt < _maxAttempts
        {
            // ensures the session is restored when remembered login is available
            self.ensureUserSession()

            if UserSession.currentUsername != nil
            {
                // loads analytics on the main actor
                await MainActor.run
                {
                    self.loadAnalyticsData(selectedSetId: selectedSetId)
                }

                return
            }

            _attempt += 1
            let _delay: TimeInterval = _baseDelay * pow(2.0, Double(_attempt - 1))

            do
            {
                // waits before the next attempt
                try await Task.sleep(nanoseconds: UInt64(_delay * 1_000_000_000))
            }
            catch
            {
                // ignores task cancellation
            }
        }

        // performs a final attempt after retries are exhausted
        await MainActor.run
        {
            self.ensureUserSession()
            self.loadAnalyticsData(selectedSetId: selectedSetId)
        }
    }

    // loads analytics data and session summaries for the current user and selected set
    func loadAnalyticsData(selectedSetId: Int?)
    {
        // clears previous errors
        self.errorMessage = nil

        // ensures the user session is available
        self.ensureUserSession()

        guard let _ids = self.getUserIdAndSetId() else
        {
            if self.isPrimingSession
            {
                return
            }

            self.errorMessage = "No user logged in"
            return
        }

        let _setId: Int
        if let _selectedSetId = selectedSetId
        {
            _setId = _selectedSetId
        }
        else
        {
            _setId = 0
        }

        // fetches analytics data and session list
        self.analyticsData = frDao.getAnalyticsData(userId: Int(_ids.userId), setId: _setId)
        self.allSessions = frDao.getAllSessions(userId: Int(_ids.userId), setId: _setId)

        if let _data: FRAnalyticsData = self.analyticsData
        {
            if _data.totalSessions == 0
            {
                // clears empty results
                self.errorMessage = "No analytics data available"
                self.analyticsData = nil
                self.allSessions = []
            }
        }
        else
        {
            // reports missing analytics data
            self.errorMessage = "No analytics data available"
        }
    }

    // presents detailed information for a given session id
    func presentSessionDetail(sessionId: Int64)
    {
        // fetches session detail for display
        self.selectedSessionDetail = frDao.getSessionDetail(sessionId: sessionId)
    }

    // ensures there is a current user session by checking persisted login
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

    // returns user id and set id when available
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
