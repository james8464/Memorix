//
//  MemorixApp.swift
//  Memorix
//
//  Created by James Durup on 15/09/2025.
//

import SwiftUI

@main
struct MemorixApp: App {
    init() {
        do {
            let url = try DatabaseManager.ensureDatabaseExists()
            #if DEBUG
            print("Database ready at: \(url.path)")
            #endif
        } catch {
            assertionFailure("Database setup failed: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
    }
    
}
