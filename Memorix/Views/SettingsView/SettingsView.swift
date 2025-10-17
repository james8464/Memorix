import SwiftUI
import AppKit

struct SettingsView: View
{
    @Binding var currentScreen: AppScreen
    @State private var username: String = UserSession.currentUsername ?? ""
    @State private var currentPassword: String = ""
    @State private var newPassword: String = ""
    @State private var confirmPassword: String = ""
    @State private var profileImage: NSImage? = nil
    @State private var notificationsEnabled: Bool = true
    @State private var pushNotifications: Bool = false
    @State private var streakReminders: Bool = true
    @State private var dailyStudyReminders: Bool = true
    @State private var maxNotificationsPerDay: Double = 5.0
    @State private var isEditingNotifications = false
    @State private var reminderTime: Date = Calendar.current.date(from: DateComponents(hour: 20, minute: 0)) ?? Date()
    @State private var weekendReminders: Bool = false
    @State private var themeSelection: ThemeOption = .system
    @State private var homeContentDisplay: HomeContentOption = .recent
    @State private var showingImagePicker: Bool = false
    @State private var showingDeleteAccountAlert: Bool = false
    @State private var showingLogoutAlert: Bool = false
    @State private var showingPasswordChangeSheet: Bool = false
    @State private var showingUsernameChangeSheet: Bool = false
    @State private var soundEffectsEnabled: Bool = SoundSettings.soundEffectsEnabled
    @State private var quizSoundsEnabled: Bool = SoundSettings.quizSoundsEnabled
    @State private var blocksSoundsEnabled: Bool = SoundSettings.blocksSoundsEnabled
    @State private var ticTacToeSoundsEnabled: Bool = SoundSettings.ticTacToeSoundsEnabled
    @State private var memoryMazeSoundsEnabled: Bool = SoundSettings.memoryMazeSoundsEnabled
    @State private var flashcardReviewSoundsEnabled: Bool = SoundSettings.flashcardReviewSoundsEnabled
    
    enum ThemeOption: String, CaseIterable {
        case light = "Light"
        case dark = "Dark"
        case system = "System"
        
        var icon: String {
            switch self {
            case .light: return "sun.max"
            case .dark: return "moon"
            case .system: return "gear"
            }
        }
    }
    
    enum HomeContentOption: String, CaseIterable {
        case recent = "Recent"
        case recommended = "Recommended"
        case oldest = "Oldest"
        
        var icon: String {
            switch self {
            case .recent: return "clock"
            case .recommended: return "star"
            case .oldest: return "calendar"
            }
        }
    }
    
    var body: some View
    {
        ScrollView
        {
            VStack(spacing: 24)
            {
                // Header with profile picture and username
                profileHeader
                
                // Account Information Section
                accountInformationSection
                
                // Appearance Section
                appearanceSection
                
                // Content Preferences Section
                contentPreferencesSection
                
                // Notifications Section
                notificationsSection
                
                // Sound Effects Section
                soundEffectsSection
                
                // Account Actions Section
                accountActionsSection
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(AppColors.background)
        .sheet(isPresented: $showingImagePicker) {
            ImagePickerView(selectedImage: $profileImage)
        }
        .sheet(isPresented: $showingPasswordChangeSheet) {
            PasswordChangeSheet(
                currentPassword: $currentPassword,
                newPassword: $newPassword,
                confirmPassword: $confirmPassword
            )
        }
        .sheet(isPresented: $showingUsernameChangeSheet) {
            UsernameChangeSheet(username: $username, currentScreen: $currentScreen)
        }
        .alert("Delete Account", isPresented: $showingDeleteAccountAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                // TODO: Implement account deletion
            }
        } message: {
            Text("This action cannot be undone. All your data will be permanently deleted.")
        }
        .alert("Log Out", isPresented: $showingLogoutAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Log Out", role: .destructive) {
                // Clear user session and return to welcome screen
                UserSession.setCurrentUsername(nil)
                withAnimation(.easeInOut(duration: 0.3)) {
                    currentScreen = .welcome
                }
            }
        } message: {
            Text("Are you sure you want to log out?")
        }
    }
    
    // MARK: - Profile Header
    
    private var profileHeader: some View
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
            
            VStack(spacing: 4)
            {
                Text(username.isEmpty ? "Guest User" : username)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Tap to change profile picture")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity70)
            }
        }
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Account Information Section
    
    private var accountInformationSection: some View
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
                            .frame(width: 20)
                        
                        VStack(alignment: .leading, spacing: 2)
                        {
                            Text("Change Password")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(AppColors.primaryText)
                            
                            Text("Update your account password")
                                .font(.caption)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Appearance Section
    
    private var appearanceSection: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            sectionHeader(title: "Appearance", icon: "paintbrush")
            
            VStack(spacing: 16)
            {
                HStack(spacing: 12)
                {
                    Image(systemName: "paintpalette")
                        .foregroundStyle(AppColors.textOpacity90)
                        .frame(width: 20)
                    
                    Text("Theme")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Spacer()
                }
                .padding(.vertical, 8)
                
                // Theme selection buttons
                HStack(spacing: 12)
                {
                    ForEach(ThemeOption.allCases, id: \.self) { option in
                        themeButton(option: option)
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Content Preferences Section
    
    private var contentPreferencesSection: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            sectionHeader(title: "Content Preferences", icon: "rectangle.grid.2x2")
            
            VStack(spacing: 16)
            {
                HStack(spacing: 12)
                {
                    Image(systemName: "house")
                        .foregroundStyle(AppColors.textOpacity90)
                        .frame(width: 20)
                    
                    Text("Home Content Display")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Spacer()
                }
                .padding(.vertical, 8)
                
                // Home content selection buttons
                HStack(spacing: 12)
                {
                    ForEach(HomeContentOption.allCases, id: \.self) { option in
                        homeContentButton(option: option)
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Notifications Section
    
    private var notificationsSection: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            sectionHeader(title: "Notifications", icon: "bell")
            
            VStack(spacing: 12)
            {
                notificationToggleRow(
                    title: "Enable Notifications",
                    subtitle: "Receive notifications about your study progress",
                    isOn: $notificationsEnabled,
                    icon: "bell"
                )
                
                if notificationsEnabled
                {
                    Divider()
                        .overlay(AppColors.dividerColor)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                            removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                        ))
                    
                    notificationToggleRow(
                        title: "Push Notifications",
                        subtitle: "Receive push notifications on your device",
                        isOn: $pushNotifications,
                        icon: "iphone"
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
                        title: "Streak Reminders",
                        subtitle: "Get reminded to maintain your study streak",
                        isOn: $streakReminders,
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
                        isOn: $dailyStudyReminders,
                        icon: "clock"
                    )
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                        removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                    ))
                    
                    if dailyStudyReminders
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
                                .frame(width: 20)
                            
                            VStack(alignment: .leading, spacing: 2)
                            {
                                Text("Reminder Time")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(AppColors.primaryText)
                                
                                Text("When to receive daily study reminders")
                                    .font(.caption)
                                    .foregroundStyle(AppColors.textOpacity70)
                            }
                            
                            Spacer()
                            
                            DatePicker("", selection: $reminderTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.compact)
                        }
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
                        isOn: $weekendReminders,
                        icon: "calendar"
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
                    
                    VStack(spacing: 12)
                    {
                        HStack(spacing: 12)
                        {
                            Image(systemName: "number")
                                .foregroundStyle(AppColors.textOpacity90)
                                .frame(width: 20)
                            
                            VStack(alignment: .leading, spacing: 2)
                            {
                                Text("Max Notifications Per Day")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(AppColors.primaryText)
                                
                                Text("Limit daily notification frequency")
                                    .font(.caption)
                                    .foregroundStyle(AppColors.textOpacity70)
                            }
                            
                            Spacer()
                            
                            Text("\(Int(maxNotificationsPerDay))")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(isEditingNotifications ? AppColors.accentColor : AppColors.primaryText)
                                .animation(.easeInOut(duration: 0.2), value: isEditingNotifications)
                        }
                        
                        HStack(spacing: 16)
                        {
                            Slider(
                                value: $maxNotificationsPerDay,
                                in: 1...10,
                                step: 1,
                                onEditingChanged: { editing in
                                    isEditingNotifications = editing
                                }
                            )
                            .tint(AppColors.accentColor)
                            
                            Text("10")
                                .font(.caption)
                                .foregroundStyle(AppColors.textOpacity70)
                                .frame(width: 20, alignment: .trailing)
                        }
                    }
                    .padding(.vertical, 8)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                        removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                    ))
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.3), value: notificationsEnabled)
    }
    
    // MARK: - Sound Effects Section
    
    private var soundEffectsSection: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            sectionHeader(title: "Sound Effects", icon: "speaker.wave.2")
            
            VStack(spacing: 12)
            {
                notificationToggleRow(
                    title: "Enable Sound Effects",
                    subtitle: "Play sounds for app interactions and game events",
                    isOn: $soundEffectsEnabled,
                    icon: "speaker.wave.2"
                )
                .onChange(of: soundEffectsEnabled) { _, newValue in
                    SoundSettings.soundEffectsEnabled = newValue
                }
                
                if soundEffectsEnabled
                {
                    Divider()
                        .overlay(AppColors.dividerColor)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                            removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                        ))
                    
                    VStack(spacing: 8)
                    {
                        Text("Game Mode Sounds")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.primaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        
                        ForEach(SoundGameMode.allCases, id: \.self) { gameMode in
                            gameModeSoundToggleRow(gameMode: gameMode)
                        }
                    }
                    .padding(.vertical, 8)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeOut(duration: 0.2).delay(0.1)),
                        removal: .opacity.combined(with: .scale(scale: 0.95)).animation(.easeIn(duration: 0.15))
                    ))
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.3), value: soundEffectsEnabled)
    }
    
    // MARK: - Account Actions Section
    
    private var accountActionsSection: some View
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
                            .frame(width: 20)
                        
                        VStack(alignment: .leading, spacing: 2)
                        {
                            Text("Log Out")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(AppColors.primaryText)
                            
                            Text("Sign out of your account")
                                .font(.caption)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                
                Divider()
                    .overlay(AppColors.dividerColor)
                
                Button(action: { showingDeleteAccountAlert = true })
                {
                    HStack(spacing: 12)
                    {
                        Image(systemName: "trash")
                            .foregroundStyle(AppColors.errorColor)
                            .frame(width: 20)
                        
                        VStack(alignment: .leading, spacing: 2)
                        {
                            Text("Delete Account")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(AppColors.errorColor)
                            
                            Text("Permanently delete your account and all data")
                                .font(.caption)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Helper Views
    
    private func sectionHeader(title: String, icon: String) -> some View
    {
        HStack(spacing: 10)
        {
            Image(systemName: icon)
                .foregroundStyle(AppColors.textOpacity90)
                .font(.system(size: 16, weight: .medium))
            
            Text(title)
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
        }
    }
    
    private func accountInfoRow(title: String, value: String, icon: String, action: @escaping () -> Void) -> some View
    {
        Button(action: action)
        {
            HStack(spacing: 12)
            {
                Image(systemName: icon)
                    .foregroundStyle(AppColors.textOpacity90)
                    .frame(width: 20)
                
                VStack(alignment: .leading, spacing: 2)
                {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Text(value)
                        .font(.caption)
                        .foregroundStyle(AppColors.textOpacity70)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity60)
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
    }
    
    private func notificationToggleRow(title: String, subtitle: String, isOn: Binding<Bool>, icon: String) -> some View
    {
        HStack(spacing: 12)
        {
            Image(systemName: icon)
                .foregroundStyle(AppColors.textOpacity90)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2)
            {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppColors.primaryText)
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity70)
            }
            
            Spacer()
            
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .tint(Color.accentColor)
        }
        .padding(.vertical, 8)
    }
    
    private func themeButton(option: ThemeOption) -> some View
    {
        Button(action: { themeSelection = option })
        {
            HStack(spacing: 8)
            {
                Image(systemName: option.icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(themeSelection == option ? AppColors.primaryText : AppColors.textOpacity75)
                
                Text(option.rawValue)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(themeSelection == option ? AppColors.primaryText : AppColors.textOpacity75)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppColors.clear)
                    .glassEffect(
                        themeSelection == option ? .regular.interactive() : .regular,
                        in: .rect(cornerRadius: 12)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        themeSelection == option ? AppColors.selectionBorder : AppColors.borderColor,
                        lineWidth: themeSelection == option ? 1.5 : 1
                    )
            )
            .scaleEffect(themeSelection == option ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: themeSelection)
        }
        .buttonStyle(.plain)
    }
    
    private func homeContentButton(option: HomeContentOption) -> some View
    {
        Button(action: { homeContentDisplay = option })
        {
            HStack(spacing: 8)
            {
                Image(systemName: option.icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(homeContentDisplay == option ? AppColors.primaryText : AppColors.textOpacity75)
                
                Text(option.rawValue)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(homeContentDisplay == option ? AppColors.primaryText : AppColors.textOpacity75)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppColors.clear)
                    .glassEffect(
                        homeContentDisplay == option ? .regular.interactive() : .regular,
                        in: .rect(cornerRadius: 12)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        homeContentDisplay == option ? AppColors.selectionBorder : AppColors.borderColor,
                        lineWidth: homeContentDisplay == option ? 1.5 : 1
                    )
            )
            .scaleEffect(homeContentDisplay == option ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: homeContentDisplay)
        }
        .buttonStyle(.plain)
    }
    
    private func gameModeSoundToggleRow(gameMode: SoundGameMode) -> some View
    {
        HStack(spacing: 12)
        {
            Image(systemName: gameMode.icon)
                .foregroundStyle(AppColors.textOpacity90)
                .frame(width: 20)
            
            Text(gameMode.displayName)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppColors.primaryText)
            
            Spacer()
            
            Toggle("", isOn: bindingForGameMode(gameMode))
                .toggleStyle(.switch)
                .tint(Color.accentColor)
        }
        .padding(.vertical, 4)
    }
    
    private func bindingForGameMode(_ gameMode: SoundGameMode) -> Binding<Bool> {
        switch gameMode {
        case .quiz:
            return $quizSoundsEnabled.onChange { _, newValue in
                SoundSettings.quizSoundsEnabled = newValue
            }
        case .blocks:
            return $blocksSoundsEnabled.onChange { _, newValue in
                SoundSettings.blocksSoundsEnabled = newValue
            }
        case .ticTacToe:
            return $ticTacToeSoundsEnabled.onChange { _, newValue in
                SoundSettings.ticTacToeSoundsEnabled = newValue
            }
        case .memoryMaze:
            return $memoryMazeSoundsEnabled.onChange { _, newValue in
                SoundSettings.memoryMazeSoundsEnabled = newValue
            }
        case .flashcardReview:
            return $flashcardReviewSoundsEnabled.onChange { _, newValue in
                SoundSettings.flashcardReviewSoundsEnabled = newValue
            }
        }
    }
}

// MARK: - Binding Extension

extension Binding {
    func onChange(_ handler: @escaping (Value, Value) -> Void) -> Binding<Value> {
        Binding(
            get: { self.wrappedValue },
            set: { newValue in
                let oldValue = self.wrappedValue
                self.wrappedValue = newValue
                handler(oldValue, newValue)
            }
        )
    }
}

// MARK: - Supporting Views

struct ImagePickerView: View
{
    @Binding var selectedImage: NSImage?
    @Environment(\.dismiss) private var dismiss
    
    var body: some View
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
                
                if panel.runModal() == .OK, let url = panel.url
                {
                    selectedImage = NSImage(contentsOf: url)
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

struct PasswordChangeSheet: View
{
    @Binding var currentPassword: String
    @Binding var newPassword: String
    @Binding var confirmPassword: String
    @Environment(\.dismiss) private var dismiss
    @State private var showingError: Bool = false
    @State private var errorMessage: String = ""
    
    var body: some View
    {
        VStack(spacing: 20)
        {
            Text("Change Password")
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
            
            VStack(spacing: 16)
            {
                SecureField("Current Password", text: $currentPassword)
                    .textFieldStyle(.roundedBorder)
                
                SecureField("New Password", text: $newPassword)
                    .textFieldStyle(.roundedBorder)
                
                SecureField("Confirm New Password", text: $confirmPassword)
                    .textFieldStyle(.roundedBorder)
            }
            
            if showingError
            {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(AppColors.errorColor)
            }
            
            HStack(spacing: 12)
            {
                Button("Cancel")
                {
                    dismiss()
                }
                .buttonStyle(.bordered)
                
                Button("Change Password")
                {
                    // TODO: Implement password change validation and logic
                    if newPassword == confirmPassword
                    {
                        dismiss()
                    }
                    else
                    {
                        errorMessage = "Passwords do not match"
                        showingError = true
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(newPassword.isEmpty || confirmPassword.isEmpty)
            }
        }
        .padding(40)
        .background(AppColors.background)
    }
}

struct UsernameChangeSheet: View
{
    @Binding var username: String
    @Binding var currentScreen: AppScreen
    @Environment(\.dismiss) private var dismiss
    @State private var newUsername: String = ""
    @State private var showingError: Bool = false
    @State private var errorMessage: String = ""
    @State private var isChanging: Bool = false
    @State private var showingLogoutWarning: Bool = false
    
    var body: some View
    {
        VStack(spacing: 20)
        {
            Text("Change Username")
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
            
            VStack(spacing: 16)
            {
                TextField("New Username", text: $newUsername)
                    .textFieldStyle(.roundedBorder)
                
                Text("Username must be at least 3 characters long")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity70)
                
                Text("⚠️ Changing your username will log you out of your account")
                    .font(.caption)
                    .foregroundStyle(AppColors.statusOrange)
                    .padding(.top, 8)
            }
            
            if showingError
            {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(AppColors.errorColor)
            }
            
            HStack(spacing: 12)
            {
                Button("Cancel")
                {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .disabled(isChanging)
                
                Button("Change Username")
                {
                    showingLogoutWarning = true
                }
                .buttonStyle(.borderedProminent)
                .disabled(newUsername.isEmpty || isChanging)
            }
        }
        .padding(40)
        .background(AppColors.background)
        .onAppear
        {
            newUsername = username
        }
        .alert("Confirm Username Change", isPresented: $showingLogoutWarning) {
            Button("Cancel", role: .cancel) { }
            Button("Change Username", role: .destructive) {
                changeUsername()
            }
        } message: {
            Text("Changing your username will log you out of your account. You'll need to log back in with your new username. Are you sure you want to continue?")
        }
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

