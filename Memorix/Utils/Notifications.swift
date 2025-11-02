import Foundation
import SwiftUI
import SQLite3
import UserNotifications
import AppKit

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

// MARK: - Notification Scheduler

/// Manages scheduled notifications for study reminders and streak alerts
final class NotificationScheduler
{
    static let shared = NotificationScheduler()
    
    private let notificationCenter = UNUserNotificationCenter.current()
    private var notificationCounts: [String: Int] = [:]
    private let countsKey = "com.memorix.notificationCounts"
    
    private init()
    {
        loadNotificationCounts()
        setupNotificationCategories()
        cleanupOldCounts()
    }
    
    /// Sets up notification categories for actions
    private func setupNotificationCategories()
    {
        let openAction = UNNotificationAction(
            identifier: "OPEN_APP",
            title: "Open Memorix",
            options: .foreground
        )
        
        let studyAction = UNNotificationAction(
            identifier: "START_STUDY",
            title: "Start Studying",
            options: .foreground
        )
        
        let category = UNNotificationCategory(
            identifier: "STUDY_REMINDER",
            actions: [openAction, studyAction],
            intentIdentifiers: [],
            options: []
        )
        
        notificationCenter.setNotificationCategories([category])
    }
    
    /// Loads notification counts from UserDefaults
    private func loadNotificationCounts()
    {
        if let data = UserDefaults.standard.data(forKey: countsKey),
           let counts = try? JSONDecoder().decode([String: Int].self, from: data)
        {
            notificationCounts = counts
        }
    }
    
    /// Saves notification counts to UserDefaults
    private func saveNotificationCounts()
    {
        if let data = try? JSONEncoder().encode(notificationCounts)
        {
            UserDefaults.standard.set(data, forKey: countsKey)
        }
    }
    
    /// Cleans up notification counts older than today
    private func cleanupOldCounts()
    {
        let today = DateFormatter().apply {
            $0.dateFormat = "yyyy-MM-dd"
        }.string(from: Date())
        
        notificationCounts = notificationCounts.filter { $0.key == today }
        saveNotificationCounts()
    }
    
    /// Gets today's date string for tracking
    private func todayString() -> String
    {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
    
    /// Gets the current notification count for today
    private func getTodayCount() -> Int
    {
        return notificationCounts[todayString()] ?? 0
    }
    
    /// Increments today's notification count
    private func incrementTodayCount()
    {
        let today = todayString()
        notificationCounts[today] = getTodayCount() + 1
        saveNotificationCounts()
    }
    
    /// Checks if we can send a notification (respects max per day)
    private func canSendNotification(maxPerDay: Int) -> Bool
    {
        return getTodayCount() < maxPerDay
    }
    
    /// Requests notification permission if not already granted
    func requestPermissionIfNeeded(completion: ((Bool) -> Void)? = nil)
    {
        notificationCenter.getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined
            {
                self.notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
                { granted, error in
                    if let error = error
                    {
                        print("[NotificationScheduler] Permission request error: \(error.localizedDescription)")
                        completion?(false)
                    }
                    else
                    {
                        print("[NotificationScheduler] Permission \(granted ? "granted" : "denied")")
                        completion?(granted)
                    }
                }
            }
            else
            {
                completion?(settings.authorizationStatus == .authorized)
            }
        }
    }
    
    /// Updates all scheduled notifications based on current settings
    func updateScheduledNotifications(settings: UserSettings, userId: Int)
    {
        // Cancel all existing notifications
        cancelAllNotifications()
        
        guard settings.notificationsEnabled else { return }
        
        // Request permission
        requestPermissionIfNeeded()
        
        // Schedule daily study reminders
        if settings.dailyStudyReminders
        {
            scheduleDailyStudyReminders(time: settings.reminderTime, includeWeekends: settings.weekendReminders)
        }
        
        // Schedule streak reminders (check in evening if no session today)
        if settings.streakReminders
        {
            scheduleStreakReminders(userId: userId)
        }
    }
    
    /// Schedules daily study reminders
    private func scheduleDailyStudyReminders(time: Date, includeWeekends: Bool)
    {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute], from: time)
        
        // Schedule for each day (or weekdays only)
        let weekdayValues: [Int] = includeWeekends ? [1, 2, 3, 4, 5, 6, 7] : [2, 3, 4, 5, 6]
        
        for weekday in weekdayValues
        {
            var dateComponents = DateComponents()
            dateComponents.weekday = weekday
            dateComponents.hour = components.hour
            dateComponents.minute = components.minute
            
            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            
            let content = UNMutableNotificationContent()
            content.title = "Time to Study! 📚"
            content.body = "Don't forget to review your flashcards today"
            content.sound = .default
            content.categoryIdentifier = "STUDY_REMINDER"
            
            let identifier = "daily_reminder_\(weekday)"
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            
            notificationCenter.add(request) { error in
                if let error = error
                {
                    print("[NotificationScheduler] Failed to schedule daily reminder: \(error.localizedDescription)")
                }
            }
        }
    }
    
    /// Schedules streak reminders (evening check if no session today)
    private func scheduleStreakReminders(userId: Int)
    {
        // Schedule for 8 PM daily to check if user hasn't studied
        var dateComponents = DateComponents()
        dateComponents.hour = 20 // 8 PM
        dateComponents.minute = 0
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        
        let content = UNMutableNotificationContent()
        content.title = "Maintain Your Streak! 🔥"
        content.body = "Complete a study session today to keep your streak alive"
        content.sound = .default
        content.categoryIdentifier = "STUDY_REMINDER"
        
        // Add user info to check streak when notification fires
        content.userInfo = ["type": "streak_reminder", "userId": userId]
        
        let identifier = "streak_reminder"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        
        notificationCenter.add(request) { error in
            if let error = error
            {
                print("[NotificationScheduler] Failed to schedule streak reminder: \(error.localizedDescription)")
            }
        }
    }
    
    /// Sends a streak reminder notification if user hasn't studied today
    func sendStreakReminderIfNeeded(userId: Int, maxPerDay: Int, currentStreak: Int)
    {
        guard canSendNotification(maxPerDay: maxPerDay) else { return }
        
        // Check if user has studied today
        let activeDays = StreakTracker.shared.getActiveDays(userId: userId)
        let today = todayString()
        
        // If already studied today, don't send reminder
        if activeDays.contains(today)
        {
            return
        }
        
        let content = UNMutableNotificationContent()
        content.title = "Don't Break Your Streak! 🔥"
        content.body = currentStreak > 0 ? "You have a \(currentStreak)-day streak. Study now to keep it going!" : "Start building your study streak today!"
        content.sound = .default
        content.categoryIdentifier = "STUDY_REMINDER"
        
        let identifier = "streak_reminder_\(UUID().uuidString)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        
        notificationCenter.add(request) { [weak self] error in
            if let error = error
            {
                print("[NotificationScheduler] Failed to send streak reminder: \(error.localizedDescription)")
            }
            else
            {
                self?.incrementTodayCount()
            }
        }
    }
    
    /// Cancels all scheduled notifications
    func cancelAllNotifications()
    {
        notificationCenter.removeAllPendingNotificationRequests()
        print("[NotificationScheduler] Cancelled all scheduled notifications")
    }
    
    /// Cancels specific notification types
    func cancelNotifications(identifiers: [String])
    {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
    
    /// Schedules a test notification for a few seconds in the future (for testing purposes)
    func scheduleTestNotification(completion: @escaping (Bool, String?) -> Void)
    {
        // Request permission first
        requestPermissionIfNeeded { granted in
            guard granted else
            {
                completion(false, "Notification permission not granted. Please enable notifications in System Settings.")
                return
            }
            
            // Schedule notification for 5 seconds from now
            let content = UNMutableNotificationContent()
            content.title = "Test Notification 📬"
            content.body = "This is a test notification from Memorix. If you see this, notifications are working!"
            content.sound = .default
            content.categoryIdentifier = "STUDY_REMINDER"
            
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
            let identifier = "test_notification_\(UUID().uuidString)"
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            
            self.notificationCenter.add(request) { error in
                if let error = error
                {
                    completion(false, "Failed to schedule test notification: \(error.localizedDescription)")
                }
                else
                {
                    completion(true, "Test notification scheduled! It will appear in 5 seconds. Make sure the app is in the background or closed.")
                }
            }
        }
    }
    
    /// Lists all pending notification requests (for debugging)
    func listPendingNotifications(completion: @escaping ([String]) -> Void)
    {
        notificationCenter.getPendingNotificationRequests { requests in
            let identifiers = requests.map { "\($0.identifier) - \($0.content.title)" }
            completion(identifiers)
        }
    }
}

// MARK: - DateFormatter Extension

extension DateFormatter
{
    func apply(_ block: (DateFormatter) -> Void) -> DateFormatter
    {
        block(self)
        return self
    }
}


