import SwiftUI

public enum AppScreen {
    case welcome
    case login
    case createAccount
    case home
}

struct ContentView: View {
    @State private var currentScreen: AppScreen = .welcome

    var body: some View {
        ZStack {
            switch currentScreen {
            case .welcome:
                WelcomeView(currentScreen: $currentScreen).transition(.opacity)
            case .login:
                LoginView(currentScreen: $currentScreen).transition(.opacity)
            case .createAccount:
                CreateAccountView(currentScreen: $currentScreen).transition(.opacity)
            case .home:
                HomeView(currentScreen: $currentScreen).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: currentScreen)
    }
}

