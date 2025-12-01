import Foundation

// handles remember me login stuff
class LoginPersistenceManager: ObservableObject
{
    static let shared = LoginPersistenceManager()

    @Published var shouldRememberUser: Bool = false
    @Published var rememberedUsername: String? = nil

    // tokens expire after 30 days
    private let tokenExpirationTime: TimeInterval = 30 * 24 * 60 * 60
    
    // session changes daily for security
    private var sessionId: String
    {
        let hostName = ProcessInfo.processInfo.hostName
        let bundleId = Bundle.main.bundleIdentifier ?? "Memorix"
        let dayTimestamp = Int(Date().timeIntervalSince1970) / (24 * 60 * 60)
        return "\(bundleId)_\(hostName)_\(dayTimestamp)_session_2025"
    }
    
    private var persistenceFileURL: URL
    {
        let appSupportURL = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        
        let memorixFolder = appSupportURL.appendingPathComponent("Memorix")
        
        // make sure folder exists
        try? FileManager.default.createDirectory(
            at: memorixFolder,
            withIntermediateDirectories: true
        )
        
        return memorixFolder.appendingPathComponent("loginPersistence.json")
    }
    
    private init()
    {
        loadPersistedLoginState()
    }
    
    func saveLoginState(
        username: String,
        shouldRemember: Bool
    )
    {
        shouldRememberUser = shouldRemember
        
        if shouldRemember
        {
            rememberedUsername = username
        }
        else
        {
            rememberedUsername = nil
        }

        guard shouldRemember
        else
        {
            clearLoginStateInternal()
            return
        }

        let tokenData = SimpleTokenData(
            username: username,
            timestamp: Date().timeIntervalSince1970,
            deviceId: generateDeviceId(),
            sessionId: sessionId
        )

        do
        {
            let data = try JSONEncoder().encode(tokenData)
            try data.write(to: persistenceFileURL)
        }
        catch
        {
            // if save fails just ignore it, user will need to log in again
        }
    }
    
    func clearLoginState()
    {
        shouldRememberUser = false
        rememberedUsername = nil

        // delete the file
        try? FileManager.default.removeItem(at: persistenceFileURL)

        // cancel notifications when logged out
        NotificationScheduler.shared.cancelNotifications(
            identifiers:
            [
                "streak_reminder"
            ]
        )
    }

    var hasValidRememberedLogin: Bool
    {
        if !shouldRememberUser
        {
            return false
        }
        
        if rememberedUsername == nil
        {
            return false
        }
        
        if rememberedUsername!.isEmpty
        {
            return false
        }
        
        return true
    }

    private func loadPersistedLoginState()
    {
        guard FileManager.default.fileExists(atPath: persistenceFileURL.path)
        else
        {
            return
        }

        do
        {
            let data = try Data(contentsOf: persistenceFileURL)
            let tokenData = try JSONDecoder().decode(SimpleTokenData.self, from: data)

            guard validateToken(tokenData)
            else
            {
                // token is invalid so clear it
                clearLoginStateInternal()
                return
            }

            shouldRememberUser = true
            rememberedUsername = tokenData.username
        }
        catch
        {
            // file is corrupted or can't read it, reset everything
            shouldRememberUser = false
            rememberedUsername = nil
        }
    }
    
    private func validateToken(_ tokenData: SimpleTokenData) -> Bool
    {
        let currentTime = Date().timeIntervalSince1970
        
        // check if expired
        if currentTime - tokenData.timestamp > tokenExpirationTime
        {
            return false
        }

        // check device matches
        let currentDeviceId = generateDeviceId()
        if currentDeviceId != tokenData.deviceId
        {
            return false
        }

        // check session matches
        let currentSessionId = sessionId
        if currentSessionId != tokenData.sessionId
        {
            return false
        }

        return true
    }
    
    private func generateDeviceId() -> String
    {
        let hostName = ProcessInfo.processInfo.hostName
        let bundleId = Bundle.main.bundleIdentifier ?? "Memorix"
        return "\(bundleId)_\(hostName)"
    }

    private func clearLoginStateInternal()
    {
        shouldRememberUser = false
        rememberedUsername = nil
        try? FileManager.default.removeItem(at: persistenceFileURL)
    }
}

// data structure for storing token info

private struct SimpleTokenData: Codable
{
    let username: String
    let timestamp: TimeInterval
    let deviceId: String
    let sessionId: String
}