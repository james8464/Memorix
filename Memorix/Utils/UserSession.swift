import Foundation

// user session management
enum UserSession
{
    private static let usernameKey = "UserSession.currentUsername"

    static var currentUsername: String? {
        UserDefaults.standard.string(forKey: usernameKey)
    }

    // set current user session
    static func setCurrentUsername(_ username: String?)
    {
        let _defaults = UserDefaults.standard
        if let username, !username.isEmpty
        {
            _defaults.set(username, forKey: usernameKey)
        }
        else
        {
            _defaults.removeObject(forKey: usernameKey)
        }
    }

    // get current user folder
    static func getCurrentUserRoot() -> URL?
    {
        guard let username = currentUsername else
        {
            return nil
        }
        return DatabaseManager.userFolderURL(username: username)
    }

    // find set file location
    static func getSetURL(for setName: String) -> URL?
    {
        guard let root = getCurrentUserRoot() else
        {
            return nil
        }
        return AllSetsActions.findSetFileURL(named: setName, under: root)
    }

    // find folder location
    static func getFolderURL(for folderName: String) -> URL?
    {
        guard let root = getCurrentUserRoot() else
        {
            return nil
        }
        return AllSetsActions.findFolderURL(named: folderName, under: root)
    }

    // get user settings file location
    static func getUserSettingsURL() -> URL?
    {
        guard let username = currentUsername else
        {
            return nil
        }
        let _userRoot = DatabaseManager.userFolderURL(username: username)
        return _userRoot.appendingPathComponent("userSettings.json")
    }
}
