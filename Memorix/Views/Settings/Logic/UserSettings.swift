
import Foundation
import SwiftUI

struct UserSettings: Codable //OBJECTIVE SP-3.1
{
    var homeContentDisplay: HomeContentOption = .recent
    
    var notificationsEnabled: Bool = false
    var streakReminders: Bool = false
    var dailyStudyReminders: Bool = false
    var reminderTime: Date =
    {
        let _defaultReminderTimeOption = Calendar.current.date(from: DateComponents(hour: 9, minute: 0))
        if let _defaultReminderTime = _defaultReminderTimeOption
        {
            return _defaultReminderTime
        }
        return Date()
    }()
    var weekendReminders: Bool = false
    
    // sound settings
    var soundEffectsEnabled: Bool = true
    var systemSoundsEnabled: Bool = true
    var quizSoundsEnabled: Bool = true
    var blocksSoundsEnabled: Bool = true
    var ticTacToeSoundsEnabled: Bool = true
    var memoryLadderSoundsEnabled: Bool = true
    var flashcardReviewSoundsEnabled: Bool = true
    var testingSoundsEnabled: Bool = true
    
    // profile picture path (stored in Media folder like flashcard media)
    var profilePicPath: String?
    
    // constructor
    init() {}
}


enum ThemeOption: String, CaseIterable, Codable
{
    case light = "light"
    case dark = "dark"
    case system = "system"
    
    var _displayName: String
    {
        switch self
        {
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        case .system:
            return "System"
        }
    }
    
    var _icon: String
    {
        switch self
        {
        case .light:
            return "sun.max"
        case .dark:
            return "moon"
        case .system:
            return "gear"
        }
    }
    
    // convert to a SwiftUI colour scheme value, resolving .system to nil (which uses system preference)
    var _colourScheme: ColorScheme?
    {
        switch self
        {
        case .light:
            return .light
        case .dark:
            return .dark
        case .system:
            return nil // nil means use system preference
        }
    }
}

// home content option enum

enum HomeContentOption: String, CaseIterable, Codable
{
    case recent = "recent"
    case recommended = "recommended"
    case oldest = "oldest"
    
    var displayName: String
    {
        switch self
        {
        case .recent:
            return "Recent"
        case .recommended:
            return "Recommended"
        case .oldest:
            return "Oldest"
        }
    }
    
    var icon: String
    {
        switch self
        {
        case .recent:
            return "clock"
        case .recommended:
            return "star"
        case .oldest:
            return "calendar"
        }
    }
}

// user settings manager

class UserSettingsManager: ObservableObject
{
    static let shared = UserSettingsManager()
    
    @Published var settings: UserSettings = UserSettings()
    
    private init() {}
    
    // file operations
    
    // get the URL for the user's settings file
    private func settingsFileURL() -> URL?
    {
        return UserSession.getUserSettingsURL()
    }
    
    // load settings from JSON file
    func loadSettings()
    {
        guard let _fileURL = settingsFileURL() else
        {
            return
        }
        
        do
        {
            let _data = try Data(contentsOf: _fileURL)
            let _decoder = JSONDecoder()
            settings = try _decoder.decode(UserSettings.self, from: _data)
        }
        catch
        {
            // use default settings if file doesn't exist or can't be read
            settings = UserSettings()
            
            // if file doesn't exist, create it with default settings
            if !FileOperations.fileExists(at: _fileURL)
            {
                _ = saveSettings() // this will create the file with default settings
            }
        }
    }
    
    // save settings to JSON file
    func saveSettings() -> Bool
    {
        guard let _fileURL = settingsFileURL() else
        {
            return false
        }
        
        // ensure user folder exists
        let _userFolderURL = _fileURL.deletingLastPathComponent()
        do
        {
            try FileOperations.createDirectoryIfNeeded(at: _userFolderURL)
        }
        catch
        {
            return false
        }
        
        do
        {
            let _encoder = JSONEncoder()
            _encoder.outputFormatting = .prettyPrinted
            let _data = try _encoder.encode(settings)
            try _data.write(to: _fileURL)
            return true
        }
        catch
        {
            return false
        }
    }
    
    // check if settings file exists
    func settingsFileExists() -> Bool
    {
        guard let _fileURL = settingsFileURL() else
        {
            return false
        }
        return FileOperations.fileExists(at: _fileURL)
    }
}
