import Foundation

/// A simple centralized store for the current logged-in username.
/// Use `UserSession.setCurrentUsername(_:)` when a user logs in,
/// and `UserSession.currentUsername` to read it elsewhere.
/// The value is persisted in UserDefaults so it survives app relaunches.
enum UserSession {
    private static let usernameKey = "UserSession.currentUsername"

    /// Returns the currently logged-in username if set.
    static var currentUsername: String? {
        get {
            UserDefaults.standard.string(forKey: usernameKey)
        }
    }

    /// Sets the current username (persisted). Pass nil to clear.
    static func setCurrentUsername(_ username: String?) {
        let defaults = UserDefaults.standard
        if let username, !username.isEmpty {
            defaults.set(username, forKey: usernameKey)
        } else {
            defaults.removeObject(forKey: usernameKey)
        }
    }
}
