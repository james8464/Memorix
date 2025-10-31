import Foundation
import SwiftUI
import SQLite3
import UserNotifications

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - Achievement Notification Manager

/// Manages achievement notifications using macOS Notification Center
final class AchievementNotificationManager
{
    static let shared = AchievementNotificationManager()
    private init()
    {
        // Request notification permission on first use
        requestNotificationPermission()
    }
    
    /// Requests permission to send notifications from the user
    private func requestNotificationPermission()
    {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        { granted, error in
            if let _error = error
            {
                print("[Notifications] Permission request error: \(_error.localizedDescription)")
            }
            else if granted
            {
                print("[Notifications] Notification permission granted")
            }
            else
            {
                print("[Notifications] Notification permission denied")
            }
        }
    }
    
    /// Shows a macOS system notification when achievements are unlocked
    /// - Parameters:
    ///   - achievementKeys: Array of achievement keys that were unlocked
    ///   - completion: Optional completion handler
    func notifyAchievementsUnlocked(achievementKeys: [String], completion: (() -> Void)? = nil)
    {
        guard !achievementKeys.isEmpty else { return }
        
        // Load achievement details from database
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _achievements = self.loadAchievementDetails(keys: achievementKeys)
            
            DispatchQueue.main.async
            {
                // Show system notification
                self.showSystemNotification(achievements: _achievements)
                
                // Play achievement sound
                Sound.success()
                
                completion?()
            }
        }
    }
    
    /// Loads achievement details from database by keys
    private func loadAchievementDetails(keys: [String]) -> [(title: String, description: String, icon: String)]
    {
        var _results: [(title: String, description: String, icon: String)] = []
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return _results
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return _results
        }
        defer { sqlite3_close(_db) }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        let _placeholders = keys.map { _ in "?" }.joined(separator: ",")
        let _sql = "SELECT title, description, icon FROM achievements WHERE key IN (\(_placeholders));"
        
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            for (index, key) in keys.enumerated()
            {
                sqlite3_bind_text(_stmt, Int32(index + 1), (key as NSString).utf8String, -1, _sqliteTransient)
            }
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _title = String(cString: sqlite3_column_text(_stmt, 0))
                let _description = String(cString: sqlite3_column_text(_stmt, 1))
                let _icon = String(cString: sqlite3_column_text(_stmt, 2))
                _results.append((title: _title, description: _description, icon: _icon))
            }
            sqlite3_finalize(_stmt)
        }
        
        return _results
    }
    
    /// Shows a macOS system notification via Notification Center
    private func showSystemNotification(achievements: [(title: String, description: String, icon: String)])
    {
        guard !achievements.isEmpty else { return }
        
        let _center = UNUserNotificationCenter.current()
        
        // Create notification content
        let _content = UNMutableNotificationContent()
        _content.sound = .default
        
        if achievements.count == 1
        {
            let _achievement = achievements[0]
            _content.title = "Achievement Unlocked!"
            _content.body = "\(_achievement.title) - \(_achievement.description)"
        }
        else
        {
            let _first = achievements[0]
            _content.title = "\(achievements.count) Achievements Unlocked!"
            _content.body = "\(_first.title) and \(achievements.count - 1) more achievement\(achievements.count - 1 == 1 ? "" : "s")"
        }
        
        _content.categoryIdentifier = "ACHIEVEMENT"
        
        // Create a unique identifier for this notification
        let _identifier = "achievement_\(UUID().uuidString)"
        
        // Create the request
        let _request = UNNotificationRequest(
            identifier: _identifier,
            content: _content,
            trigger: nil // nil trigger means show immediately
        )
        
        // Schedule the notification
        _center.add(_request)
        { error in
            if let _error = error
            {
                print("[Notifications] Failed to show notification: \(_error.localizedDescription)")
            }
        }
    }
}


