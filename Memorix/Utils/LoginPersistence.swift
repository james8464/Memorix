import Foundation

final class LoginPersistence: ObservableObject
{
    // keeps one shared login persistence instance
    static let shared: LoginPersistence = LoginPersistence()

    // stores remember login switch state
    @Published var shouldRememberUser: Bool = false

    // stores remembered username for quick access
    @Published var rememberedUsername: String? = nil

    //  login json file path
    private let loginStateFileURL: URL

    // how long a remember me file is good for. uses a constant
    private static let tokenDuration: TimeInterval = 30 * 24 * 60 * 60

    // constructor
    private init()
    {
        // gets system application support folder
        let _applicationSupportFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!

        // makes app folder path inside application support
        let _memorixFolder = _applicationSupportFolder.appendingPathComponent("Memorix", isDirectory: true)

        // makes folder if it doesnt already exist
        do
        {
            try FileManager.default.createDirectory(at: _memorixFolder, withIntermediateDirectories: true)
        }
        catch
        {
        }

        // makes full path for saved login file
        loginStateFileURL = _memorixFolder.appendingPathComponent("loginPersistence.json")

        // loads existing remembered login
        loadPersistedLoginState()
    }

    // saves login state
    func saveLoginState(username: String, shouldRemember: Bool) //OBJECTIVE UA-2.3
    {
        // updates in memory remember flag
        shouldRememberUser = shouldRemember

        // updates in memory username from remember state
        if shouldRemember
        {
            rememberedUsername = username
        }
        else
        {
            rememberedUsername = nil
        }

        // removes old file and stops if remember is off
        if shouldRemember == false
        {
            do
            {
                try FileManager.default.removeItem(at: loginStateFileURL)
            }
            catch
            {
            }
            return
        }

        // gets host name for basic device id
        let _hostName = ProcessInfo.processInfo.hostName

        // gets app bundle id used in device id
        let _bundleId: String
        if let _bundleIdValue = Bundle.main.bundleIdentifier
        {
            _bundleId = _bundleIdValue
        }
        else
        {
            _bundleId = "Memorix"
        }

        // makes simple device id string
        let _deviceId = "\(_bundleId)_\(_hostName)"

        // prepares token data for saving
        let _tokenToSave = SimpleTokenData(
            username: username,
            timestamp: Date().timeIntervalSince1970,
            deviceId: _deviceId
        )

        // encodes token into json data
        let _encodedTokenData: Data
        do
        {
            _encodedTokenData = try JSONEncoder().encode(_tokenToSave)
        }
        catch
        {
            return
        }

        // writes json data to disk
        do
        {
            try _encodedTokenData.write(to: loginStateFileURL)
        }
        catch
        {
        }
    }

    // clears login state
    func clearLoginState() //OBJECTIVE UA-2.5
    {
        // clears remembered login values in memory
        shouldRememberUser = false
        rememberedUsername = nil

        // removes saved login file from disk
        do
        {
            try FileManager.default.removeItem(at: loginStateFileURL)
        }
        catch
        {
        }

        // cancels login reminder notification
        NotificationScheduler.shared.cancelNotifications(identifiers: ["streak_reminder"])
    }

    // checks if app currently has valid remembered login in memory
    var hasValidRememberedLogin: Bool //OBJECTIVE UA-2.4
    {
        // fails early if remember is off
        if shouldRememberUser == false {return false}

        // fails early if no saved username exists
        let _savedUsername: String
        if let _rememberedUsername = rememberedUsername
        {
            _savedUsername = _rememberedUsername
        }
        else
        {
            return false
        }

        // fails early if saved username is empty
        if _savedUsername.isEmpty {return false}

        // passes when all remember checks pass
        return true
    }

    // loads persisted login state
    private func loadPersistedLoginState() //OBJECTIVE UA-2.4
    {
        do
        {
            // reads raw json file data from disk
            let _savedFileData = try Data(contentsOf: loginStateFileURL)

            // decodes json into token model
            let _savedToken = try JSONDecoder().decode(SimpleTokenData.self, from: _savedFileData)

            // gets current unix time for expiry check
            let _currentTime = Date().timeIntervalSince1970

            // token age (seconds)
            let _tokenAge = _currentTime - _savedToken.timestamp

            // rejects expired token
            if _tokenAge > Self.tokenDuration
            {
                shouldRememberUser = false
                rememberedUsername = nil
                do
                {
                    try FileManager.default.removeItem(at: loginStateFileURL)
                }
                catch
                {
                }
                return
            }

            //  current device name
            let _hostName = ProcessInfo.processInfo.hostName

            // app bundle id (specific for the device)
            let _bundleId: String
            if let _bundleIdValue = Bundle.main.bundleIdentifier
            {
                _bundleId = _bundleIdValue
            }
            else
            {
                _bundleId = "Memorix"
            }

            // makes current device id for comparison
            let _currentDeviceId = "\(_bundleId)_\(_hostName)"

            // rejects token if it wasnt made on same device
            if _currentDeviceId != _savedToken.deviceId
            {
                shouldRememberUser = false
                rememberedUsername = nil
                do
                {
                    try FileManager.default.removeItem(at: loginStateFileURL)
                }
                catch
                {
                }
                return
            }

            // restores remembered login when checks pass
            shouldRememberUser = true
            rememberedUsername = _savedToken.username
        }
        catch
        {
            // clears memory state when loading fails
            shouldRememberUser = false
            rememberedUsername = nil

            // removes unreadable or invalid file
            do
            {
                try FileManager.default.removeItem(at: loginStateFileURL)
            }
            catch
            {
            }
        }
    }
}

// stores saved login token data
private struct SimpleTokenData: Codable
{
    let username: String
    let timestamp: TimeInterval
    let deviceId: String
}
