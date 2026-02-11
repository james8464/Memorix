import Foundation

// login screen logic
final class LoginViewModel: ObservableObject
{
    @Published var username: String = ""
    @Published var password: String = ""
    @Published var isLoggedIn: Bool = false
    @Published var showLoginError: Bool = false
    @Published var loginErrorMessage: String = ""
    @Published var rememberMe: Bool = false

    func signIn() //OBJECTIVE UA-2.1
    {
        // clean input text
        let _trimmedUser: String = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedPass: String = password.trimmingCharacters(in: .whitespacesAndNewlines)

        // check for empty fields
        guard !_trimmedUser.isEmpty, !_trimmedPass.isEmpty
        else
        {
            loginErrorMessage = "Please enter both username and password"
            Sound.error()
            showLoginError = true
            return
        }

        do
        {
            let _exists: Bool = try checkCredentials(username: _trimmedUser, password: _trimmedPass)
            if _exists
            {
                // login successful
                UserSession.setCurrentUsername(_trimmedUser)
                isLoggedIn = true

                // save login preference
                if rememberMe //OBJECTIVE UA-2.2
                {
                    LoginPersistence.shared.saveLoginState(username: _trimmedUser, shouldRemember: true) //OBJECTIVE UA-2.3
                }
                else
                {
                    LoginPersistence.shared.clearLoginState() //OBJECTIVE UA-2.5
                }

                // check for first login achievement
                if let _userData = DatabaseOperations.getUserByUsername(_trimmedUser)
                {
                    AchievementsService.shared.checkFirstLogin(userId: _userData.id)
                }
            }
            else
            {
                // login failed
                loginErrorMessage = "Invalid username or password"
                Sound.error()
                showLoginError = true
            }
        }
        catch
        {
            // fallback error message if database fails
            loginErrorMessage = "Couldn't check credentials\n\n" + error.localizedDescription
            Sound.error()
            showLoginError = true
        }
    }

    // checks credentials
    private func checkCredentials(username: String, password: String) throws -> Bool
    {
        // verify user exists and password matches
        if let _userData = DatabaseOperations.getUserByUsername(username)
        {
            return PasswordHash.verify(password: password, stored: _userData.passwordHash)
        }

        return false
    }
}
