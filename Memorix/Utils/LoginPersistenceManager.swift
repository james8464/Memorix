// humanised

import Foundation

class LoginPersistenceManager: ObservableObject
{
    static let shared = LoginPersistenceManager()

    @Published var shouldRememberUser: Bool = false
    @Published var rememberedUsername: String? = nil

    private let tokenExpirationTime: TimeInterval = 30 * 24 * 60 * 60
    
    // session rotates daily for security
    private var sessionId: String
    {
        let _hostName = ProcessInfo.processInfo.hostName
        let _bundleId = Bundle.main.bundleIdentifier ?? "Memorix"
        let _dayTimestamp = Int(Date().timeIntervalSince1970) / (24 * 60 * 60)
        return "\(_bundleId)_\(_hostName)_\(_dayTimestamp)_session_2025"
    }
    
    private var persistenceFileURL: URL
    {
        let _appSupportURL = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        
        let _memorixFolder = _appSupportURL.appendingPathComponent("Memorix")
        
        do
        {
            try FileManager.default.createDirectory(
                at: _memorixFolder,
                withIntermediateDirectories: true
            )
        }
        catch
        {
            // if directory creation fails, just continue
        }
        )
        
        return _memorixFolder.appendingPathComponent("loginPersistence.json")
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

        let _tokenData = SimpleTokenData(
            username: username,
            timestamp: Date().timeIntervalSince1970,
            deviceId: generateDeviceId(),
            sessionId: sessionId
        )

        do
        {
            let _data = try JSONEncoder().encode(_tokenData)
            try _data.write(to: persistenceFileURL)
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
        do
        {
            try FileManager.default.removeItem(at: persistenceFileURL)
        }
        catch
        {
            // if deletion fails, just continue
        }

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
            let _data = try Data(contentsOf: persistenceFileURL)
            let _tokenData = try JSONDecoder().decode(SimpleTokenData.self, from: _data)

            guard validateToken(_tokenData)
            else
            {
                // token is invalid so clear it
                clearLoginStateInternal()
                return
            }

            shouldRememberUser = true
            rememberedUsername = _tokenData.username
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
        let _currentTime = Date().timeIntervalSince1970
        
        // check if expired
        if _currentTime - tokenData.timestamp > tokenExpirationTime
        {
            return false
        }

        // check device matches
        let _currentDeviceId = generateDeviceId()
        if _currentDeviceId != tokenData.deviceId
        {
            return false
        }

        // session ID check removed - it changes daily which breaks "remember me" functionality
        // device ID check and 30-day expiration provide sufficient security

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
        do
        {
            try FileManager.default.removeItem(at: persistenceFileURL)
        }
        catch
        {
            // if deletion fails, just continue
        }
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