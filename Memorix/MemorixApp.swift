import SwiftUI
import AppKit
import UserNotifications

@main
struct MemorixApp: App //OBJECTIVE UA-2.3
{
    @ObservedObject private var settingsManager = UserSettingsManager.shared
    @AppStorage("showTemporaryLLMDeleteButton") private var _showTemporaryLLMDeleteButton: Bool = false
    @AppStorage("showTemporaryStreakReminderButton") private var _showTemporaryStreakReminderButton: Bool = false
    @AppStorage("showTemporaryDataSeederButtons") private var _showTemporaryDataSeederButtons: Bool = true

    init()
    {
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            assertionFailure("Database setup failed: \(error)")
        }
        UserSettingsManager.shared.loadSettings()

        // filter streak reminders
        UNUserNotificationCenter.current().delegate = MemorixNotificationDelegate.shared

        clearNotificationBadge()
        observeSystemAppearance()
    }

    var body: some Scene
    {
        WindowGroup
        {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
        .commands
        {
            // file menu - replace New Item with New Set
            CommandGroup(replacing: .newItem)
            {
                Button("New Set")
                {
                    NotificationCenter.default.post(name: .navigateToNewSetRequested, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }

            // file menu - add Open Set, Save, Import, Export, Share after New Set
            CommandGroup(after: .newItem)
            {
                Button("Open Set")
                {
                    NotificationCenter.default.post(name: .navigateToAllSetsRequested, object: nil)
                }
                .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button("Save")
                {
                    NotificationCenter.default.post(name: .saveSetRequested, object: nil)
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Import")
                {
                    NotificationCenter.default.post(name: .importSetRequested, object: nil)
                }
                .keyboardShortcut("i", modifiers: .command)

                Divider()

                Button("Export")
                {
                    NotificationCenter.default.post(name: .navigateToAllSetsRequested, object: nil)
                }

                Button("Share")
                {
                    NotificationCenter.default.post(name: .navigateToAllSetsRequested, object: nil)
                }
            }

            // view menu - add navigation items
            CommandGroup(after: .toolbar)
            {
                Button("Home")
                {
                    NotificationCenter.default.post(name: .navigateToHomeRequested, object: nil)
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("All Sets")
                {
                    NotificationCenter.default.post(name: .navigateToAllSetsRequested, object: nil)
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("New Set")
                {
                    NotificationCenter.default.post(name: .navigateToNewSetRequested, object: nil)
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("Stats")
                {
                    NotificationCenter.default.post(name: .navigateToStatsRequested, object: nil)
                }
                .keyboardShortcut("4", modifiers: .command)

                Button("Achievements")
                {
                    NotificationCenter.default.post(name: .navigateToAchievementsRequested, object: nil)
                }
                .keyboardShortcut("5", modifiers: .command)

                Divider()

                Toggle("Show LLM Delete Test", isOn: $_showTemporaryLLMDeleteButton)
                    .keyboardShortcut("7", modifiers: .command)

                Toggle("Show Streak Reminder Test", isOn: $_showTemporaryStreakReminderButton)
                    .keyboardShortcut("8", modifiers: .command)

                Toggle("Show Demo Tools", isOn: $_showTemporaryDataSeederButtons)
                    .keyboardShortcut("9", modifiers: .command)
            }

            // help menu
            CommandGroup(replacing: .help)
            {
                Button("Memorix Help")
                {
                    // placeholder for future help documentation
                }
            }


            // settings menu (Preferences)
            CommandGroup(replacing: .appSettings)
            {
                Button("Settings...")
                {
                    NotificationCenter.default.post(name: .navigateToSettingsRequested, object: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }

    // observes system appearance
    private func observeSystemAppearance()
    {
        DistributedNotificationCenter.default.addObserver(forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main)
        { _ in
            NotificationCenter.default.post(name: NSNotification.Name("SystemAppearanceChanged"), object: nil)
        }
    }


    // clears notification badge
    private func clearNotificationBadge()
    {
        UNUserNotificationCenter.current().setBadgeCount(0)
    }
}
