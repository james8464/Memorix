import SwiftUI

final class WelcomeViewModel: ObservableObject //OBJECTIVE UA-1.1
{
    @Published var shouldNavigateToLogin: Bool = false
    
    func goToLogin()
    {
        shouldNavigateToLogin = true
    }
}
