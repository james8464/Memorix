import Foundation
import SwiftUI

// MARK: - User Settings Model

struct UserSettings: Codable {
    // Theme Settings
    var theme: ThemeOption = .system
    var homeContentDisplay: HomeContentOption = .recent
    
    // Notification Settings
    var notificationsEnabled: Bool = false
    var streakReminders: Bool = false
    var dailyStudyReminders: Bool = false
    var maxNotificationsPerDay: Int = 5
    var reminderTime: Date = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? Date()
    var weekendReminders: Bool = false
    
    // Sound Settings
    var soundEffectsEnabled: Bool = true
    var systemSoundsEnabled: Bool = true
    var quizSoundsEnabled: Bool = true
    var blocksSoundsEnabled: Bool = true
    var ticTacToeSoundsEnabled: Bool = true
    var memoryLadderSoundsEnabled: Bool = true
    var flashcardReviewSoundsEnabled: Bool = true
    var testingSoundsEnabled: Bool = true
    
    
    // Default initializer
    init() {}
}

// MARK: - Theme Option Enum

enum ThemeOption: String, CaseIterable, Codable {
    case light = "light"
    case dark = "dark"
    case system = "system"
    
    var displayName: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        case .system: return "System"
        }
    }
    
    var icon: String {
        switch self {
        case .light: return "sun.max"
        case .dark: return "moon"
        case .system: return "gear"
        }
    }
    
    /// Convert to SwiftUI ColorScheme, resolving .system to nil (which uses system preference)
    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil // nil means use system preference
        }
    }
}

// MARK: - Home Content Option Enum

enum HomeContentOption: String, CaseIterable, Codable {
    case recent = "recent"
    case recommended = "recommended"
    case oldest = "oldest"
    
    var displayName: String {
        switch self {
        case .recent: return "Recent"
        case .recommended: return "Recommended"
        case .oldest: return "Oldest"
        }
    }
    
    var icon: String {
        switch self {
        case .recent: return "clock"
        case .recommended: return "star"
        case .oldest: return "calendar"
        }
    }
}

// MARK: - User Settings Manager

class UserSettingsManager: ObservableObject {
    static let shared = UserSettingsManager()
    
    @Published var settings: UserSettings = UserSettings()
    
    private init() {}
    
    // MARK: - File Operations
    
    /// Get the URL for the user's settings file
    private func settingsFileURL() -> URL? {
        return UserSession.getCurrentUserSettingsURL()
    }
    
    /// Load settings from JSON file
    func loadSettings() {
        guard let fileURL = settingsFileURL() else {
            print("Error: Could not get settings file URL")
            return
        }
        
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            settings = try decoder.decode(UserSettings.self, from: data)
            print("Settings loaded successfully from: \(fileURL.path)")
        } catch {
            print("Error loading settings: \(error.localizedDescription)")
            // Use default settings if file doesn't exist or can't be read
            settings = UserSettings()
            
            // If file doesn't exist, create it with default settings
            if !FileOperations.fileExists(at: fileURL) {
                print("Settings file doesn't exist, creating with default values")
                _ = saveSettings() // This will create the file with default settings
            }
        }
    }
    
    /// Save settings to JSON file
    func saveSettings() -> Bool {
        guard let fileURL = settingsFileURL() else {
            print("Error: Could not get settings file URL")
            return false
        }
        
        // Ensure user folder exists
        let userFolderURL = fileURL.deletingLastPathComponent()
        do {
            try FileOperations.createDirectoryIfNeeded(at: userFolderURL)
        } catch {
            print("Error creating user folder: \(error.localizedDescription)")
            return false
        }
        
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(settings)
            try data.write(to: fileURL)
            print("Settings saved successfully to: \(fileURL.path)")
            return true
        } catch {
            print("Error saving settings: \(error.localizedDescription)")
            return false
        }
    }
    
    /// Check if settings file exists
    func settingsFileExists() -> Bool {
        guard let fileURL = settingsFileURL() else { return false }
        return FileOperations.fileExists(at: fileURL)
    }
}
