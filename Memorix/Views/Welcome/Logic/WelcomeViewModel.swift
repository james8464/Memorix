import SwiftUI

final class WelcomeViewModel: ObservableObject
{
    @Published var shouldNavigateToLogin: Bool = false
    
    func goToLogin()
    {
        shouldNavigateToLogin = true
    }
}
