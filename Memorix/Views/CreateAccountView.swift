// Initialization & properties
import SwiftUI
import SQLite3
import Foundation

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
            // Show user-friendly error messages
            if error.localizedDescription.contains("Username already exists") {
                errorMessage = "This username is already taken. Please choose a different username."
            } else {
                errorMessage = "Failed to create account. Please try again."
            }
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

    // inserts a new user into the database using centralized database operations
    private func insertUser(
        username: String,
        password: String
    ) throws
    {
        // Hash the password with a random salt before storing it in the database
        let saltedHash = PasswordHash.hash(password: password)
        
        // Use centralized database operation
        let result = DatabaseOperations.createUser(username: username, passwordHash: saltedHash)
        if result.success {
            // User created successfully
        } else {
            let errorMessage = result.error ?? "Unknown error occurred"
            throw NSError(
                domain: "CreateAccountVM",
                code: 100,
                userInfo: [
                    NSLocalizedDescriptionKey: errorMessage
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
    
    private var passwordBorderColor: Color
    {
        if viewModel.password.isEmpty
        {
            return AppColors.cardBackgroundStrong
        }
        
        if let _result = viewModel.passwordValidation
        {
            return passwordStrengthColor(result: _result)
        }
        
        return AppColors.cardBackgroundStrong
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
                            passwordBorderColor,
                            lineWidth: focusedField == .password ? 2 : 1
                        )
                        .animation(
                            .easeInOut(duration: 0.25),
                            value: passwordBorderColor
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
                            // Password strength indicator
                            HStack(spacing: 8)
                            {
                                Text("Password Strength")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColors.tertiaryText)
                                
                                Spacer()
                                
                                Text("\(_result.score)/\(_result.maxScore)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(passwordBorderColor)
                            }
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            
                            // Progress bar
                            GeometryReader { _geometry in
                                ZStack(alignment: .leading)
                                {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(AppColors.borderColor)
                                        .frame(height: 6)
                                    
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(passwordBorderColor)
                                        .frame(
                                            width: _geometry.size.width * (Double(_result.score) / Double(_result.maxScore)),
                                            height: 6
                                        )
                                        .animation(.easeInOut(duration: 0.3), value: _result.score)
                                }
                            }
                            .frame(height: 6)
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            
                            // Validation messages
                            if !_result.passed
                            {
                                VStack(alignment: .leading, spacing: 4)
                                {
                                    ForEach(Array(_result.failedMessages.enumerated()), id: \.offset)
                                    { _index, _msg in
                                        HStack(alignment: .top, spacing: 6)
                                        {
                                            Image(systemName: "exclamationmark.circle")
                                                .foregroundStyle(AppColors.statusYellow)
                                            
                                            Text(_msg)
                                                .font(.caption)
                                                .foregroundStyle(AppColors.textOpacity90)
                                        }
                                        .transition(.opacity.combined(with: .move(edge: .top)))
                                        .animation(
                                            .easeInOut(duration: 0.3)
                                            .delay(Double(_index) * 0.1),
                                            value: _result.failedMessages.count
                                        )
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .animation(.easeInOut(duration: 0.4), value: passwordIssuesCount)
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
