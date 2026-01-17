import Foundation

final class LoginPersistenceManager: ObservableObject
{
    static let shared = LoginPersistenceManager()

    @Published var shouldRememberUser: Bool = false
    @Published var rememberedUsername: String? = nil

    private let persistenceFileURL: URL
    private static let tokenExpirationTime: TimeInterval = 30 * 24 * 60 * 60
    
    private init()
    {
        let appSupportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let memorixFolder = appSupportURL.appendingPathComponent("Memorix", isDirectory: true)
        try? FileManager.default.createDirectory(at: memorixFolder, withIntermediateDirectories: true)
        self.persistenceFileURL = memorixFolder.appendingPathComponent("loginPersistence.json")

        loadPersistedLoginState()
    }
    
    func saveLoginState(username: String, shouldRemember: Bool)
    {
        shouldRememberUser = shouldRemember
        rememberedUsername = shouldRemember ? username : nil

        guard shouldRemember else
        {
            clearLoginStateInternal()
            return
        }

        let token = SimpleTokenData(
            username: username,
            timestamp: Date().timeIntervalSince1970,
            deviceId: generateDeviceId(),
            sessionId: nil
        )

        if let data = try? JSONEncoder().encode(token)
        {
            try? data.write(to: persistenceFileURL)
        }
    }
    
    func clearLoginState()
    {
        clearLoginStateInternal()

        NotificationScheduler.shared.cancelNotifications(
            identifiers: ["streak_reminder"]
        )
    }

    var hasValidRememberedLogin: Bool
    {
        shouldRememberUser && !(rememberedUsername?.isEmpty ?? true)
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
            let _data = try Data(contentsOf: persistenceFileURL)
            let _tokenData = try JSONDecoder().decode(SimpleTokenData.self, from: _data)

            guard validateToken(_tokenData)
            else
            {
                clearLoginStateInternal()
                return
            }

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
        let _currentTime = Date().timeIntervalSince1970
        
        if _currentTime - tokenData.timestamp > Self.tokenExpirationTime
        {
            return false
        }

        let _currentDeviceId = generateDeviceId()
        if _currentDeviceId != tokenData.deviceId
        {
            return false
        }

        return true
    }
    
    private func generateDeviceId() -> String
    {
        let _hostName = ProcessInfo.processInfo.hostName
        let _bundleId = Bundle.main.bundleIdentifier ?? "Memorix"
        return "\(_bundleId)_\(_hostName)"
    }

    private func clearLoginStateInternal()
    {
        shouldRememberUser = false
        rememberedUsername = nil
        try? FileManager.default.removeItem(at: persistenceFileURL)
    }
}

private struct SimpleTokenData: Codable
{
    let username: String
    let timestamp: TimeInterval
    let deviceId: String
    let sessionId: String?
}
