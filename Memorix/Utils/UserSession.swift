import Foundation

/// Use `UserSession.setCurrentUsername(_:)` when a user logs in,
/// and `UserSession.currentUsername` to read it elsewhere.


enum UserSession
{
    private static let usernameKey = "UserSession.currentUsername"

    // get the current username from user defaults
    static var currentUsername: String?
    {
        get
        {
            UserDefaults.standard.string(forKey: usernameKey)
        }
    }

    // set or clear the current username in user defaults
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
}
