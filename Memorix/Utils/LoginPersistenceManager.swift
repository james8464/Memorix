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
    
    private init()
    {
        // resolve application support directory
        let _appSupportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!

        // ensure app folder exists
        let _memorixFolder = _appSupportURL.appendingPathComponent("Memorix", isDirectory: true)
        try? FileManager.default.createDirectory(at: _memorixFolder, withIntermediateDirectories: true)

        // build persistence file path
        self.persistenceFileURL = _memorixFolder.appendingPathComponent("loginPersistence.json")

        // load any saved state
        loadPersistedLoginState()
    }
    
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
        let token = SimpleTokenData(
            username: username,
            timestamp: Date().timeIntervalSince1970,
            deviceId: generateDeviceId(),
            sessionId: nil
        )

        // write token to disk
        if let data = try? JSONEncoder().encode(token)
        {
            try? data.write(to: persistenceFileURL)
        }
    }
    
    func clearLoginState()
    {
        clearLoginStateInternal()

        // cancel login related notifications
        NotificationScheduler.shared.cancelNotifications(
            identifiers: ["streak_reminder"]
        )
    }

    // quick remembered login check
    var hasValidRememberedLogin: Bool
    {
        shouldRememberUser && !(rememberedUsername?.isEmpty ?? true)
    }

    private func loadPersistedLoginState()
    {
        // skip if no saved file exists
        guard FileManager.default.fileExists(atPath: persistenceFileURL.path)
        else
        {
            return
        }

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
    
    private func generateDeviceId() -> String
    {
        // derive host identifier
        let _hostName = ProcessInfo.processInfo.hostName
        // derive app identifier
        let _bundleId = Bundle.main.bundleIdentifier ?? "Memorix"
        return "\(_bundleId)_\(_hostName)"
    }

    private func clearLoginStateInternal()
    {
        shouldRememberUser = false
        rememberedUsername = nil
        // remove persisted file
        try? FileManager.default.removeItem(at: persistenceFileURL)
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
