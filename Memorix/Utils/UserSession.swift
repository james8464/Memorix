import Foundation

enum UserSession
{
    private static let usernameKey = "UserSession.currentUsername"

    static var currentUsername: String? {
        UserDefaults.standard.string(forKey: usernameKey)
    }

    static func setCurrentUsername(_ username: String?)
    {
        let defaults = UserDefaults.standard
        if let username, !username.isEmpty
        {
            defaults.set(username, forKey: usernameKey)
        }
        else
        {
            defaults.removeObject(forKey: usernameKey)
        }
    }
    
    static func getCurrentUserRoot() -> URL?
    {
        guard let username = currentUsername else
        {
            return nil
        }
        return DatabaseManager.userFolderURL(username: username)
    }
    
    static func getSetURL(for setName: String) -> URL?
    {
        guard let root = getCurrentUserRoot() else
        {
            return nil
        }
        return AllSetsActions.findSetFileURL(named: setName, under: root)
    }
    
    static func getFolderURL(for folderName: String) -> URL?
    {
        guard let root = getCurrentUserRoot() else
        {
            return nil
        }
        return AllSetsActions.findFolderURL(named: folderName, under: root)
    }
    
    static func getUserSettingsURL() -> URL?
    {
        guard let username = currentUsername else
        {
            return nil
        }
        let userRoot = DatabaseManager.userFolderURL(username: username)
        return userRoot.appendingPathComponent("userSettings.json")
    }
}
