import Foundation

final class ForgotPasswordViewModel: ObservableObject
{
    @Published var username: String = ""
    @Published var recoveryCode: String = ""
    @Published var newPassword: String = ""
    @Published var confirmPassword: String = ""
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""
    @Published var showSuccess: Bool = false
    @Published var successMessage: String = ""
    @Published var usernameVerified: Bool = false
    @Published var passwordValidation: PasswordValidationResult? = nil

    private let _passwordValidator: PasswordValidaton = PasswordValidaton()

    // verify username
    func verifyUsername() //OBJECTIVE UA-3.1
    {
        // trims input to avoid accidental whitespace
        let _trimmedUser: String = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let _recoveryCodeDigits: String = normaliseRecoveryCode(recoveryCode)

        usernameVerified = false

        // blocks empty usernames before searching
        if _trimmedUser.isEmpty || _recoveryCodeDigits.isEmpty
        {
            errorMessage = "Please enter your username and recovery code"
            Sound.error()
            showError = true
            return
        }

        if !isRecoveryCodeFormatValid(_recoveryCodeDigits)
        {
            errorMessage = "Recovery code must contain 9 digits"
            Sound.error()
            showError = true
            return
        }

        let _userData = DatabaseOperations.getUserByUsername(_trimmedUser)
        if let _userData = _userData
        {
            if let _storedRecoveryCodeHash = _userData.recoveryCodeHash
            {
                if !_storedRecoveryCodeHash.isEmpty
                {
                    if !PasswordHash.verify(password: _recoveryCodeDigits, stored: _storedRecoveryCodeHash)
                    {
                        errorMessage = "Invalid username or recovery code"
                        Sound.error()
                        showError = true
                        return
                    }

                    username = _trimmedUser
                    recoveryCode = formatRecoveryCode(codeDigits: _recoveryCodeDigits)
                    usernameVerified = true
                    Sound.success()
                    return
                }
            }
        }

        errorMessage = "Invalid username or recovery code"
        Sound.error()
        showError = true
    }

    // updates password validation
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
        if let _passwordValidation = passwordValidation {return _passwordValidation.passed}
        return false
    }

    // checks whether identity fields are filled in
    var canVerifyIdentity: Bool
    {
        let _trimmedUser: String = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedCode: String = recoveryCode.trimmingCharacters(in: .whitespacesAndNewlines)
        return !_trimmedUser.isEmpty && !_trimmedCode.isEmpty
    }

    // resets password
    func resetPassword() //OBJECTIVE UA-3.2
    {
        // trims input
        let _trimmedUser: String = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedPass: String = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedConfirm: String = confirmPassword.trimmingCharacters(in: .whitespacesAndNewlines)

        if !usernameVerified
        {
            errorMessage = "Verify your username and recovery code first"
            Sound.error()
            showError = true
            return
        }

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
        let _validation: PasswordValidationResult = _passwordValidator.validate(password: _trimmedPass) //OBJECTIVE UA-3.3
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
        let _newPasswordHash: String = PasswordHash.hash(password: _trimmedPass) //OBJECTIVE UA-3.4

        // updates the stored password for the user
        let _result = DatabaseOperations.updateUserPassword(username: _trimmedUser, newPasswordHash: _newPasswordHash)

        // updates ui state based on the operation result
        if _result.success
        {
            successMessage = "Password reset successfully. You can now sign in with your new password."
            Sound.success()
            showSuccess = true

            // clears the form after a successful reset
            username = ""
            recoveryCode = ""
            usernameVerified = false
            newPassword = ""
            confirmPassword = ""
            passwordValidation = nil
        }
        else
        {
            if let _resultError = _result.error
            {
                errorMessage = _resultError
            }
            else
            {
                errorMessage = "Failed to reset password. Please try again."
            }
            Sound.error()
            showError = true
        }
    }

    // removes separators and spaces from the recovery code
    private func normaliseRecoveryCode(_ recoveryCode: String) -> String
    {
        var _normalisedCode: String = ""

        for _character in recoveryCode
        {
            if _character.isWholeNumber
            {
                _normalisedCode = _normalisedCode + String(_character)
            }
        }

        return _normalisedCode
    }

    // checks whether the recovery code is exactly 9 digits
    private func isRecoveryCodeFormatValid(_ recoveryCodeDigits: String) -> Bool
    {
        if recoveryCodeDigits.count != 9 {return false}

        for _character in recoveryCodeDigits
        {
            if !_character.isWholeNumber {return false}
        }

        return true
    }

    // formats the recovery code in 3-digit groups
    private func formatRecoveryCode(codeDigits: String) -> String
    {
        if codeDigits.count != 9 {return codeDigits}

        let _characters: [Character] = Array(codeDigits)
        let _firstPart: String = String(_characters[0...2])
        let _secondPart: String = String(_characters[3...5])
        let _thirdPart: String = String(_characters[6...8])

        return _firstPart + "-" + _secondPart + "-" + _thirdPart
    }
}
