import Foundation
import SwiftUI
import SQLite3
import UserNotifications
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - achievement notification manager

// manages achievement notifications using macOS Notification Center
final class AchievementNotificationManager
{
    static let shared = AchievementNotificationManager()
    private init()
    {
        // request notification permission on first use
        requestNotificationPermission()
    }
    
    // requests permission to send notifications from the user
    private func requestNotificationPermission()
    {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        { _granted, _error in
            // permission requested, result doesn't matter for now
        }
    }
    
    // shows a macOS system notification when achievements are unlocked
    func notifyAchievementsUnlocked(achievementKeys: [String], completion: (() -> Void)? = nil)
    {
        if achievementKeys.isEmpty
        {
            return
        }
        
        // load achievement details from database (do this on background thread)
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _achievements = self.loadAchievementDetails(keys: achievementKeys)
            
            // switch back to main thread for UI updates
            DispatchQueue.main.async
            {
                // show system notification
                self.showSystemNotification(achievements: _achievements)
                
                // play achievement sound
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
        for _key in keys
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
    
    // shows a macOS system notification via Notification Center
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
            _content.body = "\(_achievement.title) - \(_achievement.description)"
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
        { _error in
            // notification scheduled (or failed silently)
        }
    }
}

// MARK: - notification scheduler

// manages scheduled notifications for study reminders and streak alerts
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
    
    // sets up notification categories for actions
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
    
    // loads notification counts from UserDefaults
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
    
    // saves notification counts to UserDefaults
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
    
    // cleans up notification counts older than today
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
    
    // gets today's date string for tracking
    private func todayString() -> String
    {
        let _formatter = DateFormatter()
        _formatter.dateFormat = "yyyy-MM-dd"
        return _formatter.string(from: Date())
    }
    
    // gets the current notification count for today
    private func getTodayCount() -> Int
    {
        let _today = todayString()
        if let _count = notificationCounts[_today]
        {
            return _count
        }
        return 0
    }
    
    // increments today's notification count
    private func incrementTodayCount()
    {
        let _today = todayString()
        let _currentCount = getTodayCount()
        notificationCounts[_today] = _currentCount + 1
        saveNotificationCounts()
    }
    
    // checks if we can send a notification (respects max per day)
    private func canSendNotification(maxPerDay: Int) -> Bool
    {
        let _todayCount = getTodayCount()
        return _todayCount < maxPerDay
    }
    
    // requests notification permission if not already granted
    func requestPermissionIfNeeded(completion: ((Bool) -> Void)? = nil)
    {
        notificationCenter.getNotificationSettings 
        { _settings in
            if _settings.authorizationStatus == .notDetermined
            {
                // permission not asked yet, request it
                self.notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
                { _granted, _error in
                    if _error != nil
                    {
                        if completion != nil
                        {
                            completion!(false)
                        }
                    }
                    else
                    {
                        if completion != nil
                        {
                            completion!(_granted)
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
    
    // updates all scheduled notifications based on current settings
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
    
    // schedules daily study reminders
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
            _content.body = "Don't forget to review your flashcards today"
            _content.sound = .default
            _content.categoryIdentifier = "STUDY_REMINDER"
            
            let _identifier = "daily_reminder_\(_weekday)"
            let _request = UNNotificationRequest(identifier: _identifier, content: _content, trigger: _trigger)
            
            notificationCenter.add(_request) 
            { _error in
                // notification scheduled (or failed silently)
            }
        }
    }
    
    // schedules streak reminders (evening check if no session today)
    // only schedules if user is signed in (has valid remembered login)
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
        
        // schedule for 8 PM daily to check if user hasn't studied
        var _dateComponents = DateComponents()
        _dateComponents.hour = 20 // 8 PM
        _dateComponents.minute = 0
        
        let _trigger = UNCalendarNotificationTrigger(dateMatching: _dateComponents, repeats: true)
        
        let _content = UNMutableNotificationContent()
        _content.title = "Maintain Your Streak! 🔥"
        _content.body = "Complete a study session today to keep your streak alive"
        _content.sound = .default
        _content.categoryIdentifier = "STUDY_REMINDER"
        
        // add user info to check streak when notification fires
        _content.userInfo = ["type": "streak_reminder", "userId": userId, "username": _rememberedUsername]
        
        let _identifier = "streak_reminder"
        let _request = UNNotificationRequest(identifier: _identifier, content: _content, trigger: _trigger)
        
        notificationCenter.add(_request) 
        { _error in
            // notification scheduled (or failed silently)
        }
    }
    
    // sends a streak reminder notification if user hasn't studied today
    func sendStreakReminderIfNeeded(userId: Int, maxPerDay: Int, currentStreak: Int)
    {
        if !canSendNotification(maxPerDay: maxPerDay)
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
            _content.body = "You have a \(currentStreak)-day streak. Study now to keep it going!"
        }
        else
        {
            _content.body = "Start building your study streak today!"
        }
        
        _content.sound = .default
        _content.categoryIdentifier = "STUDY_REMINDER"
        
        let _uuid = UUID().uuidString
        let _identifier = "streak_reminder_\(_uuid)"
        let _request = UNNotificationRequest(identifier: _identifier, content: _content, trigger: nil)
        
        notificationCenter.add(_request) 
        { [weak self] _error in
            if _error == nil
            {
                self?.incrementTodayCount()
            }
        }
    }
    
    // cancels all scheduled notifications
    func cancelAllNotifications()
    {
        notificationCenter.removeAllPendingNotificationRequests()
    }
    
    // cancels specific notification types
    func cancelNotifications(identifiers: [String])
    {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
    
    // lists all pending notification requests (for debugging)
    func listPendingNotifications(completion: @escaping ([String]) -> Void)
    {
        notificationCenter.getPendingNotificationRequests 
        { _requests in
            var _identifiers: [String] = []
            for _request in _requests
            {
                let _description = "\(_request.identifier) - \(_request.content.title)"
                _identifiers.append(_description)
            }
            completion(_identifiers)
        }
    }
}

// MARK: - notification delegate

// handles notification delivery and filters streak reminders based on user state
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
            
            // all conditions met - show the notification
            completionHandler([.banner, .sound, .badge])
        }
        else
        {
            // not a streak reminder, show normally
            completionHandler([.banner, .sound, .badge])
        }
    }
    
    // called when user interacts with a notification
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) 
    {
        completionHandler()
    }
}

// MARK: - date formatter extension

extension DateFormatter
{
    func apply(_ block: (DateFormatter) -> Void) -> DateFormatter
    {
        block(self)
        return self
    }
}


