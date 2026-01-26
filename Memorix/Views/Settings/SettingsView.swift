import SwiftUI
import AppKit

struct SettingsView: SwiftUI.View
{
    @Binding var currentScreen: AppScreen

    @StateObject private var vm = SettingsViewModel()
    @Environment(\.colorScheme) private var colorScheme

    var body: some SwiftUI.View
    {
        ZStack
        {
            AppColors.background.ignoresSafeArea()
            ScrollView
            {
                VStack(alignment: .leading, spacing: 20)
                {
                    header
                    profileSection
                    preferencesSection
                    soundsSection
                    accountSection
                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.never)
        }
        .alert("Error", isPresented: $vm.showError)
        {
            Button("OK", role: .cancel) {}
        }
        message:
        {
            Text(vm.errorMessage)
        }
        .sheet(isPresented: $vm.showDeleteAccountSheet)
        {
            DeleteAccountSheet(isPresented: $vm.showDeleteAccountSheet, currentScreen: $currentScreen)
            {
                vm.deleteAccount(currentScreen: $currentScreen)
            }
        }
        .sheet(isPresented: $vm.showChangeUsernameSheet)
        {
            ChangeUsernameSheet(isPresented: $vm.showChangeUsernameSheet, currentScreen: $currentScreen, currentUsername: vm.username)
            { newUsername in
                vm.changeUsername(to: newUsername, currentScreen: $currentScreen)
            }
        }
        .onAppear { vm.load() }
    }

    private func sectionCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View
    {
        content()
            .padding(16)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
    }

    private var header: some SwiftUI.View
    {
        HStack(alignment: .center)
        {
            Text("Settings").font(.largeTitle).fontWeight(.bold).foregroundStyle(AppColors.primaryText)
            Spacer()
        }
    }

    private var profileSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Profile")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)

            sectionCard
            {
                HStack(spacing: 16)
                {
                    Button
                    {
                        vm.changeProfileImage()
                    }
                    label:
                    {
                        ZStack
                        {
                            Circle()
                                .fill(Color.clear)
                                .glassEffect(.regular, in: .circle)
                                .overlay(Circle().stroke(AppColors.borderColor, lineWidth: 1))
                                .frame(width: 64, height: 64)

                            if let img = vm.profileImage
                            {
                                Image(nsImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 56, height: 56)
                                    .clipShape(Circle())
                            }
                            else
                            {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.system(size: 44))
                                    .foregroundStyle(AppColors.accentColor)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 6)
                    {
                        Text(vm.username.isEmpty ? "guest" : vm.username)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(AppColors.primaryText)

                        Button
                        {
                            vm.showChangeUsernameSheet = true
                        }
                        label:
                        {
                            Text("Change username")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppColors.accentColor)
                        }
                        .buttonStyle(.plain)
                        .disabled(vm.username.isEmpty)
                    }

                    Spacer()
                }
            }
        }
    }

    private var preferencesSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Preferences")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)

            sectionCard
            {
                VStack(alignment: .leading, spacing: 14)
                {
                    toggleRow("Enable notifications", isOn: $vm.notificationsEnabled)
                    toggleRow("Streak reminders", isOn: $vm.streakReminders)
                        .disabled(!vm.notificationsEnabled)
                    toggleRow("Daily study reminders", isOn: $vm.dailyStudyReminders)
                        .disabled(!vm.notificationsEnabled)

                    HStack
                    {
                        Text("Reminder time")
                            .foregroundStyle(AppColors.primaryText)
                        Spacer()
                        DatePicker("", selection: $vm.reminderTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .disabled(!vm.notificationsEnabled || !vm.dailyStudyReminders)
                    }

                    toggleRow("Weekend reminders", isOn: $vm.weekendReminders)
                        .disabled(!vm.notificationsEnabled || !vm.dailyStudyReminders)

                    Divider().overlay(AppColors.dividerColor)

                    HStack
                    {
                        Text("Theme")
                            .foregroundStyle(AppColors.primaryText)
                        Spacer()
                        Picker("", selection: $vm.themeOption)
                        {
                            ForEach(ThemeOption.allCases, id: \.self)
                            { option in
                                Text(option.displayName).tag(option)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 180)
                    }

                    HStack
                    {
                        Text("Home content")
                            .foregroundStyle(AppColors.primaryText)
                        Spacer()
                        Picker("", selection: $vm.homeContentDisplay)
                        {
                            ForEach(HomeContentOption.allCases, id: \.self)
                            { option in
                                Text(option.displayName).tag(option)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 220)
                    }
                }
            }
        }
        .onChange(of: vm.notificationsEnabled) { _, _ in vm.save() }
        .onChange(of: vm.streakReminders) { _, _ in vm.save() }
        .onChange(of: vm.dailyStudyReminders) { _, _ in vm.save() }
        .onChange(of: vm.reminderTime) { _, _ in vm.save() }
        .onChange(of: vm.weekendReminders) { _, _ in vm.save() }
        .onChange(of: vm.themeOption) { _, _ in vm.save() }
        .onChange(of: vm.homeContentDisplay) { _, _ in vm.save() }
    }

    private var soundsSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Sounds")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)

            sectionCard
            {
                VStack(alignment: .leading, spacing: 14)
                {
                    toggleRow("Sound effects", isOn: $vm.soundEffectsEnabled)
                    toggleRow("System sounds", isOn: $vm.systemSoundsEnabled)
                    toggleRow("Quiz sounds", isOn: $vm.quizSoundsEnabled)
                    toggleRow("Blocks sounds", isOn: $vm.blocksSoundsEnabled)
                    toggleRow("Tic Tac Toe sounds", isOn: $vm.ticTacToeSoundsEnabled)
                    toggleRow("Memory Ladder sounds", isOn: $vm.memoryLadderSoundsEnabled)
                    toggleRow("Flashcard Review sounds", isOn: $vm.flashcardReviewSoundsEnabled)
                    toggleRow("Testing sounds", isOn: $vm.testingSoundsEnabled)
                }
            }
        }
        .onChange(of: vm.soundEffectsEnabled) { _, _ in vm.save() }
        .onChange(of: vm.systemSoundsEnabled) { _, _ in vm.save() }
        .onChange(of: vm.quizSoundsEnabled) { _, _ in vm.save() }
        .onChange(of: vm.blocksSoundsEnabled) { _, _ in vm.save() }
        .onChange(of: vm.ticTacToeSoundsEnabled) { _, _ in vm.save() }
        .onChange(of: vm.memoryLadderSoundsEnabled) { _, _ in vm.save() }
        .onChange(of: vm.flashcardReviewSoundsEnabled) { _, _ in vm.save() }
        .onChange(of: vm.testingSoundsEnabled) { _, _ in vm.save() }
    }

    private var accountSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Account")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)

            sectionCard
            {
                VStack(alignment: .leading, spacing: 14)
                {
                    Button
                    {
                        vm.showDeleteAccountSheet = true
                    }
                    label:
                    {
                        HStack
                        {
                            Image(systemName: "trash")
                            Text("Delete account")
                                .font(.body.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AppColors.textOpacity60)
                        }
                        .foregroundStyle(AppColors.errorColor)
                        .padding(14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                                .fill(AppColors.errorColor.opacity(0.10))
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                                .stroke(AppColors.errorColor.opacity(0.35), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(vm.username.isEmpty)
                }
            }
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some SwiftUI.View
    {
        Toggle(isOn: isOn) { Text(title).foregroundStyle(AppColors.primaryText) }
            .toggleStyle(.switch)
    }
}

struct ChangeUsernameSheet: SwiftUI.View
{
    @Binding var isPresented: Bool
    @Binding var currentScreen: AppScreen
    let currentUsername: String
    let onConfirm: (String) -> Void

    @State private var _newUsername: String = ""
    @State private var _errorText: String = ""

    var body: some SwiftUI.View
    {
        VStack(spacing: 20)
        {
            Text("Change Username").font(.title2.weight(.semibold)).foregroundStyle(AppColors.primaryText)

            VStack(alignment: .leading, spacing: 8)
            {
                Text("New username").font(.caption).foregroundStyle(AppColors.textOpacity70)
                TextField("Enter username", text: $_newUsername)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                            .fill(AppColors.cardBackgroundLight)
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            }

            if !_errorText.isEmpty { Text(_errorText).font(.caption).foregroundStyle(AppColors.errorColor) }

            HStack(spacing: 12)
            {
                Button("Cancel") { isPresented = false }.buttonStyle(.glass)
                Button("Confirm") { confirm() }
                    .buttonStyle(.glass)
                    .disabled(_newUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 460)
        .background(AppColors.background)
    }

    private func confirm()
    {
        let trimmed = _newUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        let result = SettingsValidation.validateUsername(trimmed)
        if !result.isValid
        {
            _errorText = result.errorMessage ?? "Invalid username"
            Sound.error()
            return
        }
        onConfirm(trimmed)
    }
}
