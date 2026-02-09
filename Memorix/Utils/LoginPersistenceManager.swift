import Foundation

// login persistence helper
final class LoginPersistenceManager: ObservableObject
{
    // shared instance
    static let shared: LoginPersistenceManager = LoginPersistenceManager()

    // whether login should persist
    @Published var shouldRememberUser: Bool = false
    // last remembered username
    @Published var rememberedUsername: String? = nil

    // stored login state file
    private let persistenceFileURL: URL
    // token validity window
    private static let tokenExpirationTime: TimeInterval = 30 * 24 * 60 * 60

    // constructor
    private init()
    {
        // resolve application support directory
        let _appSupportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!

        // ensure app folder exists
        let _memorixFolder = _appSupportURL.appendingPathComponent("Memorix", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: _memorixFolder, withIntermediateDirectories: true)
        }
        catch {
            _ = error
        }
        // build persistence file path
        persistenceFileURL = _memorixFolder.appendingPathComponent("loginPersistence.json")

        // load any saved state
        loadPersistedLoginState()
    }

    // saves login state
    func saveLoginState(username: String, shouldRemember: Bool)
    {
        // update in memory flags
        shouldRememberUser = shouldRemember
        rememberedUsername = shouldRemember ? username : nil

        // clear state if remember disabled
        guard shouldRemember else
        {
            clearLoginStateInternal()
            return
        }

        // create new persistence token
        let _token = SimpleTokenData(username: username, timestamp: Date().timeIntervalSince1970, deviceId: generateDeviceId(), sessionId: nil)

        // write token to disk
        if let _data = try? JSONEncoder().encode(_token)
        {
            do {
                try _data.write(to: persistenceFileURL)
            }
            catch {
                _ = error
            }
        }
    }

    // clears login state
    func clearLoginState()
    {
        clearLoginStateInternal()

        // cancel login related notifications
        NotificationScheduler.shared.cancelNotifications(identifiers: ["streak_reminder"])
    }


    // quick remembered login check
    var hasValidRememberedLogin: Bool
    {
        shouldRememberUser && !(rememberedUsername?.isEmpty ?? true)
    }

    // loads persisted login state
    private func loadPersistedLoginState()
    {
        // skip if no saved file exists

        // load and decode saved token
        do
        {
            let _data = try Data(contentsOf: persistenceFileURL)
            let _tokenData = try JSONDecoder().decode(SimpleTokenData.self, from: _data)

            // validate stored token
            guard validateToken(_tokenData)
            else
            {
                clearLoginStateInternal()
                return
            }

            // restore remembered login
            shouldRememberUser = true
            rememberedUsername = _tokenData.username
        }
        catch
        {
            clearLoginStateInternal()
        }
    }

    // processes validate token
    private func validateToken(_ tokenData: SimpleTokenData) -> Bool
    {
        // check token age
        let _currentTime = Date().timeIntervalSince1970

        if _currentTime - tokenData.timestamp > Self.tokenExpirationTime
        {
            return false
        }

        // ensure same device
        let _currentDeviceId = generateDeviceId()
        if _currentDeviceId != tokenData.deviceId
        {
            return false
        }

        return true
    }

    // processes generate device id
    private func generateDeviceId() -> String
    {
        // derive host identifier
        let _hostName = ProcessInfo.processInfo.hostName
        // derive app identifier
        let _bundleId = Bundle.main.bundleIdentifier ?? "Memorix"
        return "\(_bundleId)_\(_hostName)"
    }


    // clears login state internal
    private func clearLoginStateInternal()
    {
        shouldRememberUser = false
        rememberedUsername = nil
        // remove persisted file
        do {
            try FileManager.default.removeItem(at: persistenceFileURL)
        }
        catch {
            _ = error
        }
    }
}

// stored login token
private struct SimpleTokenData: Codable
{
    let username: String
    let timestamp: TimeInterval
    let deviceId: String
    let sessionId: String?
}
