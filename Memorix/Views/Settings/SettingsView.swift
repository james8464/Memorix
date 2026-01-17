import SwiftUI
import AppKit
import SQLite

struct UsernameValidationResult: Equatable
{
    let isValid: Bool
    let errorMessage: String?
    
    init(username: String)
    {
        if username.isEmpty
        {
            self.isValid = false
            self.errorMessage = nil
        }
        else if username.count < 3
        {
            self.isValid = false
            self.errorMessage = "Username must be at least 3 characters long"
        }
        else if username.contains(" ") || username.contains("\t") || username.contains("\n")
        {
            self.isValid = false
            self.errorMessage = "Username cannot contain spaces"
        }
        else if DatabaseOperations.getUserByUsername(username) != nil
        {
            self.isValid = false
            self.errorMessage = "Username is already taken"
        }
        else
        {
            self.isValid = true
            self.errorMessage = nil
        }
    }
}

struct SettingsView: SwiftUI.View
{
    @SwiftUI.Binding var currentScreen: AppScreen
    @StateObject private var settingsManager = UserSettingsManager.shared
    @State private var username: String = UserSession.currentUsername ?? ""
    @State private var currentPassword: String = ""
    @State private var newPassword: String = ""
    @State private var confirmPassword: String = ""
    @State private var profileImage: NSImage? = nil
    @State private var showingImagePicker: Bool = false
    @State private var showingDeleteAccountSheet: Bool = false
    @State private var showingLogoutAlert: Bool = false
    @State private var showingPasswordChangeSheet: Bool = false
    @State private var showingUsernameChangeSheet: Bool = false
    
    
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some SwiftUI.View { settingsRoot }
    
    private var settingsRoot: some SwiftUI.View
    {
        ScrollView(showsIndicators: false)
        {
            VStack(spacing: 24)
            {
                // Header with profile picture and username
                profileHeader
                
                // Account Information Section
                accountInformationSection
                
                // Notifications Section
                notificationsSection
                
                // Sound Effects Section
                soundEffectsSection
                
                // Account Actions Section
                accountActionsSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.never)
        .background(AppColors.background)
        .onAppear
        {
            settingsManager.loadSettings()
            updateNotifications()
            loadProfileImage()
        }
        .onChange(of: profileImage)
        { _, _ in
            saveProfileImage()
        }
        .onChange(of: settingsManager.settings.notificationsEnabled) { _, _ in
            updateNotifications()
        }
        .onChange(of: settingsManager.settings.dailyStudyReminders) { _, _ in
            updateNotifications()
        }
        .onChange(of: settingsManager.settings.streakReminders) { _, _ in
            updateNotifications()
        }
        .onChange(of: settingsManager.settings.reminderTime) { _, _ in
            updateNotifications()
        }
        .onChange(of: settingsManager.settings.weekendReminders) { _, _ in
            updateNotifications()
        }
        .sheet(isPresented: $showingImagePicker) {
            ImagePickerView(selectedImage: $profileImage)
        }
        .sheet(isPresented: $showingPasswordChangeSheet) {
            PasswordChangeSheet(
                currentPassword: $currentPassword,
                newPassword: $newPassword,
                confirmPassword: $confirmPassword,
                currentScreen: $currentScreen
            )
        }
        .sheet(isPresented: $showingUsernameChangeSheet) {
            UsernameChangeSheet(username: $username, currentScreen: $currentScreen)
        }
        .sheet(isPresented: $showingDeleteAccountSheet) {
            DeleteAccountSheet(
                isPresented: $showingDeleteAccountSheet,
                currentScreen: $currentScreen,
                onDelete: {}
            )
        }
        .alert("Log Out", isPresented: $showingLogoutAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Log Out", role: .destructive) {
                // Clear user session and remembered login state
                UserSession.setCurrentUsername(nil)
                LoginPersistenceManager.shared.clearLoginState()
                withAnimation(.easeInOut(duration: 0.3)) {
                    currentScreen = .welcome
                }
            }
        } message: {
            Text("Are you sure you want to log out?")
        }
    }
    
    // MARK: - Profile Header
    
    private var profileHeader: some SwiftUI.View
    {
        VStack(spacing: 16)
        {
            // Profile Picture
            Button(action: { showingImagePicker = true })
            {
                ZStack
                {
                    if let profileImage = profileImage
                    {
                        Image(nsImage: profileImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 100, height: 100)
                            .clipShape(Circle())
                    }
                    else
                    {
                        Circle()
                            .fill(AppColors.cardBackgroundLight)
                            .frame(width: 100, height: 100)
                            .overlay(
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.system(size: 50))
                                    .foregroundStyle(AppColors.textOpacity75)
                            )
                    }
                    
                    // Edit overlay
                    Circle()
                        .fill(Color.black.opacity(0.6))
                        .frame(width: 100, height: 100)
                        .overlay(
                            Image(systemName: "camera.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(.white)
                        )
                        .opacity(0.8)
                }
            }
            .buttonStyle(.plain)
            
            VStack(spacing: 12)
            {
                Text(username.isEmpty ? "Guest User" : username)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Tap to change profile picture")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity70)
            }
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .shadow(color: AppColors.textShadowColor, radius: 12, x: 0, y: 6)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Account Information Section
    
    private var accountInformationSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            sectionHeader(title: "Account Information", icon: "person.circle")
            
            VStack(spacing: 12)
            {
                accountInfoRow(
                    title: "Username",
                    value: username.isEmpty ? "Not set" : username,
                    icon: "person",
                    action: { showingUsernameChangeSheet = true }
                )
                
                Divider()
                    .overlay(AppColors.dividerColor)
                
                Button(action: { showingPasswordChangeSheet = true })
                {
                    HStack(spacing: 12)
                    {
                        Image(systemName: "key")
                            .foregroundStyle(AppColors.textOpacity90)
                            .frame(width: 16)
                        
                        VStack(alignment: .leading, spacing: 2)
                        {
                            Text("Change Password")
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.primaryText)
                            
                            Text("Update your account password")
                                .font(.subheadline)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                    .frame(minHeight: 44)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .shadow(color: AppColors.textShadowColor, radius: 12, x: 0, y: 6)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Notifications Section
    
    private var notificationsSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            sectionHeader(title: "Notifications", icon: "bell")
            
            VStack(spacing: 12)
            {
                notificationToggleRow(
                    title: "Enable Notifications",
                    subtitle: "Receive notifications about your study progress",
                    isOn: SwiftUI.Binding(
                        get: { settingsManager.settings.notificationsEnabled },
                        set: { settingsManager.settings.notificationsEnabled = $0; _ = settingsManager.saveSettings() }
                    ),
                    icon: "bell"
                )
                
                if settingsManager.settings.notificationsEnabled
                {
                    Divider()
                        .overlay(AppColors.dividerColor)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                            removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                        ))
                    
                    notificationToggleRow(
                        title: "Streak Reminders",
                        subtitle: "Get reminded to maintain your study streak",
                        isOn: SwiftUI.Binding(
                            get: { settingsManager.settings.streakReminders },
                            set: { settingsManager.settings.streakReminders = $0; _ = settingsManager.saveSettings() }
                        ),
                        icon: "flame"
                    )
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                        removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                    ))
                    
                    Divider()
                        .overlay(AppColors.dividerColor)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                            removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                        ))
                    
                    notificationToggleRow(
                        title: "Daily Study Reminders",
                        subtitle: "Reminders to study at your preferred time",
                        isOn: SwiftUI.Binding(
                            get: { settingsManager.settings.dailyStudyReminders },
                            set: { settingsManager.settings.dailyStudyReminders = $0; _ = settingsManager.saveSettings() }
                        ),
                        icon: "clock"
                    )
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                        removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                    ))
                    
                    if settingsManager.settings.dailyStudyReminders
                    {
                        Divider()
                            .overlay(AppColors.dividerColor)
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                                removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                            ))
                        
                        HStack(spacing: 12)
                        {
                            Image(systemName: "clock.fill")
                                .foregroundStyle(AppColors.textOpacity90)
                                .frame(width: 16)
                            
                            VStack(alignment: .leading, spacing: 2)
                            {
                                Text("Reminder Time")
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(AppColors.primaryText)
                                
                                Text("When to receive daily study reminders")
                                    .font(.subheadline)
                                    .foregroundStyle(AppColors.textOpacity70)
                            }
                            
                            Spacer()
                            
                            DatePicker("", selection: SwiftUI.Binding(
                                get: { settingsManager.settings.reminderTime },
                                set: { settingsManager.settings.reminderTime = $0; _ = settingsManager.saveSettings() }
                            ), displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.field)
                        }
                        .frame(minHeight: 44)
                        .padding(.vertical, 8)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                            removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                        ))
                    }
                    
                    Divider()
                        .overlay(AppColors.dividerColor)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                            removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                        ))
                    
                    notificationToggleRow(
                        title: "Weekend Reminders",
                        subtitle: "Include weekends in study reminders",
                        isOn: SwiftUI.Binding(
                            get: { settingsManager.settings.weekendReminders },
                            set: { settingsManager.settings.weekendReminders = $0; _ = settingsManager.saveSettings() }
                        ),
                        icon: "calendar"
                    )
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                        removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                    ))
                    
                }
            }
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .shadow(color: AppColors.textShadowColor, radius: 12, x: 0, y: 6)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.3), value: settingsManager.settings.notificationsEnabled)
    }
    
    // MARK: - Sound Effects Section
    
    private var soundEffectsSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            sectionHeader(title: "Sound Effects", icon: "speaker.wave.2")
            
            VStack(spacing: 12)
            {
                notificationToggleRow(
                    title: "Enable Sound Effects",
                    subtitle: "Play sounds for app interactions and game events",
                    isOn: SwiftUI.Binding(
                        get: { settingsManager.settings.soundEffectsEnabled },
                        set: { settingsManager.settings.soundEffectsEnabled = $0; _ = settingsManager.saveSettings() }
                    ),
                    icon: "speaker.wave.2"
                )
                
                if settingsManager.settings.soundEffectsEnabled
                {
                    notificationToggleRow(
                        title: "System Sounds",
                        subtitle: "Play sounds for moving items, copying, pasting, etc.",
                        isOn: SwiftUI.Binding(
                            get: { settingsManager.settings.systemSoundsEnabled },
                            set: { settingsManager.settings.systemSoundsEnabled = $0; _ = settingsManager.saveSettings() }
                        ),
                        icon: "gear"
                    )
                    
                    Divider()
                        .overlay(AppColors.dividerColor)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                            removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                        ))
                    
                    VStack(spacing: 4)
                    {
                        Text("Game Mode Sounds")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.primaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, 4)
                        
                        ForEach(SoundGameMode.allCases, id: \.self) { gameMode in
                            gameModeSoundToggleRow(gameMode: gameMode)
                        }
                    }
                    .padding(.vertical, 4)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                        removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                    ))
                }
            }
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .shadow(color: AppColors.textShadowColor, radius: 12, x: 0, y: 6)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.3), value: settingsManager.settings.soundEffectsEnabled)
    }
    
    // MARK: - Account Actions Section
    
    private var accountActionsSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            sectionHeader(title: "Account Actions", icon: "person.crop.circle.badge.exclamationmark")
            
            VStack(spacing: 12)
            {
                Button(action: { showingLogoutAlert = true })
                {
                    HStack(spacing: 12)
                    {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .foregroundStyle(AppColors.textOpacity90)
                            .frame(width: 16)
                        
                        VStack(alignment: .leading, spacing: 2)
                        {
                            Text("Log Out")
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.primaryText)
                            
                            Text("Sign out of your account")
                                .font(.subheadline)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                    .frame(minHeight: 44)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                
                Divider()
                    .overlay(AppColors.dividerColor)
                
                Button(action: { showingDeleteAccountSheet = true })
                {
                    HStack(spacing: 12)
                    {
                        Image(systemName: "trash")
                            .foregroundStyle(AppColors.errorColor)
                            .frame(width: 16)
                        
                        VStack(alignment: .leading, spacing: 2)
                        {
                            Text("Delete Account")
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.errorColor)
                            
                            Text("Permanently delete your account and all data")
                                .font(.subheadline)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                    .frame(minHeight: 44)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                
            }
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .shadow(color: AppColors.textShadowColor, radius: 12, x: 0, y: 6)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Helper Views
    
    private func sectionHeader(title: String, icon: String) -> some SwiftUI.View
    {
        HStack(spacing: 8)
        {
            Image(systemName: icon)
                .foregroundStyle(AppColors.textOpacity90)
                .font(.system(size: 14, weight: .semibold))
            
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
        }
    }
    
    private func accountInfoRow(title: String, value: String, icon: String, action: @escaping () -> Void) -> some SwiftUI.View
    {
        Button(action: action)
        {
            HStack(spacing: 12)
            {
                Image(systemName: icon)
                    .foregroundStyle(AppColors.textOpacity90)
                    .frame(width: 16)
                
                VStack(alignment: .leading, spacing: 2)
                {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Text(value)
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textOpacity70)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity60)
            }
            .frame(minHeight: 44)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
    }
    
    private func notificationToggleRow(title: String, subtitle: String, isOn: SwiftUI.Binding<Bool>, icon: String) -> some SwiftUI.View
    {
        HStack(spacing: 12)
        {
            Image(systemName: icon)
                .foregroundStyle(AppColors.textOpacity90)
                .frame(width: 16)
            
            VStack(alignment: .leading, spacing: 2)
            {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(AppColors.primaryText)
                
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity70)
            }
            
            Spacer()
            
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .tint(AppColors.accentColor)
        }
        .frame(minHeight: 44)
        .padding(.vertical, 8)
    }
    
    private func gameModeSoundToggleRow(gameMode: SoundGameMode) -> some SwiftUI.View
    {
        HStack(spacing: 12)
        {
            Image(systemName: gameMode.icon)
                .foregroundStyle(AppColors.textOpacity90)
                .frame(width: 16)
            
            Text(gameMode.displayName)
                .font(.body.weight(.medium))
                .foregroundStyle(AppColors.primaryText)
            
            Spacer()
            
            Toggle("", isOn: bindingForGameMode(gameMode))
                .toggleStyle(.switch)
                .tint(AppColors.accentColor)
        }
        .padding(.vertical, 4)
    }
    
    private func bindingForGameMode(_ gameMode: SoundGameMode) -> SwiftUI.Binding<Bool> {
        switch gameMode {
        case .quiz:
            return SwiftUI.Binding(
                get: { settingsManager.settings.quizSoundsEnabled },
                set: { settingsManager.settings.quizSoundsEnabled = $0; _ = settingsManager.saveSettings() }
            )
        case .blocks:
            return SwiftUI.Binding(
                get: { settingsManager.settings.blocksSoundsEnabled },
                set: { settingsManager.settings.blocksSoundsEnabled = $0; _ = settingsManager.saveSettings() }
            )
        case .ticTacToe:
            return SwiftUI.Binding(
                get: { settingsManager.settings.ticTacToeSoundsEnabled },
                set: { settingsManager.settings.ticTacToeSoundsEnabled = $0; _ = settingsManager.saveSettings() }
            )
        case .memoryLadder:
            return SwiftUI.Binding(
                get: { settingsManager.settings.memoryLadderSoundsEnabled },
                set: { settingsManager.settings.memoryLadderSoundsEnabled = $0; _ = settingsManager.saveSettings() }
            )
        case .flashcardReview:
            return SwiftUI.Binding(
                get: { settingsManager.settings.flashcardReviewSoundsEnabled },
                set: { settingsManager.settings.flashcardReviewSoundsEnabled = $0; _ = settingsManager.saveSettings() }
            )
        }
    }
    
    // MARK: - Notification Management
    
    private func updateNotifications()
    {
        guard let username = UserSession.currentUsername,
              let userId = getUserId(for: username)
        else { return }
        
        NotificationScheduler.shared.updateScheduledNotifications(
            settings: settingsManager.settings,
            userId: userId
        )
    }
    
    private func getUserId(for username: String) -> Int?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return nil
        }
        
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else { return nil }
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
        var userId: Int?
        if let row = (try? db.prepare("SELECT id FROM users WHERE username=? LIMIT 1;", [username]))?.makeIterator().next()
        {
            if let id = row[0] as? Int64
            {
                userId = Int(id)
            }
            else if let id = row[0] as? Int
            {
                userId = id
            }
        }
        
        return userId
    }
    
    // profile picture management
    
    // load profile picture from user's folder
    private func loadProfileImage()
    {
        // load from the stored path in settings
        if let _path = settingsManager.settings.profilePicPath,
           FileOperations.fileExists(at: URL(fileURLWithPath: _path)),
           let _image = NSImage(contentsOf: URL(fileURLWithPath: _path))
        {
            DispatchQueue.main.async
            {
                self.profileImage = _image
            }
        }
    }
    
    // save profile picture path to settings (image is already saved via ImagePickerView)
    private func saveProfileImage()
    {
        // the image path is already saved in settings by ImagePickerView
        // this function is called when profileImage changes, but we don't need to do anything
        // since the path is already stored. however, we should ensure settings are saved.
        _ = settingsManager.saveSettings()
    }
    
}

// binding extension

extension SwiftUI.Binding
{
    func onChange(_ handler: @escaping (Value, Value) -> Void) -> SwiftUI.Binding<Value>
    {
        SwiftUI.Binding(
            get: { self.wrappedValue },
            set:
            { _newValue in
                let _oldValue = self.wrappedValue
                self.wrappedValue = _newValue
                handler(_oldValue, _newValue)
            }
        )
    }
}

// supporting views

struct ImagePickerView: SwiftUI.View
{
    @SwiftUI.Binding var selectedImage: NSImage?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var settingsManager = UserSettingsManager.shared
    
    var body: some SwiftUI.View
    {
        VStack(spacing: 20)
        {
            Text("Select Profile Picture")
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
            
            Text("Choose an image from your computer")
                .font(.subheadline)
                .foregroundStyle(AppColors.textOpacity75)
            
            Button("Choose File...")
            {
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.image]
                panel.allowsMultipleSelection = false
                panel.canChooseDirectories = false
                panel.canChooseFiles = true
                
                if panel.runModal() == .OK, let _url = panel.url
                {
                    // delete old profile picture if it exists
                    if let _oldPath = settingsManager.settings.profilePicPath,
                       MediaStore.isUnderAppMedia(_oldPath)
                    {
                        MediaStore.deleteFileIfExists(atPath: _oldPath)
                    }
                    
                    // stage the image copy first
                    if let _stagedPath = MediaStore.stageCopy(of: _url)
                    {
                        // commit to permanent storage
                        let _permanentPath = MediaStore.commitIfStaged(path: _stagedPath)
                        
                        // load the image from the permanent path
                        if let _image = NSImage(contentsOf: URL(fileURLWithPath: _permanentPath))
                        {
                            selectedImage = _image
                            
                            // save the path to settings
                            settingsManager.settings.profilePicPath = _permanentPath
                            _ = settingsManager.saveSettings()
                        }
                    }
                }
            }
            .buttonStyle(.borderedProminent)
            
            Button("Cancel")
            {
                dismiss()
            }
            .buttonStyle(.bordered)
        }
        .padding(40)
        .background(AppColors.background)
    }
}

struct PasswordChangeSheet: SwiftUI.View
{
    @SwiftUI.Binding var currentPassword: String
    @SwiftUI.Binding var newPassword: String
    @SwiftUI.Binding var confirmPassword: String
    @SwiftUI.Binding var currentScreen: AppScreen
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingError: Bool = false
    @State private var errorMessage: String = ""
    @State private var isChanging: Bool = false
    @State private var passwordValidation: PasswordValidationResult? = nil
    @State private var currentPasswordValid: Bool = false
    @State private var currentPasswordChecked: Bool = false
    @State private var showingLogoutWarning: Bool = false
    private let passwordValidator = PasswordValidator()
    
    var body: some SwiftUI.View
    {
        ZStack
        {
            VStack(spacing: 0)
            {
                // Header section
                VStack(spacing: 16)
                {
                    // Icon and title
                    VStack(spacing: 8)
                    {
                        Image(systemName: "key.fill")
                            .font(.system(size: 32, weight: .medium))
                            .foregroundStyle(AppColors.tertiaryText)
                        
                        Text("Change Password")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                    }
                    
                    // Description
                    Text("Enter your current password and choose a new one")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppColors.tertiaryText)
                }
                .padding(.top, 24)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                
                // Content section
                VStack(spacing: 20)
                {
                    // Password input fields
                    VStack(spacing: 12)
                    {
                        // Current password field
                        VStack(spacing: 8)
                        {
                            SecureField("Current Password", text: $currentPassword)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                        .fill(AppColors.inputBackground)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                                .stroke(currentPasswordBorderColor, lineWidth: 1.5)
                                                .animation(.easeInOut(duration: 0.25), value: currentPasswordBorderColor)
                                        )
                                )
                                .disabled(isChanging)
                                .onChange(of: currentPassword) { _, _ in
                                    _checkCurrentPassword()
                                }
                        }
                        
                        // New password field
                        VStack(spacing: 8)
                        {
                            SecureField("New Password", text: $newPassword)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                        .fill(AppColors.inputBackground)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                                .stroke(newPasswordBorderColor, lineWidth: 1.5)
                                                .animation(.easeInOut(duration: 0.25), value: newPasswordBorderColor)
                                        )
                                )
                                .disabled(isChanging)
                                .onChange(of: newPassword) { _, _ in
                                    _updatePasswordValidation()
                                }
                            
                            // Password validation display
                            if let _result = passwordValidation,
                               !newPassword.isEmpty
                            {
                                VStack(alignment: .leading, spacing: 8)
                                {
                                    // Password strength indicator
                                    HStack(spacing: 8)
                                    {
                                        Text("Password Strength")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(AppColors.tertiaryText)
                                        
                                        Spacer()
                                        
                                        Text("\(_result.score)/\(_result.maxScore)")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(newPasswordBorderColor)
                                    }
                                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                                    
                                    // Progress bar
                                    GeometryReader { _geometry in
                                        ZStack(alignment: .leading)
                                        {
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                .fill(AppColors.borderColor)
                                                .frame(height: 6)
                                            
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                .fill(newPasswordBorderColor)
                                                .frame(
                                                    width: _geometry.size.width * (Double(_result.score) / Double(_result.maxScore)),
                                                    height: 6
                                                )
                                                .animation(.easeInOut(duration: 0.3), value: _result.score)
                                        }
                                    }
                                    .frame(height: 6)
                                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                                    
                                    // Validation messages
                                    if !_result.passed
                                    {
                                        VStack(alignment: .leading, spacing: 4)
                                        {
                                            ForEach(Array(_result.failedMessages.enumerated()), id: \.offset)
                                            { _index, _msg in
                                                HStack(alignment: .top, spacing: 6)
                                                {
                                                    Image(systemName: "exclamationmark.circle")
                                                        .foregroundStyle(AppColors.statusYellow)
                                                    
                                                    Text(_msg)
                                                        .font(.caption)
                                                        .foregroundStyle(AppColors.textOpacity90)
                                                }
                                                .transition(.opacity.combined(with: .move(edge: .top)))
                                                .animation(
                                                    .easeInOut(duration: 0.3)
                                                    .delay(Double(_index) * 0.1),
                                                    value: _result.failedMessages.count
                                                )
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, 4)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                                .animation(.easeInOut(duration: 0.4), value: passwordIssuesCount)
                            }
                        }
                        
                        // Confirm password field
                        VStack(spacing: 8)
                        {
                            SecureField("Confirm New Password", text: $confirmPassword)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                        .fill(AppColors.inputBackground)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                                .stroke(confirmPasswordBorderColor, lineWidth: 1.5)
                                                .animation(.easeInOut(duration: 0.25), value: confirmPasswordBorderColor)
                                        )
                                )
                                .disabled(isChanging)
                        }
                    }
                    
                    // Error message
                    if showingError
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.errorColor)
                            
                            Text(errorMessage)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppColors.errorColor)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                    
                    Spacer()
                    
                    // Action buttons - positioned at bottom trailing corner (macOS HIG requirement)
                    HStack(spacing: 12)
                    {
                        // Cancel button
                        Button(action: {
                            dismiss()
                        })
                        {
                            Text("Cancel")
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(AppColors.cardBackgroundLight)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                .stroke(AppColors.borderColor, lineWidth: 1)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(isChanging)
                        .keyboardShortcut(.escape)
                        
                        // Primary action button
                        Button(action: {
                            if _canChangePassword && !isChanging {
                                showingLogoutWarning = true
                            }
                        })
                        {
                            Text("Change")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                        .fill(
                                            (!_canChangePassword || isChanging) ?
                                            AppColors.accentColor.opacity(0.5) :
                                            AppColors.accentColor
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!_canChangePassword || isChanging)
                        .keyboardShortcut(.return)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 420)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
        .alert("Confirm Password Change", isPresented: $showingLogoutWarning)
        {
            Button("Cancel", role: .cancel) { }
            Button("Change Password", role: .destructive)
            {
                _changePassword()
            }
        } message:
        {
            Text("Changing your password will log you out of your account. Are you sure you want to continue?")
        }
    }
    
    // MARK: - Helper Properties
    
    private var currentPasswordBorderColor: Color
    {
        if currentPassword.isEmpty
        {
            return AppColors.borderColor
        }
        
        if currentPasswordValid
        {
            return AppColors.statusGreen
        }
        
        if currentPasswordChecked
        {
            return AppColors.errorColor
        }
        
        return AppColors.borderColor
    }
    
    private var newPasswordBorderColor: Color
    {
        if newPassword.isEmpty
        {
            return AppColors.borderColor
        }
        
        if let _result = passwordValidation
        {
            let _ratio = Double(_result.score) / Double(_result.maxScore)
            
            if _result.passed
            {
                return AppColors.successColor
            }
            
            if _ratio >= 0.6
            {
                return AppColors.statusYellow
            }
            
            return AppColors.errorColor
        }
        
        return AppColors.borderColor
    }
    
    private var confirmPasswordBorderColor: Color
    {
        if confirmPassword.isEmpty
        {
            return AppColors.borderColor
        }
        
        if newPassword == confirmPassword && !newPassword.isEmpty
        {
            return AppColors.statusGreen
        }
        
        return AppColors.errorColor
    }
    
    private var primaryButtonBackgroundColor: Color
    {
        if isChanging
        {
            return AppColors.tertiaryText.opacity(0.3)
        }
        return AppColors.accentColor
    }
    
    private var passwordIssuesCount: Int
    {
        if let _result = passwordValidation,
           !newPassword.isEmpty
        {
            return _result.passed ? 0 : _result.failedMessages.count
        }
        return 0
    }
    
    private var _canChangePassword: Bool
    {
        return currentPasswordValid &&
               !newPassword.isEmpty &&
               !confirmPassword.isEmpty &&
               newPassword == confirmPassword &&
               (passwordValidation?.passed ?? false)
    }
    
    // MARK: - Password Validation Functions
    
    // checks if the current password is valid against the database
    private func _checkCurrentPassword()
    {
        guard !currentPassword.isEmpty else
        {
            currentPasswordValid = false
            currentPasswordChecked = false
            return
        }
        
        guard let _currentUsername = UserSession.currentUsername else
        {
            currentPasswordValid = false
            currentPasswordChecked = true
            return
        }
        
        if let _userData = DatabaseOperations.getUserByUsername(_currentUsername)
        {
            let _isValid = PasswordHash.verify(
                password: currentPassword,
                stored: _userData.passwordHash
            )
            currentPasswordValid = _isValid
            currentPasswordChecked = true
        }
        else
        {
            currentPasswordValid = false
            currentPasswordChecked = true
        }
    }
    
    // updates password validation result for the new password
    private func _updatePasswordValidation()
    {
        passwordValidation = passwordValidator.validate(password: newPassword)
    }
    
    // MARK: - Password Change Logic
    
    // validates passwords and shows confirmation popup if valid
    private func _validateAndChangePassword()
    {
        // clear any previous errors
        showingError = false
        errorMessage = ""
        
        // validate current password is provided
        if currentPassword.isEmpty
        {
            showingError = true
            errorMessage = "Please enter your current password"
            return
        }
        
        // validate new password strength
        if let _validation = passwordValidation, !_validation.passed
        {
            let _bullets = _validation.failedMessages
                .map { "• \($0)" }
                .joined(separator: "\n")
            
            showingError = true
            errorMessage = "New password is not strong enough\n\n\(_bullets)"
            return
        }
        
        // validate passwords match
        if newPassword != confirmPassword
        {
            showingError = true
            errorMessage = "New passwords do not match"
            return
        }
        
        // validate new password is different from current
        if currentPassword == newPassword
        {
            showingError = true
            errorMessage = "New password must be different from current password"
            return
        }
        
        // if validation passes, show confirmation popup
        showingLogoutWarning = true
    }
    
    // changes the password in the database
    private func _changePassword()
    {
        guard let _currentUsername = UserSession.currentUsername else
        {
            showingError = true
            errorMessage = "No current user found"
            return
        }
        
        isChanging = true
        
        // verify current password first
        if let _userData = DatabaseOperations.getUserByUsername(_currentUsername)
        {
            let _isCurrentPasswordValid = PasswordHash.verify(
                password: currentPassword,
                stored: _userData.passwordHash
            )
            
            if !_isCurrentPasswordValid
            {
                isChanging = false
                showingError = true
                errorMessage = "Current password is incorrect"
                return
            }
        }
        else
        {
            isChanging = false
            showingError = true
            errorMessage = "User not found in database"
            return
        }
        
        // hash the new password
        let _newPasswordHash = PasswordHash.hash(password: newPassword)
        
        // update password in database
        let _updateResult = DatabaseOperations.updateUserPassword(
            username: _currentUsername,
            newPasswordHash: _newPasswordHash
        )
        
        isChanging = false
        
        if _updateResult.success
        {
            // play success sound
            Sound.success()
            // clear fields and dismiss
            currentPassword = ""
            newPassword = ""
            confirmPassword = ""
            dismiss()
            // logout user after successful password change
            UserSession.setCurrentUsername(nil)
            LoginPersistenceManager.shared.clearLoginState()
            // navigate to welcome screen
            withAnimation(.easeInOut(duration: 0.3)) {
                currentScreen = .welcome
            }
        }
        else
        {
            showingError = true
            errorMessage = _updateResult.error ?? "Failed to update password"
        }
    }
}

struct UsernameChangeSheet: SwiftUI.View
{
    @SwiftUI.Binding var username: String
    @SwiftUI.Binding var currentScreen: AppScreen
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var newUsername: String = ""
    @State private var showingError: Bool = false
    @State private var errorMessage: String = ""
    @State private var isChanging: Bool = false
    @State private var showingLogoutWarning: Bool = false
    @State private var usernameValidation: UsernameValidationResult? = nil
    
    var body: some SwiftUI.View
    {
        ZStack
        {
            VStack(spacing: 0)
            {
                // Header section
                VStack(spacing: 16)
                {
                    // Icon and title
                    VStack(spacing: 8)
                    {
                        Image(systemName: "person.crop.circle.badge.checkmark")
                            .font(.system(size: 32, weight: .medium))
                            .foregroundStyle(AppColors.tertiaryText)
                        
                        Text("Change Username")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                    }
                    
                    // Description
                    Text("Enter your new username below")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppColors.tertiaryText)
                }
                .padding(.top, 24)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                
                // Content section
                VStack(spacing: 20)
                {
                    // Username input field
                    VStack(spacing: 8)
                    {
                        TextField("Enter new username", text: $newUsername)
                            .textFieldStyle(.plain)
                            .font(.body)
                            .foregroundStyle(AppColors.primaryText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(
                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                    .fill(AppColors.inputBackground)
                                    .overlay(
                                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                            .stroke(usernameBorderColor, lineWidth: 1.5)
                                            .animation(.easeInOut(duration: 0.25), value: usernameBorderColor)
                                    )
                            )
                            .disabled(isChanging)
                            .onChange(of: newUsername) { _, _ in
                                _updateUsernameValidation()
                            }
                            .onSubmit {
                                if !newUsername.isEmpty && !isChanging {
                                    _validateAndChangeUsername()
                                }
                            }
                        
                        // Username validation display
                        if let _result = usernameValidation,
                           !newUsername.isEmpty
                        {
                            VStack(alignment: .leading, spacing: 8)
                            {
                                // Username status indicator
                                HStack(spacing: 8)
                                {
                                    Text("Username Status")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(AppColors.tertiaryText)
                                    
                                    Spacer()
                                    
                                    Text(_result.isValid ? "Valid" : "Invalid")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(usernameBorderColor)
                                }
                                .transition(.opacity.combined(with: .scale(scale: 0.95)))
                                
                                // Progress bar
                                GeometryReader { _geometry in
                                    ZStack(alignment: .leading)
                                    {
                                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                            .fill(AppColors.borderColor)
                                            .frame(height: 6)
                                        
                                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                            .fill(usernameBorderColor)
                                            .frame(
                                                width: _geometry.size.width * (_result.isValid ? 1.0 : 0.0),
                                                height: 6
                                            )
                                            .animation(.easeInOut(duration: 0.3), value: _result.isValid)
                                    }
                                }
                                .frame(height: 6)
                                .transition(.opacity.combined(with: .scale(scale: 0.95)))
                                
                                // Validation messages
                                if !_result.isValid
                                {
                                    VStack(alignment: .leading, spacing: 4)
                                    {
                                        if let _errorMessage = _result.errorMessage
                                        {
                                            HStack(alignment: .top, spacing: 6)
                                            {
                                                Image(systemName: "exclamationmark.circle")
                                                    .foregroundStyle(AppColors.statusYellow)
                                                
                                                Text(_errorMessage)
                                                    .font(.caption)
                                                    .foregroundStyle(AppColors.textOpacity90)
                                            }
                                            .transition(.opacity.combined(with: .move(edge: .top)))
                                            .animation(.easeInOut(duration: 0.3), value: _result.errorMessage)
                                        }
                                    }
                                }
                                else
                                {
                                    HStack(alignment: .top, spacing: 6)
                                    {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(AppColors.successColor)
                                        
                                        Text("Username is available")
                                            .font(.caption)
                                            .foregroundStyle(AppColors.successColor)
                                    }
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                                    .animation(.easeInOut(duration: 0.3), value: _result.isValid)
                                }
                            }
                            .padding(.horizontal, 4)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                            .animation(.easeInOut(duration: 0.4), value: usernameValidation)
                        }
                    }
                    
                    // Error message
                    if showingError
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.errorColor)
                            
                            Text(errorMessage)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppColors.errorColor)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                    
                    // Action buttons - macOS native style
                    HStack(spacing: 12)
                    {
                        // Cancel button
                        Button(action: {
                            dismiss()
                        })
                        {
                            Text("Cancel")
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.primaryText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(AppColors.cardBackgroundLight)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                .stroke(AppColors.borderColor, lineWidth: 1)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(isChanging)
                        .keyboardShortcut(.escape)
                        
                        // Primary action button
                        Button(action: {
                            if _canChangeUsername && !isChanging {
                                _validateAndChangeUsername()
                            }
                        })
                        {
                            Text("Change")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                        .fill(
                                            (!_canChangeUsername || isChanging) ?
                                            AppColors.accentColor.opacity(0.5) :
                                            AppColors.accentColor
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!_canChangeUsername || isChanging)
                        .keyboardShortcut(.return)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 420)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
        .onAppear
        {
            newUsername = ""
        }
        .alert("Confirm Username Change", isPresented: $showingLogoutWarning)
        {
            Button("Cancel", role: .cancel) { }
            Button("Change Username", role: .destructive)
            {
                changeUsername()
            }
        } message:
        {
            Text("Changing your username will log you out of your account. Are you sure you want to continue?")
        }
    }
    
    // MARK: - Helper Properties
    
    private var usernameBorderColor: Color
    {
        if newUsername.isEmpty
        {
            return AppColors.borderColor
        }
        
        if let _result = usernameValidation
        {
            if _result.isValid
            {
                return AppColors.statusGreen
            }
            else
            {
                return AppColors.errorColor
            }
        }
        
        return AppColors.borderColor
    }
    
    private var primaryButtonBackgroundColor: Color
    {
        if isChanging
        {
            return AppColors.tertiaryText.opacity(0.3)
        }
        return AppColors.accentColor
    }
    
    private var _canChangeUsername: Bool
    {
        return !newUsername.isEmpty &&
               (usernameValidation?.isValid ?? false)
    }
    
    // updates username validation result for the new username
    private func _updateUsernameValidation()
    {
        usernameValidation = UsernameValidationResult(username: newUsername)
    }
    
    // validates username and shows confirmation popup if valid
    private func _validateAndChangeUsername()
    {
        // clear any previous errors
        showingError = false
        errorMessage = ""
        
        // validate username using the validation result
        if let _result = usernameValidation, !_result.isValid
        {
            if let _errorMessage = _result.errorMessage
            {
                showingError = true
                errorMessage = _errorMessage
            }
            return
        }
        
        // if validation passes, show confirmation popup
        showingLogoutWarning = true
    }
    
    private func changeUsername() {
        guard let currentUsername = UserSession.currentUsername else {
            errorMessage = "No current user found"
            showingError = true
            return
        }
        
        isChanging = true
        showingError = false
        
        UsernameChangeManager.changeUsernameAndLogout(
            from: currentUsername,
            to: newUsername,
            currentScreen: $currentScreen,
            onError: { error in
                errorMessage = error
                showingError = true
                isChanging = false
            }
        )
    }
}

