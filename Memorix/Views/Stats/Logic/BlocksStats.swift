import Foundation
import SQLite

// manages blocks statistics and analytics data for the view
final class BlocksStatsViewModel: ObservableObject //OBJECTIVE ST-1.1
{
    // stores the analytics data for blocks
    @Published var analyticsData: BlocksAnalyticsData? = nil

    // holds all session summaries
    @Published var allSessions: [BlocksSessionSummary] = []

    // contains error messages to display
    @Published var errorMessage: String? = nil

    // stores the detail of the selected session
    @Published var selectedSessionDetail: BlocksSessionDetail? = nil

    // indicates if it is the initial loading session
    @Published var isPrimingSession: Bool = true

    private let blocksDao = BlocksSessionDAO.shared

    // presents detailed information for a given session id
    func presentSessionDetail(sessionId: Int64)
    {
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _detail: BlocksSessionDetail? = self.blocksDao.getSessionDetail(sessionId: sessionId)

            DispatchQueue.main.async
            {
                self.selectedSessionDetail = _detail
            }
        }
    }

    // retries loading analytics with exponential backoff until user session is available or max attempts reached
    func retryLoadAnalytics(selectedSetId: Int?) async
    {
        var _attempt: Int = 0
        let _maxAttempts: Int = 5
        let _baseDelay: TimeInterval = 0.1

        while _attempt < _maxAttempts
        {
            self.ensureUserSession()

            if UserSession.currentUsername != nil
            {
                await MainActor.run
                {
                    self.loadAnalytics(selectedSetId: selectedSetId)
                }

                return
            }

            _attempt += 1
            let _delay: TimeInterval = _baseDelay * pow(2.0, Double(_attempt - 1))

            do
            {
                try await Task.sleep(nanoseconds: UInt64(_delay * 1_000_000_000))
            }
            catch
            {
            }
        }

        await MainActor.run
        {
            self.ensureUserSession()
            self.loadAnalytics(selectedSetId: selectedSetId)
        }
    }

    // loads analytics data and session summaries for the current user and selected set
    func loadAnalytics(selectedSetId: Int?)
    {
        self.errorMessage = nil
        self.ensureUserSession()

        guard let _ids = self.getUserIdAndSetId() else
        {
            if self.isPrimingSession
            {
                return
            }

            self.errorMessage = "No user logged in"
            self.isPrimingSession = false
            return
        }

        let _userId: Int64 = _ids.userId
        let _setScope: Int
        if let _selectedSetId = selectedSetId
        {
            _setScope = _selectedSetId
        }
        else
        {
            _setScope = 0
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            let _data = self.blocksDao.getAnalyticsData(userId: Int(_userId), setId: _setScope)
            let _sessions = self.blocksDao.getAllSessions(userId: Int(_userId), setId: _setScope)

            DispatchQueue.main.async
            {
                self.analyticsData = _data
                self.allSessions = _sessions
                self.isPrimingSession = false

                if let _d = _data
                {
                    if _d.totalSessions == 0
                    {
                        self.analyticsData = nil
                        self.allSessions = []
                        self.errorMessage = "No analytics data available"
                    }
                }
                else
                {
                    self.errorMessage = "No analytics data available"
                }
            }
        }
    }

    // ensures there is a current user session by checking persisted login
    private func ensureUserSession()
    {
        let _loginPersistence = LoginPersistence.shared

        if UserSession.currentUsername == nil
        {
            if _loginPersistence.hasValidRememberedLogin
            {
                if let _username = _loginPersistence.rememberedUsername
                {
                    UserSession.setCurrentUsername(_username)
                }
            }
        }
    }

    // retrieves the user id and latest set id for the current user
    private func getUserIdAndSetId() -> (userId: Int64, setId: Int64)?
    {
        guard let _username = UserSession.currentUsername else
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
            WHERE _username = ?
            LIMIT 1
            """

        let _userStatement = try? _database.prepare(_userSql, [_username])
        let _userRow = _userStatement?.makeIterator().next()

        guard let _userIdValue = _userRow?.first as? Int64 else
        {
            return nil
        }

        let _userId: Int64 = _userIdValue

        let _setSql: String =
            """
            SELECT id
            FROM flashcard_sets
            WHERE user_id = ?
            ORDER BY id DESC
            LIMIT 1
            """

        let _setStatement = try? _database.prepare(_setSql, [_userId])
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

        return (_userId, _setId)
    }
}
