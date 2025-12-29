// humanised

import Foundation

enum UserSession
{
    private static let usernameKey = "UserSession.currentUsername"

    static var currentUsername: String?
    {
        get
        {
            UserDefaults.standard.string(forKey: usernameKey)
        }
    }

    static func setCurrentUsername(_ _username: String?)
    {
        let _defaults = UserDefaults.standard
        
        if let _username, !_username.isEmpty
        {
            _defaults.set(_username, forKey: usernameKey)
        }
        else
        {
            _defaults.removeObject(forKey: usernameKey)
        }
    }
    
    static func getCurrentUserRoot() -> URL?
    {
        guard let _username = currentUsername else
        {
            return nil
        }
        return DatabaseManager.userFolderURL(username: _username)
    }
    
    static func getSetURL(for setName: String) -> URL?
    {
        guard let _root = getCurrentUserRoot() else
        {
            return nil
        }
        
        return AllSetsActions.findSetFileURL(named: setName, under: _root)
    }
    
    static func getFolderURL(for folderName: String) -> URL?
    {
        guard let _root = getCurrentUserRoot() else
        {
            return nil
        }
        return AllSetsActions.findFolderURL(named: folderName, under: _root)
    }
    
    static func getUserSettingsURL() -> URL?
    {
        guard let _username = currentUsername else
        {
            return nil
        }
        
        let _userRoot = DatabaseManager.userFolderURL(username: _username)
        return _userRoot.appendingPathComponent("userSettings.json")
    }
}
