import Foundation
import SQLite

// manages memory ladder statistics and analytics data for the view
final class MemoryLadderStatsViewModel: ObservableObject //OBJECTIVE ST-1.1
{
    // stores the analytics data for memory ladder
    @Published var analyticsData: MLAnalyticsData? = nil

    // holds all session summaries
    @Published var allSessions: [MLSessionSummary] = []

    // contains error messages to display
    @Published var errorMessage: String? = nil

    // controls session detail presentation
    @Published var showSessionDetail: Bool = false

    // stores the detail of the selected session
    @Published var selectedSessionDetail: MLSessionDetail? = nil

    // indicates if it is the initial loading session
    @Published var isPrimingSession: Bool = true

    private let loginPersistence: LoginPersistence = LoginPersistence.shared
    private let mlDao: LadderSessionDao = LadderSessionDao.shared

    // ensures there is a current user session by checking persisted login
    func ensureUserSession()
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

    // retries loading analytics until a user session is available or max attempts reached
    func retryLoadAnalytics(selectedSetId: Int?) async
    {
        var _attempt: Int = 0
        let _maxAttempts: Int = 5
        let _baseDelay: TimeInterval = 0.1

        while _attempt < _maxAttempts
        {
            // restores the session when remembered login is available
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

        guard let _ids = self.getUserIdAndSetId(selectedSetId: selectedSetId) else
        {
            if self.isPrimingSession
            {
                return
            }

            self.errorMessage = "No user logged in"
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
            // fetches analytics data and session list
            let _data: MLAnalyticsData? = self.mlDao.getAnalyticsData(userId: Int(_userId), setId: _setScope)
            let _sessions: [MLSessionSummary] = self.mlDao.getAllSessions(userId: Int(_userId), setId: _setScope)

            DispatchQueue.main.async
            {
                self.analyticsData = _data
                self.allSessions = _sessions

                if let _d: MLAnalyticsData = _data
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

    // presents detailed information for a given session id
    func presentSessionDetail(sessionId: Int64)
    {
        DispatchQueue.global(qos: .userInitiated).async
        {
            // fetches session detail for display
            let _detail: MLSessionDetail? = self.mlDao.getSessionDetail(sessionId: sessionId)

            DispatchQueue.main.async
            {
                self.selectedSessionDetail = _detail
                self.showSessionDetail = true
            }
        }
    }

    // returns user id and set id for the current session scope
    private func getUserIdAndSetId(selectedSetId: Int?) -> (userId: Int64, setId: Int64)?
    {
        // requires a logged in username
        guard let _username: String = UserSession.currentUsername else
        {
            return nil
        }

        // ensures the database exists before opening a connection
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return nil
        }

        // opens a direct database connection
        guard let _database: Connection = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }

        // enables foreign key rules
        do
        {
            try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch
        {
            // ignores foreign key pragma failure
        }

        let _sql: String =
            """
            SELECT id
            FROM users
            WHERE username = ?
            LIMIT 1
            """

        let _statement = try? _database.prepare(_sql, [_username])
        let _row = _statement?.makeIterator().next()

        // checks that a row was returned
        guard let _firstRow = _row, _firstRow.count > 0 else
        {
            return nil
        }

        // extracts the user id with explicit casting
        let _userId: Int64
        if let _value: Int64 = _firstRow[0] as? Int64
        {
            _userId = _value
        }
        else if let _value: Int = _firstRow[0] as? Int
        {
            _userId = Int64(_value)
        }
        else
        {
            return nil
        }

        // keeps set scope consistent with the caller
        let _setScope: Int
        if let _selectedSetId = selectedSetId
        {
            _setScope = _selectedSetId
        }
        else
        {
            _setScope = 0
        }
        return (_userId, Int64(_setScope))
    }
}
