// humanised

import SwiftUI
import AppKit
import UserNotifications

@main
struct MemorixApp: App
{
    @ObservedObject private var settingsManager = UserSettingsManager.shared
    
    init()
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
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
            // File menu - replace New Item with New Set
            CommandGroup(replacing: .newItem)
            {
                Button("New Set")
                {
                    NotificationCenter.default.post(name: .navigateToNewSetRequested, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }
            
            // File menu - add Open Set, Save, Import, Export, Share after New Set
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
            
            // View menu - add navigation items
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
            }
            
            // Help menu
            CommandGroup(replacing: .help)
            {
                Button("Memorix Help")
                {
                    // placeholder for future help documentation
                }
            }
            
            // Settings menu (Preferences)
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
    
    private func observeSystemAppearance()
    {
        DistributedNotificationCenter.default.addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        )
        { _ in
            NotificationCenter.default.post(name: NSNotification.Name("SystemAppearanceChanged"), object: nil)
        }
    }
    
    private func clearNotificationBadge()
    {
        UNUserNotificationCenter.current().setBadgeCount(0)
    }
}
