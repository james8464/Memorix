//
//  ContentView.swift
//  Memorix
//
//  Created by James Durup on 15/09/2025.
//

import SwiftUI

enum AppScreen {
    case welcome
    case login
    case createAccount
    case home
}

struct ContentView: View {
    @State private var currentScreen: AppScreen = .welcome

    var body: some View {
        Group {
            switch currentScreen {
            case .welcome:
                WelcomeView(currentScreen: $currentScreen)
            case .login:
                LoginView(currentScreen: $currentScreen)
            case .createAccount:
                CreateAccountView(currentScreen: $currentScreen)
            case .home:
                HomeView()
            }
        }
    }
}

#Preview {
    ContentView()
}
