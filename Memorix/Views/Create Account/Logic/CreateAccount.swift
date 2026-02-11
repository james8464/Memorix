import Foundation
import Combine

final class CreateAccountVM: ObservableObject //OBJECTIVE UA-1.1
{
    @Published var username: String = ""
    @Published var password: String = ""
    @Published var confirmPassword: String = ""
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""
    @Published var didCreate: Bool = false
    @Published var showSuccess: Bool = false
    @Published var successMessage: String = ""
    @Published var recoveryCode: String = ""
    @Published var passwordValidation: PasswordValidationResult? = nil
    @Published var usernameValidation: UsernameValidationResult? = nil

    private let passwordValidator: PasswordValidaton = PasswordValidaton()

    // checks whether both password fields match
    var passwordsMatch: Bool
    {
        return !password.isEmpty && confirmPassword == password
    }

    // checks whether the password passes validation rules
    var isPasswordStrongEnough: Bool
    {
        if let _passwordValidation = passwordValidation
        {
            return _passwordValidation.passed
        }
        return false
    }

    // checks whether the username passes basic validation
    var isUsernameValid: Bool
    {
        if let _usernameValidation = usernameValidation
        {
            return _usernameValidation.isValid
        }
        return false
    }

    // updates password validation
    func updatePasswordValidation()
    {
        // refreshes the validation result for the current password
        passwordValidation = passwordValidator.validate(password: password)
    }

    // updates username validation
    func updateUsernameValidation() //OBJECTIVE UA-1.2
    {
        // trims whitespace to avoid accidental invalid usernames
        let _trimmed: String = username.trimmingCharacters(in: .whitespacesAndNewlines)

        if _trimmed.isEmpty
        {
            // clears validation state when there is no username
            usernameValidation = nil
            return
        }

        // stores the latest validation result for the current username
        usernameValidation = UsernameValidationResult(username: _trimmed)
    }

    // creates account
    func createAccount()
    {
        // trims input to prevent whitespace-only entries
        let _trimmedUser: String = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedPass: String = password.trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedConfirm: String = confirmPassword.trimmingCharacters(in: .whitespacesAndNewlines)

        if _trimmedUser.isEmpty || _trimmedPass.isEmpty || _trimmedConfirm.isEmpty
        {
            // shows an error when required fields are missing
            errorMessage = "Please fill in all fields"
            Sound.error()
            showError = true
            return
        }

        if _trimmedPass != _trimmedConfirm
        {
            // shows an error when the two passwords differ
            errorMessage = "Passwords do not match"
            Sound.error()
            showError = true
            return
        }

        if _trimmedUser.contains(":") || _trimmedUser.contains("\n") || _trimmedUser.contains("\r")
        {
            // blocks username characters that would break storage formats
            errorMessage = "Username cannot contain ':' or newlines"
            Sound.error()
            showError = true
            return
        }

        // validates the password before attempting account creation
        let _validation: PasswordValidationResult = passwordValidator.validate(password: _trimmedPass) //OBJECTIVE UA-1.3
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

            // shows an error with the specific failed requirements
            errorMessage = "Password is not strong enough\n\n" + _bullets
            Sound.error()
            showError = true
            return
        }

        let _initialrecoveryCode: String = digitsForRecoveryCode() // just the digits, without the dashes
        let _recoveryCodeFormatted: String = formatRecoveryCode(codeDigits: _initialrecoveryCode) // adds the dashes
        let _recoveryCodeHash: String = PasswordHash.hash(password: _initialrecoveryCode) // note that the hash does not include the dashes

        do
        {
            // inserts the new user into the database
            try insertUser(username: _trimmedUser, password: _trimmedPass, recoveryCodeHash: _recoveryCodeHash)
        }
        catch let _error
        {
            // shows a specific message for duplicate usernames
            if _error.localizedDescription.contains("Username already exists")
            {
                errorMessage = "This username is already taken. Please choose a different username."
            }
            else
            {
                errorMessage = "Failed to create account. Please try again."
            }

            Sound.error()
            showError = true
            return
        }

        do
        {
            // creates the user folder used for local storage
            _ = try DatabaseManager.checkIfUserFolderExists(username: _trimmedUser)
        }
        catch let _error
        {
            // reports folder creation failures without undoing the account
            errorMessage = "Account created, but failed to create user folder: " + _error.localizedDescription
            Sound.error()
            showError = true
            return
        }

        // updates ui state to indicate success
        didCreate = true

        // stores the generated recovery code for the success alert
        recoveryCode = _recoveryCodeFormatted

        // prepares a friendly confirmation message
        successMessage = "Your account for " + _trimmedUser + " has been created successfully"

        // plays the success sound
        Sound.createAccount()

        // shows the success alert
        showSuccess = true

        // clears the form after successful creation
        username = ""
        password = ""
        confirmPassword = ""
        passwordValidation = nil
    }

    // processes insert user
    private func insertUser(username: String, password: String, recoveryCodeHash: String) throws
    {
        // hashes the password before storing it
        let _saltedHash: String = PasswordHash.hash(password: password) //OBJECTIVE UA-1.4

        // attempts to create the user record in the database
        let _result = DatabaseOperations.createUser(username: username, passwordHash: _saltedHash, recoveryCodeHash: recoveryCodeHash) //OBJECTIVE UA-1.5, UA-1.6

        if !_result.success
        {
            // converts database failures into a thrown error
            let _errorMessage: String
            if let _resolvedErrorMessage = _result.error
            {
                _errorMessage = _resolvedErrorMessage
            }
            else
            {
                _errorMessage = "Unknown error occurred"
            }
            throw NSError(domain: "CreateAccountVM", code: 100, userInfo: [NSLocalizedDescriptionKey: _errorMessage])
        }
    }

    // builds a 9-digit recovery code for password reset
    private func digitsForRecoveryCode() -> String
    {
        var _digits: String = ""

        for _ in 0..<9
        {
            let _digit: Int = Int.random(in: 0...9)
            _digits = _digits + String(_digit)
        }

        return _digits
    }

    // formats the recovery code in 3-digit groups
    private func formatRecoveryCode(codeDigits: String) -> String
    {
        if codeDigits.count != 9
        {
            return codeDigits
        }

        let _characters: [Character] = Array(codeDigits)
        let _firstPart: String = String(_characters[0...2])
        let _secondPart: String = String(_characters[3...5])
        let _thirdPart: String = String(_characters[6...8])

        return _firstPart + "-" + _secondPart + "-" + _thirdPart
    }
}
