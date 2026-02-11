
import Foundation
import Combine
import SQLite

final class TicTacToeStatsViewModel: ObservableObject //OBJECTIVE ST-1.1
{
    @Published var analyticsData: TTTAnalyticsData?
    @Published var allSessions: [TTTSessionSummary] = []
    @Published var errorMessage: String?
    @Published var selectedSessionDetail: TTTSessionDetail?

    private var selectedSetId: Int?
    private var isPrimingSession = true

    private let loginPersistence = LoginPersistence.shared
    private let tttDAO = TTTSessionDAO.shared

    // constructor
    init(selectedSetId: Int? = nil)
    {
        self.selectedSetId = selectedSetId
    }

    // updates the set scope and reloads analytics
    func updateSelectedSetId(_ newSetId: Int?)
    {
        selectedSetId = newSetId
        loadAnalyticsData()
    }

    // primes user session and retries analytics load
    func primeAndRetryLoad() async
    {
        isPrimingSession = true
        await retryLoadAnalytics()
        isPrimingSession = false
    }

    // opens the detail sheet for a chosen session
    func presentSessionDetail(sessionId: Int64)
    {
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _detail = self.tttDAO.getSessionDetail(sessionId: sessionId)
            DispatchQueue.main.async
            {
                self.selectedSessionDetail = _detail
            }
        }
    }

    // ensures user session is set if there's a remembered login
    private func ensureUserSession()
    {
        if UserSession.currentUsername == nil, loginPersistence.hasValidRememberedLogin, let username = loginPersistence.rememberedUsername
        {
            UserSession.setCurrentUsername(username)
        }
    }

    // retries loading analytics with exponential backoff until user session is available
    private func retryLoadAnalytics() async
    {
        var _attempt = 0
        let _maxAttempts = 5
        let _baseDelay: TimeInterval = 0.1

        while _attempt < _maxAttempts
        {
            // tries to establish the current user session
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
            let _delay = _baseDelay * pow(2.0, Double(_attempt - 1))

            do
            {
                try await Task.sleep(nanoseconds: UInt64(_delay * 1_000_000_000))
            }
            catch
            {
                // if sleep fails, it keeps trying
            }
        }

        await MainActor.run
        {
            ensureUserSession()
            loadAnalyticsData()
        }
    }

    // loads tic tac toe analytics and recent sessions for the chosen set scope
    private func loadAnalyticsData()
    {
        errorMessage = nil

        // primes user session before reading user id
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

        let _userId = _ids.userId
        let _setId: Int
        if let _selectedSetId = selectedSetId
        {
            _setId = _selectedSetId
        }
        else
        {
            _setId = Int(_ids.setId)
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            let _data = self.tttDAO.getAnalyticsData(userId: Int(_userId), setId: _setId)
            let _sessions = self.tttDAO.getAllSessions(userId: Int(_userId), setId: _setId)

            DispatchQueue.main.async
            {
                self.analyticsData = _data
                self.allSessions = _sessions

                if _data == nil
                {
                    self.errorMessage = "No analytics data available"
                }
            }
        }
    }

    // gets user id and set id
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
        let _latestSetId: Int64
        if let _resolvedLatestSetId = _setRow?.first as? Int64
        {
            _latestSetId = _resolvedLatestSetId
        }
        else
        {
            _latestSetId = 0
        }

        let _resolvedSetId: Int64
        if let _selectedSetId: Int = selectedSetId
        {
            _resolvedSetId = Int64(_selectedSetId)
        }
        else
        {
            _resolvedSetId = _latestSetId
        }

        return (_userIdValue, _resolvedSetId)
    }
}
