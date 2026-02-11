import Foundation


// user session management
enum UserSession //OBJECTIVE UA-2.3, UA-2.5
{
    private static let usernameKey = "UserSession.currentUsername"

    static var currentUsername: String? {
        UserDefaults.standard.string(forKey: usernameKey)
    }

    // set current user session
    static func setCurrentUsername(_ username: String?)
    {
        let _defaults = UserDefaults.standard
        if let _username = username, !_username.isEmpty
        {
            _defaults.set(_username, forKey: usernameKey)
        }
        else
        {
            _defaults.removeObject(forKey: usernameKey)
        }
    }


    // get current user folder
    static func getCurrentUserRoot() -> URL?
    {
        guard let _username = currentUsername
        else
        {
            return nil
        }
        return DatabaseManager.userFolderURL(username: _username)
    }

    // find set file location
    static func getSetURL(for setName: String) -> URL?
    {
        guard let _root = getCurrentUserRoot()
        else
        {
            return nil
        }
        return AllSetsActions.findSetFileURL(named: setName, under: _root)
    }


    // find folder location
    static func getFolderURL(for folderName: String) -> URL?
    {
        guard let _root = getCurrentUserRoot()
        else
        {
            return nil
        }
        return AllSetsActions.findFolderURL(named: folderName, under: _root)
    }

    // get user settings file location
    static func getUserSettingsURL() -> URL?
    {
        guard let _username = currentUsername
        else
        {
            return nil
        }
        let _userRoot = DatabaseManager.userFolderURL(username: _username)
        return _userRoot.appendingPathComponent("userSettings.json")
    }
}
