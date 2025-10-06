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
}
