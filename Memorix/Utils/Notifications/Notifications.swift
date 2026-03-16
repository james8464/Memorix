import Foundation
import SwiftUI
import SQLite3
import UserNotifications
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)


final class AchievementNotificationManager {
    static let shared = AchievementNotificationManager()
    // constructor
    private init() { requestNotificationPermission() }

    // processes request notification permission
    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }


    // processes notify achievements unlocked
    func notifyAchievementsUnlocked(achievementKeys: [String], completion: (() -> Void)? = nil)
    {

        DispatchQueue.global(qos: .userInitiated).async {
            let _achievements = self.loadAchievementDetails(keys: achievementKeys)

            DispatchQueue.main.async
            {
                if _achievements.isEmpty
                {
                    completion?()
                    return
                }
                self.showSystemNotification(achievements: _achievements)
                Sound.success()
                completion?()
            }
        }
    }

    // loads achievement details
    private func loadAchievementDetails(keys: [String]) -> [(title: String, description: String, icon: String)] {
        var results: [(title: String, description: String, icon: String)] = []

        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return results
        }
        var database: OpaquePointer? = nil
        if sqlite3_open(DatabaseManager.databaseURL.path, &database) != SQLITE_OK {return results}
        defer { sqlite3_close(database) }

        _ = sqlite3_exec(database, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        let placeholders = Array(repeating: "?", count: keys.count).joined(separator: ",")
        let sql =
            """
            SELECT title, description, icon
            FROM achievements
            WHERE key IN (\(placeholders));
            """

        var _statement: OpaquePointer?
        if sqlite3_prepare_v2(database, sql, -1, &_statement, nil) == SQLITE_OK {
            for index in 0..<keys.count {
                let key = keys[index]
                let position = Int32(index + 1)
                sqlite3_bind_text(_statement, position, (key as NSString).utf8String, -1, sqliteTransient)
            }

            while sqlite3_step(_statement) == SQLITE_ROW {
                let title = String(cString: sqlite3_column_text(_statement, 0)!)
                let description = String(cString: sqlite3_column_text(_statement, 1)!)
                let icon = String(cString: sqlite3_column_text(_statement, 2)!)
                results.append((title: title, description: description, icon: icon))
            }
            sqlite3_finalize(_statement)
        }

        return results
    }

    // processes show system notification
    private func showSystemNotification(achievements: [(title: String, description: String, icon: String)])
    {
        if achievements.isEmpty
        {
            return
        }

        let centre = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.sound = .default

        if achievements.count == 1
        {
            content.title = "Achievement Unlocked!"
            content.body = achievements[0].title
        }
        else
        {
            let _first = achievements[0]
            let _remaining = achievements.count - 1
            content.title = "\(achievements.count) Achievements Unlocked!"

            if _remaining == 1
            {
                content.body = "\(_first.title) and 1 more achievement"
            }
            else
            {
                content.body = "\(_first.title) and \(_remaining) more achievements"
            }
        }

        content.categoryIdentifier = "ACHIEVEMENT"
        let uuid = UUID().uuidString
        let identifier = "achievement_\(uuid)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)

        centre.add(request) { [weak self] error in
            if error == nil { self?.incrementBadgeForNotification() }
        }
    }

    // processes increment badge for notification
    private func incrementBadgeForNotification() {
        let centre = UNUserNotificationCenter.current()
        centre.getDeliveredNotifications { notifications in
            let _badgeCount = notifications.count + 1
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(_badgeCount)
            }
        }
    }
}


final class NotificationScheduler {
    static let shared = NotificationScheduler()


    private let notificationCentre = UNUserNotificationCenter.current()
    private let temporaryStreakReminderHourKey = "temporaryStreakReminderHour"
    private let temporaryStreakReminderMinuteKey = "temporaryStreakReminderMinute"
    private var notificationCounts: [String: Int] = [:]
    private let countsKey = "com.memorix.notificationCounts"
    private var messageCache: [String: [String]] = [:]

    // constructor
    private init() {
        loadNotificationCounts()
        setupNotificationCategories()
        cleanupOldCounts()
    }

    // loads notification messages
    private func loadNotificationMessages(filename: String) -> [String] {
        if let _cached = messageCache[filename] { return _cached }

        var _url: URL?

        if let _bundleUrl = Bundle.main.url(forResource: filename, withExtension: "txt", subdirectory: "Utils/Notifications") {
            _url = _bundleUrl
        } else if let _bundleUrl = Bundle.main.url(forResource: filename, withExtension: "txt") {
            _url = _bundleUrl
        } else {
            if let _resourcePath = Bundle.main.resourcePath {
                let _filePath = (_resourcePath as NSString).appendingPathComponent("Utils/Notifications/\(filename).txt")
                if FileManager.default.fileExists(atPath: _filePath) {
                    _url = URL(fileURLWithPath: _filePath)
                }
            }

            if _url == nil {
                let _currentFile = (#file as NSString).deletingLastPathComponent
                let _sourcePath = (_currentFile as NSString).appendingPathComponent("Notifications/\(filename).txt")
                if FileManager.default.fileExists(atPath: _sourcePath) {
                    _url = URL(fileURLWithPath: _sourcePath)
                }
            }
        }


        guard let _fileUrl = _url
        else
        {
            return []
        }

        do {
            let _content = try String(contentsOf: _fileUrl, encoding: .utf8)
            let _lines = _content.components(separatedBy: .newlines)
            var _messages: [String] = []
            for _line in _lines
            {
                let _trimmedLine = _line.trimmingCharacters(in: .whitespacesAndNewlines)
                if !_trimmedLine.isEmpty
                {
                    _messages.append(_trimmedLine)
                }
            }
            messageCache[filename] = _messages
            return _messages
        }
        catch {
            return []
        }
    }

    // gets random message
    private func getRandomMessage(filename: String, replacePlaceholders: [String: String] = [:]) -> String {
        let messages = loadNotificationMessages(filename: filename)

        guard !messages.isEmpty else {
            switch filename {
            case "daily_study_reminder": return "Don't forget to review your flashcards today"
            case "streak_reminder_scheduled": return "Complete a study session today to keep your streak alive"
            case "streak_reminder_sent": return "Study now to keep your streak going!"
            default: return ""
            }
        }

        let randomIndex = Int.random(in: 0..<messages.count)
        var message = messages[randomIndex]

        for (key, value) in replacePlaceholders {
            message = message.replacingOccurrences(of: "{\(key)}", with: value)
        }

        return message
    }

    // processes setup notification categories
    private func setupNotificationCategories() {
        let category = UNNotificationCategory(identifier: "STUDY_REMINDER", actions: [], intentIdentifiers: [], options: [])
        notificationCentre.setNotificationCategories([category])
    }


    // loads notification counts
    private func loadNotificationCounts() {
        if let _data = UserDefaults.standard.data(forKey: countsKey) {
            do {
                notificationCounts = try JSONDecoder().decode([String: Int].self, from: _data)
            }
            catch {
                _ = error
            }
        }
    }

    // saves notification counts
    private func saveNotificationCounts() {
        do {
            let _data = try JSONEncoder().encode(notificationCounts)
            UserDefaults.standard.set(_data, forKey: countsKey)
        }
        catch {
            _ = error
        }
    }

    // processes cleanup old counts
    private func cleanupOldCounts() {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Date())

        var newCounts: [String: Int] = [:]
        for entry in notificationCounts where entry.key == today {
            newCounts[entry.key] = entry.value
        }
        notificationCounts = newCounts
        saveNotificationCounts()
    }

    // processes today string
    private func todayString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    // gets today count
    private func getTodayCount() -> Int {
        let _today = todayString()
        if let _count = notificationCounts[_today] {return _count}
        return 0
    }

    // processes increment today count
    private func incrementTodayCount() {
        let today = todayString()
        let currentCount = getTodayCount()
        notificationCounts[today] = currentCount + 1
        saveNotificationCounts()
    }

    // checks whether can send notification
    private func canSendNotification() -> Bool { true }

    // processes request permission if needed
    func requestPermissionIfNeeded(completion: ((Bool) -> Void)? = nil) { //OBJECTIVE SP-1.2
        notificationCentre.getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                Task {
                    do {
                        let _granted = try await self.notificationCentre.requestAuthorization(options: [.alert, .sound, .badge])
                        completion?(_granted)
                    }
                    catch {
                        completion?(false)
                    }
                }
            } else {
                let _isAuthorised = settings.authorizationStatus == .authorized
                completion?(_isAuthorised)
            }
        }
    }

    // updates scheduled notifications
    func updateScheduledNotifications(settings: UserSettings, userId: Int) { //OBJECTIVE SP-1.1, SP-1.2
        cancelAllNotifications()

        requestPermissionIfNeeded()

        if settings.dailyStudyReminders {
            scheduleDailyStudyReminders(time: settings.reminderTime, includeWeekends: settings.weekendReminders)
        }

        if settings.streakReminders {
            scheduleStreakReminders(userId: userId)
        }
    }

    // processes schedule daily study reminders
    private func scheduleDailyStudyReminders(time: Date, includeWeekends: Bool) { //OBJECTIVE SP-1.2
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute], from: time)
        let weekdayValues: [Int]
        if includeWeekends
        {
            weekdayValues = [1, 2, 3, 4, 5, 6, 7]
        }
        else
        {
            weekdayValues = [2, 3, 4, 5, 6]
        }

        for weekday in weekdayValues {
            var _dateComponents = DateComponents()
            _dateComponents.weekday = weekday
            _dateComponents.hour = components.hour
            _dateComponents.minute = components.minute

            let _trigger = UNCalendarNotificationTrigger(dateMatching: _dateComponents, repeats: true)

            let _content = UNMutableNotificationContent()
            _content.title = "Time to Study! 📚"
            _content.body = getRandomMessage(filename: "daily_study_reminder")
            _content.sound = .default
            _content.categoryIdentifier = "STUDY_REMINDER"

            let _identifier = "daily_reminder_\(weekday)"
            let _request = UNNotificationRequest(identifier: _identifier, content: _content, trigger: _trigger)

            notificationCentre.add(_request) { _ in }
        }
    }

    // reads the temporary streak reminder time
    private func streakReminderTimeComponents() -> DateComponents
    {
        let _defaults = UserDefaults.standard
        let _storedHour = _defaults.integer(forKey: temporaryStreakReminderHourKey)
        let _storedMinute = _defaults.integer(forKey: temporaryStreakReminderMinuteKey)

        var _hour = 20
        if _defaults.object(forKey: temporaryStreakReminderHourKey) != nil
        {
            _hour = min(max(_storedHour, 0), 23)
        }

        var _minute = 0
        if _defaults.object(forKey: temporaryStreakReminderMinuteKey) != nil
        {
            _minute = min(max(_storedMinute, 0), 59)
        }

        var _dateComponents = DateComponents()
        _dateComponents.hour = _hour
        _dateComponents.minute = _minute
        return _dateComponents
    }

    // processes schedule streak reminders
    private func scheduleStreakReminders(userId: Int) { //OBJECTIVE SK-2.1, SK-2.2
        guard let rememberedUsername = LoginPersistence.shared.rememberedUsername,
              let currentUsername = UserSession.currentUsername
        else
        {
            return
        }
        if !(LoginPersistence.shared.hasValidRememberedLogin) {return}
        if !(currentUsername == rememberedUsername) {return}
        if !(StreakTracker.shared.getStreak(userId: userId) > 0) {return}

        let dateComponents = streakReminderTimeComponents()

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)

        let content = UNMutableNotificationContent()
        content.title = "Maintain Your Streak! 🔥"
        content.body = getRandomMessage(filename: "streak_reminder_scheduled")
        content.sound = .default
        content.categoryIdentifier = "STUDY_REMINDER"
        content.userInfo = ["type": "streak_reminder", "userId": userId, "username": rememberedUsername]

        let identifier = "streak_reminder"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        notificationCentre.add(request) { [weak self] error in
            if error == nil { self?.incrementBadgeForNotification() }
        }
    }

    // processes send streak reminder if needed
    func sendStreakReminderIfNeeded(userId: Int, currentStreak: Int) { //OBJECTIVE SK-2.1
        let content = UNMutableNotificationContent()
        content.title = "Don't Break Your Streak! 🔥"

        if currentStreak > 0 {
            content.body = getRandomMessage(filename: "streak_reminder_sent", replacePlaceholders: ["streak": String(currentStreak)])
        } else {
            content.body = "Start building your study streak today!"
        }

        content.sound = .default
        content.categoryIdentifier = "STUDY_REMINDER"

        let uuid = UUID().uuidString
        let identifier = "streak_reminder_\(uuid)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)

        notificationCentre.add(request) { [weak self] error in
            if error == nil {
                self?.incrementTodayCount()
                self?.incrementBadgeForNotification()
            }
        }
    }

    // processes cancel all notifications
    func cancelAllNotifications() {
        notificationCentre.removeAllPendingNotificationRequests()
    }

    // processes cancel notifications
    func cancelNotifications(identifiers: [String]) {
        notificationCentre.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    // processes list pending notifications
    func listPendingNotifications(completion: @escaping ([String]) -> Void) {
        notificationCentre.getPendingNotificationRequests { requests in
            var _identifiers: [String] = []
            for _request in requests
            {
                let _summary = "\(_request.identifier) - \(_request.content.title)"
                _identifiers.append(_summary)
            }
            completion(_identifiers)
        }
    }

    // processes increment badge for notification
    private func incrementBadgeForNotification() {
        notificationCentre.getDeliveredNotifications { notifications in
            let _badgeCount = notifications.count + 1
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(_badgeCount)
            }
        }
    }
}



class MemorixNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = MemorixNotificationDelegate()

    // constructor
    private override init() { super.init() }


    // processes user notification centre
    func userNotificationCenter(_ centre: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let _userInfo = notification.request.content.userInfo
        let _categoryIdentifier = notification.request.content.categoryIdentifier

        if let _type = _userInfo["type"] as? String, _type == "streak_reminder" {
            let _hasRememberedLogin = LoginPersistence.shared.hasValidRememberedLogin
            let _rememberedUsername = LoginPersistence.shared.rememberedUsername
            let _notificationUsername = _userInfo["username"] as? String
            let _userId = _userInfo["userId"] as? Int

            guard _hasRememberedLogin,
                  let _rememberedUsername,
                  let _notificationUsername,
                  _rememberedUsername == _notificationUsername,
                  let _userId else {
                completionHandler([])
                return
            }

            let _activeDays = StreakTracker.shared.getActiveDays(userId: _userId)
            let _formatter = DateFormatter()
            _formatter.dateFormat = "yyyy-MM-dd"
            let _today = _formatter.string(from: Date())

            let _hasStreak = StreakTracker.shared.getStreak(userId: _userId) > 0
            let _isActiveToday = _activeDays.contains(_today)

            guard !_isActiveToday, _hasStreak else {
                completionHandler([])
                return
            }

            if _categoryIdentifier == "ACHIEVEMENT" {
                incrementBadge()
                completionHandler([.banner, .sound, .badge])
            } else {
                incrementBadge()
                completionHandler([.badge])
            }
        } else {
            if _categoryIdentifier == "ACHIEVEMENT" {
                incrementBadge()
                completionHandler([.banner, .sound, .badge])
            } else {
                incrementBadge()
                completionHandler([.badge])
            }
        }
    }

    // processes increment badge
    private func incrementBadge() {
        let centre = UNUserNotificationCenter.current()
        centre.getDeliveredNotifications { notifications in
            let _badgeCount = notifications.count
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(_badgeCount + 1)
            }
        }
    }


    // processes user notification centre
    func userNotificationCenter(_ centre: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        centre.getDeliveredNotifications { notifications in
            let _remainingCount = max(0, notifications.count - 1)
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(_remainingCount)
            }
        }
        completionHandler()
    }
}


extension DateFormatter {
    // applies this section
    func apply(_ block: (DateFormatter) -> Void) -> DateFormatter {
        block(self)
        return self
    }
}
