import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

final class SettingsViewModel: ObservableObject
{
    @Published var username: String = ""
    @Published var notificationsEnabled: Bool = false
    @Published var streakReminders: Bool = false
    @Published var dailyStudyReminders: Bool = false
    @Published var reminderTime: Date = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? Date()
    @Published var weekendReminders: Bool = false
    @Published var soundEffectsEnabled: Bool = true
    @Published var systemSoundsEnabled: Bool = true
    @Published var quizSoundsEnabled: Bool = true
    @Published var blocksSoundsEnabled: Bool = true
    @Published var ticTacToeSoundsEnabled: Bool = true
    @Published var memoryLadderSoundsEnabled: Bool = true
    @Published var flashcardReviewSoundsEnabled: Bool = true
    @Published var testingSoundsEnabled: Bool = true
    @Published var themeOption: ThemeOption = .system
    @Published var homeContentDisplay: HomeContentOption = .recent
    @Published var showDeleteAccountSheet: Bool = false
    @Published var showChangeUsernameSheet: Bool = false
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""
    @Published var profileImage: NSImage? = nil

    private let settingsManager = UserSettingsManager.shared

    // load user settings into view model properties
    func load()
    {
        username = UserSession.currentUsername ?? ""

        settingsManager.loadSettings()
        let _settings: UserSettings = settingsManager.settings

        notificationsEnabled = _settings.notificationsEnabled
        streakReminders = _settings.streakReminders
        dailyStudyReminders = _settings.dailyStudyReminders
        reminderTime = _settings.reminderTime
        weekendReminders = _settings.weekendReminders

        soundEffectsEnabled = _settings.soundEffectsEnabled
        systemSoundsEnabled = _settings.systemSoundsEnabled
        quizSoundsEnabled = _settings.quizSoundsEnabled
        blocksSoundsEnabled = _settings.blocksSoundsEnabled
        ticTacToeSoundsEnabled = _settings.ticTacToeSoundsEnabled
        memoryLadderSoundsEnabled = _settings.memoryLadderSoundsEnabled
        flashcardReviewSoundsEnabled = _settings.flashcardReviewSoundsEnabled
        testingSoundsEnabled = _settings.testingSoundsEnabled

        homeContentDisplay = _settings.homeContentDisplay

        loadProfileImage()
    }

    // save view model properties back to user settings
    func save()
    {
        var _settings: UserSettings = settingsManager.settings

        _settings.notificationsEnabled = notificationsEnabled
        _settings.streakReminders = streakReminders
        _settings.dailyStudyReminders = dailyStudyReminders
        _settings.reminderTime = reminderTime
        _settings.weekendReminders = weekendReminders

        _settings.soundEffectsEnabled = soundEffectsEnabled
        _settings.systemSoundsEnabled = systemSoundsEnabled
        _settings.quizSoundsEnabled = quizSoundsEnabled
        _settings.blocksSoundsEnabled = blocksSoundsEnabled
        _settings.ticTacToeSoundsEnabled = ticTacToeSoundsEnabled
        _settings.memoryLadderSoundsEnabled = memoryLadderSoundsEnabled
        _settings.flashcardReviewSoundsEnabled = flashcardReviewSoundsEnabled
        _settings.testingSoundsEnabled = testingSoundsEnabled

        _settings.homeContentDisplay = homeContentDisplay

        settingsManager.settings = _settings
        _ = settingsManager.saveSettings()
    }

    // present open panel for changing profile image
    func changeProfileImage()
    {
        let _panel = NSOpenPanel()
        _panel.canChooseFiles = true
        _panel.canChooseDirectories = false
        _panel.allowsMultipleSelection = false
        if #available(macOS 12.0, *)
        {
            _panel.allowedContentTypes = [.png, .jpeg, .heic, .gif]
        }
        else
        {
            _panel.allowedFileTypes = ["png", "jpg", "jpeg", "heic", "gif"]
        }
        _panel.title = "Choose a profile picture"

        _panel.begin
        { response in
            guard response == .OK else
            {
                return
            }

            guard let _selectedURL: URL = _panel.url else
            {
                return
            }

            self.saveProfileImage(from: _selectedURL)
        }
    }

    // save the selected profile image to user directory
    private func saveProfileImage(from url: URL)
    {
        guard let _rootURL: URL = UserSession.getCurrentUserRoot() else
        {
            return
        }

        let _profileFolderURL: URL = _rootURL.appendingPathComponent("Profile", isDirectory: true)
        if !FileOperations.fileExists(at: _profileFolderURL)
        {
            do
            {
                try FileOperations.createDirectoryIfNeeded(at: _profileFolderURL)
            }
            catch
            {
                showShowingError("Failed to create profile folder")
                return
            }
        }

        let _destinationURL: URL = _profileFolderURL.appendingPathComponent("profile").appendingPathExtension(url.pathExtension)

        do
        {
            if FileOperations.fileExists(at: _destinationURL)
            {
                try FileOperations.safeRemoveItem(at: _destinationURL)
            }
            try FileManager.default.copyItem(at: url, to: _destinationURL)
        }
        catch
        {
            showShowingError("Failed to save profile image")
            return
        }

        settingsManager.settings.profilePicPath = _destinationURL.path
        _ = settingsManager.saveSettings()
        loadProfileImage()
    }

    // load profile image from saved path
    private func loadProfileImage()
    {
        if let _path: String = settingsManager.settings.profilePicPath
        {
            let _url: URL = URL(fileURLWithPath: _path)
            if FileOperations.fileExists(at: _url), let _image: NSImage = NSImage(contentsOf: _url)
            {
                DispatchQueue.main.async
                {
                    self.profileImage = _image
                }
            }
            else
            {
                DispatchQueue.main.async
                {
                    self.profileImage = nil
                }
            }
        }
        else
        {
            DispatchQueue.main.async
            {
                self.profileImage = nil
            }
        }
    }

    // ensure a user is currently logged in
    // request username change with error handling
    func changeUsername(to newUsername: String, currentScreen: SwiftUI.Binding<AppScreen>)
    {
        // ensure a user is currently logged in
        guard let old = UserSession.currentUsername, !old.isEmpty else
        {
            showShowingError("No user is currently logged in")
            return
        }

        // delegate username change and handle errors
        ChangeUsername.changeUsername(
            from: old,
            to: newUsername,
            currentScreen: currentScreen,
            onError: { message in
                DispatchQueue.main.async
                {
                    self.showShowingError(message)
                }
            }
        )
    }

    // delete user account and reset app state
    func deleteAccount(currentScreen: SwiftUI.Binding<AppScreen>)
    {
        guard let _username: String = UserSession.currentUsername, !_username.isEmpty else
        {
            showShowingError("No user is currently logged in")
            return
        }

        // perform account deletion and cleanup
        DeleteAccount.deleteAccount(
            username: _username,
            onSuccess: {
                DispatchQueue.main.async
                {
                    Sound.delete()
                    UserSession.setCurrentUsername(nil)
                    LoginPersistenceManager.shared.clearLoginState()
                    withAnimation(.easeInOut(duration: 0.3))
                    {
                        currentScreen.wrappedValue = .welcome
                    }
                }
            },
            onError: { message in
                DispatchQueue.main.async
                {
                    self.showShowingError(message)
                }
            }
        )
    }

    // present an error message to the user
    private func showShowingError(_ message: String)
    {
        errorMessage = message
        showError = true
        Sound.error()
    }
}

enum SettingsValidation
{
    // validate username input and return result
    static func validateUsername(_ username: String) -> UsernameValidationResult
    {
        UsernameValidationResult(username: username)
    }
}

// represents the result of username validation
struct UsernameValidationResult: Equatable
{
    let isValid: Bool
    let errorMessage: String?

    init(username: String)
    {
        // trim whitespace and newlines from username
        let _trimmedUsername: String = username.trimmingCharacters(in: .whitespacesAndNewlines)

        // check for empty username
        if _trimmedUsername.isEmpty
        {
            isValid = false
            errorMessage = "Username cannot be empty"
            return
        }

        // check minimum length requirement
        if _trimmedUsername.count < 3
        {
            isValid = false
            errorMessage = "Username must be at least 3 characters"
            return
        }

        // check maximum length requirement
        if _trimmedUsername.count > 20
        {
            isValid = false
            errorMessage = "Username must be 20 characters or less"
            return
        }

        // define allowed characters for username
        let _allowedCharacters: CharacterSet = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))

        // check for invalid characters
        if _trimmedUsername.rangeOfCharacter(from: _allowedCharacters.inverted) != nil
        {
            isValid = false
            errorMessage = "Only letters, numbers, _ and - are allowed"
            return
        }

        isValid = true
        errorMessage = nil
    }
}
