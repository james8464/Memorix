import Foundation

final class ForgotPasswordViewModel: ObservableObject
{
    @Published var username: String = ""
    @Published var newPassword: String = ""
    @Published var confirmPassword: String = ""
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""
    @Published var showSuccess: Bool = false
    @Published var successMessage: String = ""
    @Published var usernameVerified: Bool = false
    @Published var passwordValidation: PasswordValidationResult? = nil

    private let _passwordValidator: PasswordValidaton = PasswordValidaton()

    // handles
    func verifyUsername()
    {
        // trims input to avoid accidental whitespace
        let _trimmedUser: String = username.trimmingCharacters(in: .whitespacesAndNewlines)

        // blocks empty usernames before searching
        guard !_trimmedUser.isEmpty else
        {
            errorMessage = "Please enter a username"
            Sound.error()
            showError = true
            return
        }

        // checks whether the username exists
        if DatabaseOperations.getUserByUsername(_trimmedUser) != nil
        {
            usernameVerified = true
            Sound.success()
        }
        else
        {
            errorMessage = "Username not found. Please check and try again."
            Sound.error()
            showError = true
        }
    }

    // handles
    func updatePasswordValidation()
    {
        // refreshes the validation result for the current password
        passwordValidation = _passwordValidator.validate(password: newPassword)
    }

    // checks whether both password fields match
    var passwordsMatch: Bool
    {
        return !newPassword.isEmpty && confirmPassword == newPassword
    }

    // checks whether the password passes validation rules
    var isPasswordStrongEnough: Bool
    {
        return passwordValidation?.passed ?? false
    }

    // handles
    func resetPassword()
    {
        // trims input to prevent whitespace-only entries
        let _trimmedUser: String = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedPass: String = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedConfirm: String = confirmPassword.trimmingCharacters(in: .whitespacesAndNewlines)

        // checks required password fields
        if _trimmedPass.isEmpty || _trimmedConfirm.isEmpty
        {
            errorMessage = "Please fill in both password fields"
            Sound.error()
            showError = true
            return
        }

        // checks that both password entries match
        if _trimmedPass != _trimmedConfirm
        {
            errorMessage = "Passwords do not match"
            Sound.error()
            showError = true
            return
        }

        // validates the new password strength
        let _validation: PasswordValidationResult = _passwordValidator.validate(password: _trimmedPass)
        passwordValidation = _validation

        if !_validation.passed
        {
            // builds a readable bullet list of failed rules
            var _bullets: String = ""

            for _message in _validation.failedMessages
            {
                if !_bullets.isEmpty
                {
                    _bullets += "\n"
                }

                _bullets += "• \(_message)"
            }

            errorMessage = "Password is not strong enough\n\n" + _bullets
            Sound.error()
            showError = true
            return
        }

        // hashes the password before storing it
        let _newPasswordHash: String = PasswordHash.hash(password: _trimmedPass)

        // updates the stored password for the user
        let _result = DatabaseOperations.updateUserPassword(username: _trimmedUser, newPasswordHash: _newPasswordHash)

        // updates ui state based on the operation result
        if _result.success
        {
            successMessage = "Password reset successfully. You can now sign in with your new password."
            Sound.success()
            showSuccess = true

            // clears the form after a successful reset
            newPassword = ""
            confirmPassword = ""
            passwordValidation = nil
        }
        else
        {
            errorMessage = _result.error ?? "Failed to reset password. Please try again."
            Sound.error()
            showError = true
        }
    }
}
