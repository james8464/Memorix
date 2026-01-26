import Foundation
import SwiftUI
import SQLite3
import UserNotifications
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class AchievementNotificationManager {
    static let shared = AchievementNotificationManager()
    private init() { requestNotificationPermission() }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func notifyAchievementsUnlocked(achievementKeys: [String], completion: (() -> Void)? = nil) {
        guard !achievementKeys.isEmpty else { return }

        DispatchQueue.global(qos: .userInitiated).async {
            let achievements = self.loadAchievementDetails(keys: achievementKeys)

            DispatchQueue.main.async {
                self.showSystemNotification(achievements: achievements)
                Sound.success()
                completion?()
            }
        }
    }
    
    private func loadAchievementDetails(keys: [String]) -> [(title: String, description: String, icon: String)] {
        var results: [(title: String, description: String, icon: String)] = []

        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return results }

        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return results }
        defer { sqlite3_close(db) }

        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        let placeholders = Array(repeating: "?", count: keys.count).joined(separator: ",")
        let sql = "SELECT title, description, icon FROM achievements WHERE key IN (\(placeholders));"

        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            for index in 0..<keys.count {
                let key = keys[index]
                let position = Int32(index + 1)
                sqlite3_bind_text(stmt, position, (key as NSString).utf8String, -1, sqliteTransient)
            }

            while sqlite3_step(stmt) == SQLITE_ROW {
                let title = String(cString: sqlite3_column_text(stmt, 0)!)
                let description = String(cString: sqlite3_column_text(stmt, 1)!)
                let icon = String(cString: sqlite3_column_text(stmt, 2)!)
                results.append((title: title, description: description, icon: icon))
            }
            sqlite3_finalize(stmt)
        }

        return results
    }
    
    private func showSystemNotification(achievements: [(title: String, description: String, icon: String)]) {
        guard !achievements.isEmpty else { return }

        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.sound = .default

        if achievements.count == 1 {
            content.title = "Achievement Unlocked!"
            content.body = achievements[0].title
        } else {
            let first = achievements[0]
            let remaining = achievements.count - 1
            content.title = "\(achievements.count) Achievements Unlocked!"

            if remaining == 1 {
                content.body = "\(first.title) and 1 more achievement"
            } else {
                content.body = "\(first.title) and \(remaining) more achievements"
            }
        }

        content.categoryIdentifier = "ACHIEVEMENT"
        let uuid = UUID().uuidString
        let identifier = "achievement_\(uuid)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)

        center.add(request) { [weak self] error in
            if error == nil { self?.incrementBadgeForNotification() }
        }
    }
    
    private func incrementBadgeForNotification() {
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { notifications in
            let badgeCount = notifications.count + 1
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(badgeCount)
            }
        }
    }
}

final class NotificationScheduler {
    static let shared = NotificationScheduler()

    private let notificationCenter = UNUserNotificationCenter.current()
    private var notificationCounts: [String: Int] = [:]
    private let countsKey = "com.memorix.notificationCounts"
    private var messageCache: [String: [String]] = [:]

    private init() {
        loadNotificationCounts()
        setupNotificationCategories()
        cleanupOldCounts()
    }
    
    private func loadNotificationMessages(filename: String) -> [String] {
        if let cached = messageCache[filename] { return cached }

        var url: URL?

        if let bundleUrl = Bundle.main.url(forResource: filename, withExtension: "txt", subdirectory: "Utils/Notifications") {
            url = bundleUrl
        } else if let bundleUrl = Bundle.main.url(forResource: filename, withExtension: "txt") {
            url = bundleUrl
        } else {
            if let resourcePath = Bundle.main.resourcePath {
                let filePath = (resourcePath as NSString).appendingPathComponent("Utils/Notifications/\(filename).txt")
                if FileManager.default.fileExists(atPath: filePath) {
                    url = URL(fileURLWithPath: filePath)
                }
            }

            if url == nil {
                let currentFile = (#file as NSString).deletingLastPathComponent
                let sourcePath = (currentFile as NSString).appendingPathComponent("Notifications/\(filename).txt")
                if FileManager.default.fileExists(atPath: sourcePath) {
                    url = URL(fileURLWithPath: sourcePath)
                }
            }
        }

        guard let fileUrl = url else { return [] }

        do {
            let content = try String(contentsOf: fileUrl, encoding: .utf8)
            let messages = content.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            messageCache[filename] = messages
            return messages
        } catch {
            return []
        }
    }
    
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
    
    private func setupNotificationCategories() {
        let category = UNNotificationCategory(identifier: "STUDY_REMINDER", actions: [], intentIdentifiers: [], options: [])
        notificationCenter.setNotificationCategories([category])
    }
    
    private func loadNotificationCounts() {
        if let data = UserDefaults.standard.data(forKey: countsKey) {
            do {
                notificationCounts = try JSONDecoder().decode([String: Int].self, from: data)
            } catch {}
        }
    }

    private func saveNotificationCounts() {
        do {
            let data = try JSONEncoder().encode(notificationCounts)
            UserDefaults.standard.set(data, forKey: countsKey)
        } catch {}
    }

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
    
    private func todayString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    private func getTodayCount() -> Int {
        let today = todayString()
        return notificationCounts[today] ?? 0
    }

    private func incrementTodayCount() {
        let today = todayString()
        let currentCount = getTodayCount()
        notificationCounts[today] = currentCount + 1
        saveNotificationCounts()
    }

    private func canSendNotification() -> Bool { true }
    
    func requestPermissionIfNeeded(completion: ((Bool) -> Void)? = nil) {
        notificationCenter.getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                Task {
                    do {
                        let granted = try await self.notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
                        completion?(granted)
                    } catch {
                        completion?(false)
                    }
                }
            } else {
                let isAuthorized = settings.authorizationStatus == .authorized
                completion?(isAuthorized)
            }
        }
    }
    
    func updateScheduledNotifications(settings: UserSettings, userId: Int) {
        cancelAllNotifications()
        guard settings.notificationsEnabled else { return }

        requestPermissionIfNeeded()

        if settings.dailyStudyReminders {
            scheduleDailyStudyReminders(time: settings.reminderTime, includeWeekends: settings.weekendReminders)
        }

        if settings.streakReminders {
            scheduleStreakReminders(userId: userId)
        }
    }
    
    private func scheduleDailyStudyReminders(time: Date, includeWeekends: Bool) {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute], from: time)
        let weekdayValues = includeWeekends ? [1, 2, 3, 4, 5, 6, 7] : [2, 3, 4, 5, 6]

        for weekday in weekdayValues {
            var dateComponents = DateComponents()
            dateComponents.weekday = weekday
            dateComponents.hour = components.hour
            dateComponents.minute = components.minute

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)

            let content = UNMutableNotificationContent()
            content.title = "Time to Study! 📚"
            content.body = getRandomMessage(filename: "daily_study_reminder")
            content.sound = .default
            content.categoryIdentifier = "STUDY_REMINDER"

            let identifier = "daily_reminder_\(weekday)"
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

            notificationCenter.add(request) { _ in }
        }
    }
    
    private func scheduleStreakReminders(userId: Int) {
        guard LoginPersistenceManager.shared.hasValidRememberedLogin,
              let rememberedUsername = LoginPersistenceManager.shared.rememberedUsername,
              let currentUsername = UserSession.currentUsername,
              currentUsername == rememberedUsername,
              StreakTracker.shared.getStreak(userId: userId) > 0 else { return }

        var dateComponents = DateComponents()
        dateComponents.hour = 20
        dateComponents.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)

        let content = UNMutableNotificationContent()
        content.title = "Maintain Your Streak! 🔥"
        content.body = getRandomMessage(filename: "streak_reminder_scheduled")
        content.sound = .default
        content.categoryIdentifier = "STUDY_REMINDER"
        content.userInfo = ["type": "streak_reminder", "userId": userId, "username": rememberedUsername]

        let identifier = "streak_reminder"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        notificationCenter.add(request) { [weak self] error in
            if error == nil { self?.incrementBadgeForNotification() }
        }
    }
    
    func sendStreakReminderIfNeeded(userId: Int, currentStreak: Int) {
        guard canSendNotification() else { return }

        let activeDays = StreakTracker.shared.getActiveDays(userId: userId)
        let today = todayString()
        guard !activeDays.contains(today) else { return }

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

        notificationCenter.add(request) { [weak self] error in
            if error == nil {
                self?.incrementTodayCount()
                self?.incrementBadgeForNotification()
            }
        }
    }
    
    func cancelAllNotifications() {
        notificationCenter.removeAllPendingNotificationRequests()
    }

    func cancelNotifications(identifiers: [String]) {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func listPendingNotifications(completion: @escaping ([String]) -> Void) {
        notificationCenter.getPendingNotificationRequests { requests in
            let identifiers = requests.map { "\($0.identifier) - \($0.content.title)" }
            completion(identifiers)
        }
    }

    private func incrementBadgeForNotification() {
        notificationCenter.getDeliveredNotifications { notifications in
            let badgeCount = notifications.count + 1
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(badgeCount)
            }
        }
    }
}

class MemorixNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = MemorixNotificationDelegate()

    private override init() { super.init() }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let userInfo = notification.request.content.userInfo
        let categoryIdentifier = notification.request.content.categoryIdentifier

        if let type = userInfo["type"] as? String, type == "streak_reminder" {
            guard LoginPersistenceManager.shared.hasValidRememberedLogin,
                  let rememberedUsername = LoginPersistenceManager.shared.rememberedUsername,
                  let notificationUsername = userInfo["username"] as? String,
                  rememberedUsername == notificationUsername,
                  let userId = userInfo["userId"] as? Int else {
                completionHandler([])
                return
            }

            let activeDays = StreakTracker.shared.getActiveDays(userId: userId)
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            let today = formatter.string(from: Date())

            guard !activeDays.contains(today),
                  StreakTracker.shared.getStreak(userId: userId) > 0 else {
                completionHandler([])
                return
            }

            if categoryIdentifier == "ACHIEVEMENT" {
                incrementBadge()
                completionHandler([.banner, .sound, .badge])
            } else {
                incrementBadge()
                completionHandler([.badge])
            }
        } else {
            if categoryIdentifier == "ACHIEVEMENT" {
                incrementBadge()
                completionHandler([.banner, .sound, .badge])
            } else {
                incrementBadge()
                completionHandler([.badge])
            }
        }
    }
    
    private func incrementBadge() {
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { notifications in
            let badgeCount = notifications.count
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(badgeCount + 1)
            }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        center.getDeliveredNotifications { notifications in
            let remainingCount = max(0, notifications.count - 1)
            DispatchQueue.main.async {
                UNUserNotificationCenter.current().setBadgeCount(remainingCount)
            }
        }
        completionHandler()
    }
}

extension DateFormatter {
    func apply(_ block: (DateFormatter) -> Void) -> DateFormatter {
        block(self)
        return self
    }
}


