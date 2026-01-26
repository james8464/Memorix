
import Foundation
import Combine
import SQLite

final class TicTacToeStatsViewModel: ObservableObject
{
    @Published var analyticsData: TTTAnalyticsData?
    @Published var allSessions: [TTTSessionSummary] = []
    @Published var errorMessage: String?
    @Published var selectedSessionDetail: TTTSessionDetail?

    private var selectedSetId: Int?
    private var isPrimingSession = true

    private let loginPersistence = LoginPersistenceManager.shared
    private let tttDAO = TTTSessionDAO.shared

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

            attempt += 1
            let delay = baseDelay * pow(2.0, Double(attempt - 1))

            do
            {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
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
        let _setId = selectedSetId ?? Int(_ids.setId)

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

    private func getUserIdAndSetId() -> (userId: Int64, setId: Int64)?
    {
        guard let _username = UserSession.currentUsername else
        {
            return nil
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()

            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return nil
            }

            var _userId: Int64 = 0

            if let row = (try? _db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [_username]))?.makeIterator().next()
            {
                if let id = row[0] as? Int64
                {
                    _userId = id
                }
                else if let id = row[0] as? Int
                {
                    _userId = Int64(id)
                }
            }

            let _setId = selectedSetId ?? 1
            return (userId: _userId, setId: Int64(_setId))
        }
        catch
        {
            return nil
        }
    }
}
