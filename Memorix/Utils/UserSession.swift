import Foundation

// simple session management - stores current user in UserDefaults
// call setCurrentUsername() on login, read currentUsername elsewhere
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

    static func setCurrentUsername(_ username: String?)
    {
        let defaults = UserDefaults.standard
        
        // only store non-empty usernames
        if let username, !username.isEmpty
        {
            defaults.set(username, forKey: usernameKey)
        }
        else
        {
            // clear any existing session
            defaults.removeObject(forKey: usernameKey)
        }
    }
    
    // MARK: - user path helpers
    
    // get user's root directory - nil if not logged in
    static func getCurrentUserRoot() -> URL?
    {
        guard let username = currentUsername else 
        {
            return nil
        }
        return DatabaseManager.userFolderURL(username: username)
    }
    
    // find a specific flashcard set for current user
    static func getSetURL(for setName: String) -> URL?
    {
        guard let root = getCurrentUserRoot() else 
        {
            return nil
        }
        
        // let AllSetsActions handle the actual file searching
        return AllSetsActions.findSetFileURL(named: setName, under: root)
    }
    
    // find a folder within current user's directory
    static func getFolderURL(for folderName: String) -> URL?
    {
        guard let root = getCurrentUserRoot() else 
        {
            return nil
        }
        return AllSetsActions.findFolderURL(named: folderName, under: root)
    }
    
    // getter for the path to the user's settings file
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
