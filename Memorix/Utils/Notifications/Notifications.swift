// humanised

import Foundation
import SwiftUI
import SQLite3
import UserNotifications
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class AchievementNotificationManager
{
    static let shared = AchievementNotificationManager()
    private init()
    {
        requestNotificationPermission()
    }
    
    private func requestNotificationPermission()
    {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        {
            _granted, _error in
        }
    }
    
    func notifyAchievementsUnlocked(achievementKeys: [String], completion: (() -> Void)? = nil)
    {
        if achievementKeys.isEmpty
        {
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _achievements = self.loadAchievementDetails(keys: achievementKeys)
            
            DispatchQueue.main.async
            {
                self.showSystemNotification(achievements: _achievements)
                Sound.success()
                
                // call completion if provided
                if completion != nil
                {
                    completion!()
                }
            }
        }
    }
    
    // loads achievement details from database by keys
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
        
        // build the SQL query with placeholders
        var _placeholders: [String] = []
        for _ in keys
        {
            _placeholders.append("?")
        }
        let _placeholdersString = _placeholders.joined(separator: ",")
        let _sql = "SELECT title, description, icon FROM achievements WHERE key IN (\(_placeholdersString));"
        
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            // bind each key to the query
            for _index in 0..<keys.count
            {
                let _key = keys[_index]
                let _position = Int32(_index + 1)
                sqlite3_bind_text(_stmt, _position, (_key as NSString).utf8String, -1, _sqliteTransient)
            }
            
            // execute query and collect results
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _titlePointer = sqlite3_column_text(_stmt, 0)
                let _title = String(cString: _titlePointer!)
                
                let _descPointer = sqlite3_column_text(_stmt, 1)
                let _description = String(cString: _descPointer!)
                
                let _iconPointer = sqlite3_column_text(_stmt, 2)
                let _icon = String(cString: _iconPointer!)
                
                _results.append((title: _title, description: _description, icon: _icon))
            }
            sqlite3_finalize(_stmt)
        }
        
        return _results
    }
    
    // show a macOS system notification via Notification Center
    private func showSystemNotification(achievements: [(title: String, description: String, icon: String)])
    {
        if achievements.isEmpty
        {
            return
        }
        
        let _center = UNUserNotificationCenter.current()
        
        // create notification content
        let _content = UNMutableNotificationContent()
        _content.sound = .default
        
        // format message based on number of achievements
        if achievements.count == 1
        {
            let _achievement = achievements[0]
            _content.title = "Achievement Unlocked!"
            _content.body = _achievement.title
            // Note: hiddenPreviewsBodyPlaceholder is iOS-only, not available on macOS
        }
        else
        {
            let _first = achievements[0]
            let _remaining = achievements.count - 1
            _content.title = "\(achievements.count) Achievements Unlocked!"
            
            if _remaining == 1
            {
                _content.body = "\(_first.title) and 1 more achievement"
            }
            else
            {
                _content.body = "\(_first.title) and \(_remaining) more achievements"
            }
            // Note: hiddenPreviewsBodyPlaceholder is iOS-only, not available on macOS
        }
        
        _content.categoryIdentifier = "ACHIEVEMENT"
        
        // create a unique identifier for this notification
        let _uuid = UUID().uuidString
        let _identifier = "achievement_\(_uuid)"
        
        // create the request (nil trigger means show immediately)
        let _request = UNNotificationRequest(
            identifier: _identifier,
            content: _content,
            trigger: nil
        )
        
        // schedule the notification
        _center.add(_request)
        {
            [weak self] _error in
            if _error == nil
            {
                // Increment badge when notification is sent (per HIG)
                self?.incrementBadgeForNotification()
            }
        }
    }
    
    // increment badge count when notification is sent
    private func incrementBadgeForNotification()
    {
        let _center = UNUserNotificationCenter.current()
        _center.getDeliveredNotifications { _notifications in
            let _badgeCount = _notifications.count + 1
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(_badgeCount)
            }
        }
    }
}

// notification scheduler

// manage scheduled notifications for study reminders and streak alerts
final class NotificationScheduler
{
    static let shared = NotificationScheduler()
    
    private let notificationCenter = UNUserNotificationCenter.current()
    private var notificationCounts: [String: Int] = [:]
    private let countsKey = "com.memorix.notificationCounts"
    
    // cache for notification messages
    private var messageCache: [String: [String]] = [:]
    
    private init()
    {
        loadNotificationCounts()
        setupNotificationCategories()
        cleanupOldCounts()
    }
    
    // load notification messages from file
    private func loadNotificationMessages(filename: String) -> [String]
    {
        // check cache first
        if let cached = messageCache[filename]
        {
            return cached
        }
        
        var url: URL?
        
        // try bundle resource first (production)
        if let bundleUrl = Bundle.main.url(forResource: filename, withExtension: "txt", subdirectory: "Utils/Notifications")
        {
            url = bundleUrl
        }
        else if let bundleUrl = Bundle.main.url(forResource: filename, withExtension: "txt")
        {
            // try without subdirectory
            url = bundleUrl
        }
        else
        {
            // fallback to file system path (for development)
            // try relative to bundle resource path
            if let resourcePath = Bundle.main.resourcePath
            {
                let filePath = (resourcePath as NSString).appendingPathComponent("Utils/Notifications/\(filename).txt")
                if FileManager.default.fileExists(atPath: filePath)
                {
                    url = URL(fileURLWithPath: filePath)
                }
            }
            
            // if still not found, try relative to source code (development)
            if url == nil
            {
                let currentFile = (#file as NSString).deletingLastPathComponent
                let sourcePath = (currentFile as NSString).appendingPathComponent("Notifications/\(filename).txt")
                if FileManager.default.fileExists(atPath: sourcePath)
                {
                    url = URL(fileURLWithPath: sourcePath)
                }
            }
        }
        
        guard let fileUrl = url else
        {
            // fallback to default messages if file not found
            return []
        }
        
        do
        {
            let content = try String(contentsOf: fileUrl, encoding: .utf8)
            let messages = content.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            
            // cache the messages
            messageCache[filename] = messages
            return messages
        }
        catch
        {
            return []
        }
    }
    
    // get a random notification message from file
    private func getRandomMessage(filename: String, replacePlaceholders: [String: String] = [:]) -> String
    {
        let messages = loadNotificationMessages(filename: filename)
        
        guard !messages.isEmpty else
        {
            // return default fallback message
            switch filename
            {
            case "daily_study_reminder":
                return "Don't forget to review your flashcards today"
            case "streak_reminder_scheduled":
                return "Complete a study session today to keep your streak alive"
            case "streak_reminder_sent":
                return "Study now to keep your streak going!"
            default:
                return ""
            }
        }
        
        let randomIndex = Int.random(in: 0..<messages.count)
        var message = messages[randomIndex]
        
        // replace placeholders
        for (key, value) in replacePlaceholders
        {
            message = message.replacingOccurrences(of: "{\(key)}", with: value)
        }
        
        return message
    }
    
    // set up notification categories for actions
    private func setupNotificationCategories()
    {
        // Remove "Open Memorix" action per HIG - tapping notification already opens app
        // Remove "Start Studying" action as it also just opens the app
        // Per HIG: "Avoid providing an action that merely opens your app"
        let _category = UNNotificationCategory(
            identifier: "STUDY_REMINDER",
            actions: [], // No actions - tapping notification opens app to relevant content
            intentIdentifiers: [],
            options: []
        )
        
        notificationCenter.setNotificationCategories([_category])
    }
    
    // load notification counts from UserDefaults
    private func loadNotificationCounts()
    {
        if let _data = UserDefaults.standard.data(forKey: countsKey)
        {
            do
            {
                let _counts = try JSONDecoder().decode([String: Int].self, from: _data)
                notificationCounts = _counts
            }
            catch
            {
                // if decode fails, just use empty dictionary
            }
        }
    }
    
    // save notification counts to UserDefaults
    private func saveNotificationCounts()
    {
        do
        {
            let _data = try JSONEncoder().encode(notificationCounts)
            UserDefaults.standard.set(_data, forKey: countsKey)
        }
        catch
        {
            // if encode fails, just skip saving
        }
    }
    
    // clean up notification counts older than today
    private func cleanupOldCounts()
    {
        let _formatter = DateFormatter()
        _formatter.dateFormat = "yyyy-MM-dd"
        let _today = _formatter.string(from: Date())
        
        // keep only today's count
        var _newCounts: [String: Int] = [:]
        for _entry in notificationCounts
        {
            if _entry.key == _today
            {
                _newCounts[_entry.key] = _entry.value
            }
        }
        notificationCounts = _newCounts
        saveNotificationCounts()
    }
    
    // get today's date string for tracking
    private func todayString() -> String
    {
        let _formatter = DateFormatter()
        _formatter.dateFormat = "yyyy-MM-dd"
        return _formatter.string(from: Date())
    }
    
    // get the current notification count for today
    private func getTodayCount() -> Int
    {
        let _today = todayString()
        if let _count = notificationCounts[_today]
        {
            return _count
        }
        return 0
    }
    
    // increment today's notification count
    private func incrementTodayCount()
    {
        let _today = todayString()
        let _currentCount = getTodayCount()
        notificationCounts[_today] = _currentCount + 1
        saveNotificationCounts()
    }
    
    // check if we can send a notification
    private func canSendNotification() -> Bool
    {
        return true
    }
    
    // request notification permission if not already granted
    func requestPermissionIfNeeded(completion: ((Bool) -> Void)? = nil)
    {
        notificationCenter.getNotificationSettings 
        {
            _settings in
            if _settings.authorizationStatus == .notDetermined
            {
                // permission not asked yet, request it
                Task
                {
                    do
                    {
                        let _granted = try await self.notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
                        if completion != nil
                        {
                            completion!(_granted)
                        }
                    }
                    catch
                    {
                        if completion != nil
                        {
                            completion!(false)
                        }
                    }
                }
            }
            else
            {
                // already asked, just return current status
                let _isAuthorized = _settings.authorizationStatus == .authorized
                if completion != nil
                {
                    completion!(_isAuthorized)
                }
            }
        }
    }
    
    // update all scheduled notifications based on current settings
    func updateScheduledNotifications(settings: UserSettings, userId: Int)
    {
        // cancel all existing notifications first
        cancelAllNotifications()
        
        if !settings.notificationsEnabled
        {
            return
        }
        
        // request permission
        requestPermissionIfNeeded()
        
        // schedule daily study reminders
        if settings.dailyStudyReminders
        {
            scheduleDailyStudyReminders(time: settings.reminderTime, includeWeekends: settings.weekendReminders)
        }
        
        // schedule streak reminders (check in evening if no session today)
        if settings.streakReminders
        {
            scheduleStreakReminders(userId: userId)
        }
    }
    
    // schedule daily study reminders
    private func scheduleDailyStudyReminders(time: Date, includeWeekends: Bool)
    {
        let _calendar = Calendar.current
        let _components = _calendar.dateComponents([.hour, .minute], from: time)
        
        // schedule for each day (or weekdays only)
        var _weekdayValues: [Int] = []
        if includeWeekends
        {
            _weekdayValues = [1, 2, 3, 4, 5, 6, 7]
        }
        else
        {
            _weekdayValues = [2, 3, 4, 5, 6]
        }
        
        for _weekday in _weekdayValues
        {
            var _dateComponents = DateComponents()
            _dateComponents.weekday = _weekday
            _dateComponents.hour = _components.hour
            _dateComponents.minute = _components.minute
            
            let _trigger = UNCalendarNotificationTrigger(dateMatching: _dateComponents, repeats: true)
            
            let _content = UNMutableNotificationContent()
            _content.title = "Time to Study! 📚"
            _content.body = self.getRandomMessage(filename: "daily_study_reminder")
            _content.sound = .default
            _content.categoryIdentifier = "STUDY_REMINDER"
            // Note: hiddenPreviewsBodyPlaceholder is iOS-only, not available on macOS
            
            let _identifier = "daily_reminder_\(_weekday)"
            let _request = UNNotificationRequest(identifier: _identifier, content: _content, trigger: _trigger)
            
            notificationCenter.add(_request) 
            {
                _error in
                // notification scheduled (or failed silently)
            }
        }
    }
    
    // schedule streak reminders (evening check if no session today)
    // only schedule if user is signed in (has valid remembered login)
    private func scheduleStreakReminders(userId: Int)
    {
        // only schedule if user is signed in (has "Remember me" checked)
        if !LoginPersistenceManager.shared.hasValidRememberedLogin
        {
            return
        }
        
        guard let _rememberedUsername = LoginPersistenceManager.shared.rememberedUsername else
        {
            return
        }
        
        // verify the remembered username matches the current session
        guard let _currentUsername = UserSession.currentUsername else
        {
            return
        }
        
        if _currentUsername != _rememberedUsername
        {
            return
        }
        
        // check if user has an active streak before scheduling
        let _currentStreak = StreakTracker.shared.getStreak(userId: userId)
        if _currentStreak <= 0
        {
            // user has no streak, don't schedule streak reminder
            return
        }
        
        // schedule for 8 PM daily to check if user hasn't studied
        var _dateComponents = DateComponents()
        _dateComponents.hour = 20 // 8 PM
        _dateComponents.minute = 0
        
        let _trigger = UNCalendarNotificationTrigger(dateMatching: _dateComponents, repeats: true)
        
        let _content = UNMutableNotificationContent()
        _content.title = "Maintain Your Streak! 🔥"
        _content.body = self.getRandomMessage(filename: "streak_reminder_scheduled")
        _content.sound = .default
        _content.categoryIdentifier = "STUDY_REMINDER"
        // Note: hiddenPreviewsBodyPlaceholder is iOS-only, not available on macOS
        
        // add user info to check streak when notification fires
        _content.userInfo = ["type": "streak_reminder", "userId": userId, "username": _rememberedUsername]
        
        let _identifier = "streak_reminder"
        let _request = UNNotificationRequest(identifier: _identifier, content: _content, trigger: _trigger)
        
        notificationCenter.add(_request) 
        {
            [weak self] _error in
            if _error == nil
            {
                // Increment badge when notification is scheduled (per HIG)
                self?.incrementBadgeForNotification()
            }
        }
    }
    
    // send a streak reminder notification if user hasn't studied today
    func sendStreakReminderIfNeeded(userId: Int, currentStreak: Int)
    {
        if !canSendNotification()
        {
            return
        }
        
        // check if user has studied today
        let _activeDays = StreakTracker.shared.getActiveDays(userId: userId)
        let _today = todayString()
        
        // if already studied today, don't send reminder
        if _activeDays.contains(_today)
        {
            return
        }
        
        let _content = UNMutableNotificationContent()
        _content.title = "Don't Break Your Streak! 🔥"
        
        // customize message based on current streak
        if currentStreak > 0
        {
            _content.body = self.getRandomMessage(
                filename: "streak_reminder_sent",
                replacePlaceholders: ["streak": String(currentStreak)]
            )
        }
        else
        {
            _content.body = "Start building your study streak today!"
        }
        
        _content.sound = .default
        _content.categoryIdentifier = "STUDY_REMINDER"
        // Note: hiddenPreviewsBodyPlaceholder is iOS-only, not available on macOS
        
        let _uuid = UUID().uuidString
        let _identifier = "streak_reminder_\(_uuid)"
        let _request = UNNotificationRequest(identifier: _identifier, content: _content, trigger: nil)
        
        notificationCenter.add(_request) 
        {
            [weak self] _error in
            if _error == nil
            {
                self?.incrementTodayCount()
                // Increment badge when notification is sent (per HIG)
                self?.incrementBadgeForNotification()
            }
        }
    }
    
    // cancel all scheduled notifications
    func cancelAllNotifications()
    {
        notificationCenter.removeAllPendingNotificationRequests()
    }
    
    // cancel specific notification types
    func cancelNotifications(identifiers: [String])
    {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
    
    // list all pending notification requests (for debugging)
    func listPendingNotifications(completion: @escaping ([String]) -> Void)
    {
        notificationCenter.getPendingNotificationRequests 
        {
            _requests in
            var _identifiers: [String] = []
            for _request in _requests
            {
                let _description = "\(_request.identifier) - \(_request.content.title)"
                _identifiers.append(_description)
            }
            completion(_identifiers)
        }
    }
    
    // increment badge count when notification is sent (per HIG)
    private func incrementBadgeForNotification()
    {
        notificationCenter.getDeliveredNotifications { _notifications in
            let _badgeCount = _notifications.count + 1
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(_badgeCount)
            }
        }
    }
}

// notification delegate

// handle notification delivery and filter streak reminders based on user state
class MemorixNotificationDelegate: NSObject, UNUserNotificationCenterDelegate 
{
    static let shared = MemorixNotificationDelegate()
    
    private override init() 
    {
        super.init()
    }
    
    // called when a notification is about to be delivered
    // use this to filter notifications before they're shown
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) 
    {
        let _userInfo = notification.request.content.userInfo
        let _categoryIdentifier = notification.request.content.categoryIdentifier
        
        // check if this is a streak reminder
        if let _type = _userInfo["type"] as? String, _type == "streak_reminder"
        {
            // only show notification if:
            // 1. user is signed in (has valid remembered login)
            // 2. the username matches the remembered user
            // 3. user hasn't done their streak today
            
            if !LoginPersistenceManager.shared.hasValidRememberedLogin
            {
                // don't show notification - user not signed in
                completionHandler([])
                return
            }
            
            guard let _rememberedUsername = LoginPersistenceManager.shared.rememberedUsername else
            {
                completionHandler([])
                return
            }
            
            guard let _notificationUsername = _userInfo["username"] as? String else
            {
                completionHandler([])
                return
            }
            
            if _rememberedUsername != _notificationUsername
            {
                // username mismatch, don't show
                completionHandler([])
                return
            }
            
            guard let _userId = _userInfo["userId"] as? Int else
            {
                completionHandler([])
                return
            }
            
            // check if user has already done their streak today
            let _activeDays = StreakTracker.shared.getActiveDays(userId: _userId)
            let _formatter = DateFormatter()
            _formatter.dateFormat = "yyyy-MM-dd"
            let _today = _formatter.string(from: Date())
            
            if _activeDays.contains(_today)
            {
                // user already did their streak today, don't show notification
                completionHandler([])
                return
            }
            
            // check if user has an active streak
            let _currentStreak = StreakTracker.shared.getStreak(userId: _userId)
            if _currentStreak <= 0
            {
                // user has no streak, don't show streak reminder notification
                completionHandler([])
                return
            }
            
            // App is in foreground - handle gracefully per HIG
            // For non-critical notifications (reminders), only increment badge
            // For critical notifications (achievements), show banner
            if _categoryIdentifier == "ACHIEVEMENT"
            {
                // Achievement notifications are critical - show banner
                incrementBadge()
                completionHandler([.banner, .sound, .badge])
            }
            else
            {
                // Reminder notifications - handle gracefully, just increment badge
                incrementBadge()
                completionHandler([.badge]) // Only badge, no banner/sound when app is in foreground
            }
        }
        else
        {
            // Not a streak reminder
            if _categoryIdentifier == "ACHIEVEMENT"
            {
                // Achievement notifications are critical - show banner
                incrementBadge()
                completionHandler([.banner, .sound, .badge])
            }
            else
            {
                // Other notifications - handle gracefully when app is in foreground
                incrementBadge()
                completionHandler([.badge]) // Only badge, no banner/sound when app is in foreground
            }
        }
    }
    
    // increment badge count for unread notifications
    private func incrementBadge()
    {
        let _center = UNUserNotificationCenter.current()
        _center.getDeliveredNotifications { _notifications in
            let _badgeCount = _notifications.count
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(_badgeCount + 1)
            }
        }
    }
    
    // called when user interacts with a notification
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) 
    {
        // Clear badge when user interacts with notification (per HIG)
        // Badge should be cleared when notifications are viewed
        center.getDeliveredNotifications { _notifications in
            // Remove the notification that was interacted with
            let _remainingCount = max(0, _notifications.count - 1)
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(_remainingCount)
            }
        }
        
        completionHandler()
    }
}

// date formatter extension

extension DateFormatter
{
    func apply(_ block: (DateFormatter) -> Void) -> DateFormatter
    {
        block(self)
        return self
    }
}


