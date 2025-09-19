import SwiftUI
import Combine

final class WelcomeViewModel: ObservableObject {
    // The only responsibility here is to communicate navigation intent.
    // Keeping it simple for beginners.
    @Published var shouldNavigateToLogin: Bool = false

    func goToLogin() {
        shouldNavigateToLogin = true
    }
}
