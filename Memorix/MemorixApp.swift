//
//  MemorixApp.swift
//  Memorix
//
//  Created by James Durup on 15/09/2025.
//

import SwiftUI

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
    }

    // renders the main window scene for the app
    var body: some Scene
    {
        WindowGroup
        {
            ContentView()
                .preferredColorScheme(settingsManager.settings.theme.colorScheme)
        }
        .windowStyle(.hiddenTitleBar)
    }
}
