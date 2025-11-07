//
//  MemorixApp.swift
//  Memorix
//
//  Created by James Durup on 15/09/2025.
//

import SwiftUI
import AppKit

@main
struct MemorixApp: App
{
    @ObservedObject private var settingsManager = UserSettingsManager.shared
    
    // sets up the database on app launch
    init()
    {
        do
        {
            let _url = try DatabaseManager.ensureDatabaseExists()
            #if DEBUG
            print("Database ready at: \(_url.path)")
            #endif
        }
        catch
        {
            assertionFailure("Database setup failed: \(error)")
        }
        
        // Load user settings on app launch
        UserSettingsManager.shared.loadSettings()
        
        // Observe system appearance changes
        observeSystemAppearance()
    }

    // renders the main window scene for the app
    var body: some Scene
    {
        WindowGroup
        {
            ContentView()
                .preferredColorScheme(settingsManager.settings.theme.colorScheme)
                .animation(.easeInOut(duration: 0.5), value: settingsManager.settings.theme)
        }
        .windowStyle(.hiddenTitleBar)
    }
    
    private func observeSystemAppearance() {
        // Use DistributedNotificationCenter to observe system-wide appearance changes
        DistributedNotificationCenter.default.addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { _ in
            // Force ContentView to refresh when system appearance changes
            NotificationCenter.default.post(name: NSNotification.Name("SystemAppearanceChanged"), object: nil)
        }
    }
}
