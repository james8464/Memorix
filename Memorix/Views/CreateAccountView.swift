// Initialization & properties
import SwiftUI
import SQLite3

class CreateAccountVM: ObservableObject
{
    // stores and manages account creation state
    @Published var username = ""
    @Published var password = ""
    @Published var confirmPassword = ""
    @Published var showError = false
    @Published var errorMessage = ""
    @Published var didCreate = false
    @Published var showSuccess = false
    @Published var successMessage = ""
    private let passwordValidator = PasswordValidator()
    @Published var passwordValidation: PasswordValidationResult? = nil

    // checks if password and confirm password match
    var passwordsMatch: Bool
    {
        !password.isEmpty && confirmPassword == password
    }

    // checks if password is strong enough
    var isPasswordStrongEnough: Bool
    {
        passwordValidation?.passed ?? false
    }

    // updates password validation result
    func updatePasswordValidation()
    {
        passwordValidation = passwordValidator.validate(password: password)
    }

    // creates a new user account
    func createAccount()
    {
        let _trimmedUser = username
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let _trimmedPass = password
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let _trimmedConfirm = confirmPassword
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if _trimmedUser.isEmpty || _trimmedPass.isEmpty || _trimmedConfirm.isEmpty
        {
            errorMessage = "Please fill in all fields"
            Sound.error()
            showError = true
            return
        }

        if _trimmedPass != _trimmedConfirm
        {
            errorMessage = "Passwords do not match"
            Sound.error()
            showError = true
            return
        }

        if _trimmedUser.contains(":") || _trimmedUser.contains("\n") || _trimmedUser.contains("\r")
        {
            errorMessage = "Username cannot contain ':' or newlines"
            Sound.error()
            showError = true
            return
        }

        let _validation = passwordValidator.validate(password: _trimmedPass)
        passwordValidation = _validation

        if !_validation.passed
        {
            let _bullets = _validation.failedMessages
                .map { "• \($0)" }
                .joined(separator: "\n")

            errorMessage = "Password is not strong enough\n\n\(_bullets)"
            Sound.error()
            showError = true
            return
        }

        do
        {
            try insertUser(
                username: _trimmedUser,
                password: _trimmedPass
            )
        }
        catch
        {
            errorMessage = "Couldn't save credentials to database\n\n" + error.localizedDescription
            Sound.error()
            showError = true
            return
        }

        do
        {
            try DatabaseManager.ensureUserFolderExists(
                username: _trimmedUser
            )
        }
        catch
        {
            errorMessage = "Account created, but failed to create user folder: " + error.localizedDescription
            Sound.error()
            showError = true
            return
        }

        didCreate = true
        successMessage = "Your account for " + _trimmedUser + " has been created successfully"
        Sound.createAccount()
        showSuccess = true

        username = ""
        password = ""
        confirmPassword = ""
        passwordValidation = nil
    }

    // inserts a new user into the database
    private func insertUser(
        username: String,
        password: String
    ) throws
    {
        _ = try DatabaseManager.ensureDatabaseExists()

        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            let _cmsg = sqlite3_errmsg(_db)
            let _message: String

            if let _cmsg
            {
                _message = String(cString: _cmsg)
            }
            else
            {
                _message = "Unknown database open error"
            }

            throw NSError(
                domain: "CreateAccountVM",
                code: 100,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Failed to open database: \(_message)"
                ]
            )
        }

        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }

        let _safeUsername = username
            .replacingOccurrences(of: "'", with: "''")

        // hashes the password with a random salt before storing it in the database
        let _saltedHash = PasswordHash.hash(password: password)
        let _safeHash = _saltedHash
            .replacingOccurrences(of: "'", with: "''")

        let _sql = "INSERT INTO users (username, password) VALUES ('\(_safeUsername)', '\(_safeHash)');"

        var _errMsg: UnsafeMutablePointer<Int8>? = nil
        let _rc = sqlite3_exec(_db, _sql, nil, nil, &_errMsg)

        if _rc != SQLITE_OK
        {
            let _message: String

            if let _err = _errMsg
            {
                _message = String(cString: _err)
                sqlite3_free(_errMsg)
            }
            else if let _db
            {
                if let _dbErr = sqlite3_errmsg(_db)
                {
                    _message = String(cString: _dbErr)
                }
                else
                {
                    _message = "Unknown SQLite error"
                }
            }
            else
            {
                _message = "Unknown SQLite error"
            }

            throw NSError(
                domain: "CreateAccountVM",
                code: Int(_rc),
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Failed to insert user: \(_message)"
                ]
            )
        }
    }
}

// Main body
struct CreateAccountView: View
{
    @Binding var currentScreen: AppScreen

    @StateObject private var viewModel = CreateAccountVM()

    @FocusState private var focusedField: Field?
    @State private var cardAppear: Bool = false
    @State private var isPressed: Bool = false

    private enum Field
    {
        case username
        case password
        case confirm
    }

    private var confirmBorderColor: Color
    {
        if viewModel.passwordsMatch
        {
            return AppColors.statusGreen
        }

        if focusedField == .confirm
        {
            return AppColors.statusRed
        }

        return AppColors.cardBackgroundStrong
    }

    private func passwordStrengthColor(
        result: PasswordValidationResult
    ) -> Color
    {
        let _ratio = Double(result.score) / Double(result.maxScore)

        if result.passed
        {
            return AppColors.successColor
        }

        if _ratio >= 0.6
        {
            return AppColors.statusYellow
        }

        return AppColors.errorColor
    }

    private var passwordIssuesCount: Int
    {
        if let _result = viewModel.passwordValidation,
           !viewModel.password.isEmpty
        {
            return _result.passed ? 0 : _result.failedMessages.count
        }

        return 0
    }

    // renders the create account screen
    var body: some View
    {
        VStack(spacing: 0)
        {
            HStack
            {
                Button(action:
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        currentScreen = .login
                    }
                })
                {
                    Label("Back", systemImage: "chevron.left")
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(.top)
            .padding(.horizontal)

            Spacer(minLength: 32)

            VStack(spacing: 28)
            {
                VStack(spacing: 18)
                {
                    ZStack
                    {
                        Circle()
                            .frame(width: 88, height: 88)
                            .glassEffect(
                                .regular.interactive(),
                                in: .circle
                            )

                        Image(systemName: "person.crop.circle.badge.plus")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                            .foregroundStyle(AppColors.textOpacity90)
                    }
                    .transition(
                        .scale
                        .combined(with: .opacity)
                    )

                    Text("Create account")
                        .font(
                            .system(
                                size: 38,
                                weight: .bold,
                                design: .default
                            )
                        )
                        .foregroundStyle(AppColors.primaryText)
                }

                VStack(spacing: 14)
                {
                    TextField(
                        "Username",
                        text: $viewModel.username
                    )
                    .textFieldStyle(.plain)
                    .textContentType(.username)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
                        .fill(AppColors.cardBackground)
                        .background(
                            .ultraThinMaterial.opacity(0.12)
                        )
                    )
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
                        .stroke(
                            focusedField == .username
                                ? AppColors.accentColorSemi
                                : AppColors.cardBackgroundStrong,
                            lineWidth: focusedField == .username ? 2 : 1
                        )
                        .animation(
                            .easeInOut(duration: 0.2),
                            value: focusedField
                        )
                    )
                    .foregroundStyle(AppColors.primaryText)
                    .focused($focusedField, equals: .username)
                    .submitLabel(.next)
                    .onSubmit
                    {
                        focusedField = .password
                    }

                    SecureField(
                        "Password",
                        text: $viewModel.password
                    )
                    .textFieldStyle(.plain)
                    .textContentType(.newPassword)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
                        .fill(AppColors.cardBackground)
                        .background(
                            .ultraThinMaterial.opacity(0.12)
                        )
                    )
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
                        .stroke(
                            focusedField == .password
                                ? AppColors.accentColorSemi
                                : AppColors.cardBackgroundStrong,
                            lineWidth: focusedField == .password ? 2 : 1
                        )
                        .animation(
                            .easeInOut(duration: 0.2),
                            value: focusedField
                        )
                    )
                    .foregroundStyle(AppColors.primaryText)
                    .focused($focusedField, equals: .password)
                    .submitLabel(.next)
                    .onSubmit
                    {
                        focusedField = .confirm
                    }
                    .onChange(of: viewModel.password)
                    { _, _ in
                        viewModel.updatePasswordValidation()
                    }

                    if let _result = viewModel.passwordValidation,
                       !viewModel.password.isEmpty
                    {
                        VStack(alignment: .leading, spacing: 8)
                        {
                            HStack(spacing: 8)
                            {
                                ProgressView(
                                    value: Double(_result.score),
                                    total: Double(_result.maxScore)
                                )
                                .tint(
                                    passwordStrengthColor(
                                        result: _result
                                    )
                                )

                                Text("Strength: \(_result.score)/\(_result.maxScore)")
                                    .font(.caption)
                                    .foregroundStyle(
                                        AppColors.textOpacity85
                                    )
                            }

                            if !_result.passed
                            {
                                VStack(alignment: .leading, spacing: 4)
                                {
                                    ForEach(_result.failedMessages, id: \.self)
                                    { _msg in
                                        HStack(alignment: .top, spacing: 6)
                                        {
                                            Image(systemName: "exclamationmark.circle")
                                                .foregroundStyle(AppColors.statusYellow)

                                            Text(_msg)
                                                .font(.caption)
                                                .foregroundStyle(
                                                    AppColors.textOpacity90
                                                )
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                        .transition(
                            .opacity
                            .combined(with: .move(edge: .top))
                        )
                        .animation(
                            .easeInOut(duration: 0.35),
                            value: passwordIssuesCount
                        )
                    }

                    SecureField(
                        "Confirm Password",
                        text: $viewModel.confirmPassword
                    )
                    .textFieldStyle(.plain)
                    .textContentType(.newPassword)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
                        .fill(AppColors.cardBackground)
                        .background(
                            .ultraThinMaterial.opacity(0.12)
                        )
                    )
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
                        .stroke(
                            confirmBorderColor,
                            lineWidth: focusedField == .confirm ? 2 : 1
                        )
                        .animation(
                            .easeInOut(duration: 0.25),
                            value: confirmBorderColor
                        )
                    )
                    .foregroundStyle(AppColors.primaryText)
                    .focused($focusedField, equals: .confirm)
                    .submitLabel(.go)
                    .onSubmit
                    {
                        viewModel.createAccount()
                    }
                }

                Button(action:
                {
                    viewModel.createAccount()
                })
                {
                    Text("Create account")
                        .font(
                            .system(
                                size: 18,
                                weight: .semibold
                            )
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .glassEffect(
                            .regular.tint(AppColors.accentColor),
                            in: .rect(cornerRadius: 14)
                        )
                        .foregroundStyle(AppColors.primaryText)
                }
                .buttonStyle(.plain)
                .scaleEffect(isPressed ? 0.98 : 1.0)
                .animation(
                    .spring(
                        response: 0.25,
                        dampingFraction: 0.8
                    ),
                    value: isPressed
                )
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in isPressed = true }
                        .onEnded { _ in isPressed = false }
                )
                .disabled(
                    !(viewModel.passwordsMatch && viewModel.isPasswordStrongEnough)
                )
                .opacity(
                    (viewModel.passwordsMatch && viewModel.isPasswordStrongEnough)
                        ? 1.0
                        : 0.6
                )

                Button(action:
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        currentScreen = .login
                    }
                })
                {
                    Text("Back to sign in")
                        .font(
                            .system(
                                size: 16,
                                weight: .semibold
                            )
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(
                                cornerRadius: 14,
                                style: .continuous
                            )
                            .fill(AppColors.cardBackgroundLight)
                        )
                        .overlay(
                            RoundedRectangle(
                                cornerRadius: 14,
                                style: .continuous
                            )
                            .stroke(
                                AppColors.cardBackgroundStrong,
                                lineWidth: 1
                            )
                        )
                        .foregroundStyle(AppColors.textOpacity90)
                }
                .buttonStyle(.plain)
            }
            .padding(28)
            .frame(maxWidth: 480)
            .background(
                RoundedRectangle(
                    cornerRadius: 24,
                    style: .continuous
                )
                .fill(AppColors.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 24)
                )
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 30,
                    x: 0,
                    y: 18
                )
            )
            .padding(.horizontal, 28)
            .opacity(cardAppear ? 1 : 0)
            .offset(y: cardAppear ? 0 : 12)
            .animation(
                .easeOut(duration: 0.25),
                value: cardAppear
            )
            .animation(
                .easeInOut(duration: 0.35),
                value: passwordIssuesCount
            )
            .onAppear
            {
                cardAppear = true
            }
            .onChange(of: viewModel.showSuccess)
            { _, _shown in
                if !_shown
                {
                    withAnimation(.easeInOut)
                    {
                        currentScreen = .login
                    }
                }
            }

            Spacer(minLength: 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .ignoresSafeArea()
        .alert(
            "Unable to Create Account",
            isPresented: $viewModel.showError
        )
        {
            Button("OK", role: .cancel) { }
        }
        message:
        {
            Text(viewModel.errorMessage)
        }
        .alert(
            "Account Created",
            isPresented: $viewModel.showSuccess
        )
        {
            Button("OK")
            {
                withAnimation(.easeInOut)
                {
                    currentScreen = .login
                }
            }
        }
        message:
        {
            if viewModel.successMessage.isEmpty
            {
                Text("Your account has been created successfully.")
            }
            else
            {
                Text(viewModel.successMessage)
            }
        }
    }
}

#Preview
{
    StatefulPreviewWrapper(AppScreen.createAccount)
    { _binding in
        CreateAccountView(currentScreen: _binding)
    }
}
