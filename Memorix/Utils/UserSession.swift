import Foundation

/// Use `UserSession.setCurrentUsername(_:)` when a user logs in,
/// and `UserSession.currentUsername` to read it elsewhere

enum UserSession
{
    private static let _usernameKey = "UserSession.currentUsername"

    // gets the current username from user defaults
    static var currentUsername: String?
    {
        get
        {
            UserDefaults.standard.string(forKey: _usernameKey)
        }
    }

    // sets or clears the current username in user defaults
    static func setCurrentUsername(_ username: String?)
    {
        let _defaults = UserDefaults.standard
        if let username, !username.isEmpty
        {
            _defaults.set(username, forKey: _usernameKey)
        }
        else
        {
            _defaults.removeObject(forKey: _usernameKey)
        }
    }
    
    // MARK: - Centralised User Path Resolution
    
    /// Get the current user's root folder URL
    /// Returns nil if no user is currently logged in
    static func getCurrentUserRoot() -> URL? {
        guard let username = currentUsername else { return nil }
        return DatabaseManager.userFolderURL(username: username)
    }
    
    /// Get the URL for a specific flashcard set
    /// Returns nil if no user is logged in or set is not found
    static func getSetURL(for setName: String) -> URL? {
        guard let root = getCurrentUserRoot() else { return nil }
        return AllDecksActions.findSetFileURL(named: setName, under: root)
    }
    
    /// Get the URL for a specific folder
    /// Returns nil if no user is logged in or folder is not found
    static func getFolderURL(for folderName: String) -> URL? {
        guard let root = getCurrentUserRoot() else { return nil }
        return AllDecksActions.findFolderURL(named: folderName, under: root)
    }
    
    /// Get the current user's settings file URL
    /// Returns nil if no user is currently logged in
    static func getCurrentUserSettingsURL() -> URL? {
        guard let username = currentUsername else { return nil }
        return DatabaseManager.userFolderURL(username: username).appendingPathComponent("userSettings.json")
    }
}
