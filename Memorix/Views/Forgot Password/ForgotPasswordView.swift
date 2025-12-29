// humanised

import SwiftUI
import SQLite3
import Foundation

class ForgotPasswordViewModel: ObservableObject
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
    
    private let _passwordValidator = PasswordValidator()
    
    func verifyUsername()
    {
        let _trimmedUser = username.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        
        guard !_trimmedUser.isEmpty else
        {
            errorMessage = "Please enter a username"
            Sound.error()
            showError = true
            return
        }
        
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
    
    func updatePasswordValidation()
    {
        passwordValidation = _passwordValidator.validate(
            password: newPassword
        )
    }
    
    // checks if both password fields match
    var passwordsMatch: Bool
    {
        !newPassword.isEmpty && confirmPassword == newPassword
    }
    
    // checks if the password meets strength requirements
    var isPasswordStrongEnough: Bool
    {
        passwordValidation?.passed ?? false
    }
    
    // resets the password after validation
    func resetPassword()
    {
        let _trimmedUser = username.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        let _trimmedPass = newPassword.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        let _trimmedConfirm = confirmPassword.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        
        if _trimmedPass.isEmpty || _trimmedConfirm.isEmpty
        {
            errorMessage = "Please fill in both password fields"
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
        
        let _validation = _passwordValidator.validate(password: _trimmedPass)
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
        
        let _newPasswordHash = PasswordHash.hash(password: _trimmedPass)
        
        let _result = DatabaseOperations.updateUserPassword(
            username: _trimmedUser,
            newPasswordHash: _newPasswordHash
        )
        
        if _result.success
        {
            successMessage = "Password reset successfully. You can now sign in with your new password."
            Sound.success()
            showSuccess = true
            
            // clear form fields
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

struct ForgotPasswordView: View
{
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel = ForgotPasswordViewModel()
    @FocusState private var focusedField: Field?
    @State private var cardAppear: Bool = false
    @State private var isPressed: Bool = false
    
    private enum Field
    {
        case username
        case password
        case confirm
    }
    
    // calculates the border colour based on password strength
    private var passwordBorderColor: Color
    {
        if viewModel.newPassword.isEmpty
        {
            return AppColors.cardBackgroundStrong
        }
        
        guard let _result = viewModel.passwordValidation else
        {
            return AppColors.cardBackgroundStrong
        }
        
        let _ratio = Double(_result.score) / Double(_result.maxScore)
        
        if _result.passed
        {
            return AppColors.successColor
        }
        
        if _ratio >= 0.6
        {
            return AppColors.statusYellow
        }
        
        return AppColors.errorColor
    }
    
    // calculates the border colour for the confirm password field
    private var confirmBorderColor: Color
    {
        if viewModel.passwordsMatch
        {
            return AppColors.statusGreen
        }
        
        if focusedField == .confirm && !viewModel.confirmPassword.isEmpty
        {
            return AppColors.statusRed
        }
        
        return AppColors.cardBackgroundStrong
    }
    
    // counts how many password validation issues there are
    private var passwordIssuesCount: Int
    {
        guard let _result = viewModel.passwordValidation,
              !viewModel.newPassword.isEmpty
        else
        {
            return 0
        }
        
        return _result.passed ? 0 : _result.failedMessages.count
    }
    
    var body: some View
    {
        VStack(spacing: 0)
        {
            Spacer(minLength: 32)
            
            VStack(spacing: 28)
            {
                // header with icon and title
                VStack(spacing: 18)
                {
                    ZStack
                    {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .frame(width: 88, height: 88)
                        
                        Image(systemName: "key.fill")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                            .foregroundStyle(AppColors.textOpacity90)
                    }
                    .transition(.scale.combined(with: .opacity))
                    
                    Text("Reset password")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(AppColors.primaryText)
                }
                
                if !viewModel.usernameVerified
                {
                    usernameVerificationView
                        .transition(.opacity)
                }
                else
                {
                    passwordResetView
                        .transition(.opacity)
                }
                
                backToSignInButton
            }
            .padding(28)
            .frame(maxWidth: 480)
            .background(contentCardBackground)
            .padding(.horizontal, 28)
            .opacity(cardAppear ? 1 : 0)
            .offset(y: cardAppear ? 0 : 12)
            .animation(.easeOut(duration: 0.25), value: cardAppear)
            .animation(.easeInOut(duration: 0.35), value: passwordIssuesCount)
            .animation(.easeInOut(duration: 0.25), value: viewModel.usernameVerified)
            .onAppear
            {
                cardAppear = true
            }
            .onChange(of: viewModel.showSuccess)
            { _, shown in
                if !shown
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
            "Unable to Reset Password",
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
            "Password Reset",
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
            Text(viewModel.successMessage)
        }
    }
    
    // username verification form fields
    private var usernameVerificationView: some View
    {
        VStack(spacing: 20)
        {
            Text("Enter your username to reset your password")
                .font(.subheadline)
                .foregroundStyle(AppColors.textOpacity70)
                .multilineTextAlignment(.center)
            
            HStack(spacing: 4)
            {
                Text("Username")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity70)
                Text("*")
                    .font(.caption)
                    .foregroundStyle(AppColors.statusYellow)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            
            TextField("Username", text: $viewModel.username)
                .textFieldStyle(.plain)
                .textContentType(.username)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .background(usernameFieldBackground)
                .overlay(usernameFieldBorder)
                .foregroundStyle(AppColors.primaryText)
                .focused($focusedField, equals: .username)
                .submitLabel(.go)
                .onSubmit
                {
                    viewModel.verifyUsername()
                }
            
            verifyUsernameButton
        }
    }
    
    // password reset form fields
    private var passwordResetView: some View
    {
        VStack(spacing: 20)
        {
            SecureField("New Password", text: $viewModel.newPassword)
                .textFieldStyle(.plain)
                .textContentType(.newPassword)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .background(passwordFieldBackground)
                .overlay(passwordFieldBorder)
                .foregroundStyle(AppColors.primaryText)
                .focused($focusedField, equals: .password)
                .submitLabel(.next)
                .onSubmit
                {
                    focusedField = .confirm
                }
                .onChange(of: viewModel.newPassword)
                { _, _ in
                    viewModel.updatePasswordValidation()
                }
            
            if let _result = viewModel.passwordValidation,
               !viewModel.newPassword.isEmpty
            {
                passwordStrengthIndicator(result: _result)
            }
            
            HStack(spacing: 4)
            {
                Text("Confirm Password")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity70)
                Text("*")
                    .font(.caption)
                    .foregroundStyle(AppColors.statusYellow)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            
            SecureField("Confirm Password", text: $viewModel.confirmPassword)
                .textFieldStyle(.plain)
                .textContentType(.newPassword)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .background(confirmFieldBackground)
                .overlay(confirmFieldBorder)
                .foregroundStyle(AppColors.primaryText)
                .focused($focusedField, equals: .confirm)
                .submitLabel(.go)
                .onSubmit
                {
                    viewModel.resetPassword()
                }
            
            resetPasswordButton
        }
    }
    
    // background for username text field
    private var usernameFieldBackground: some View
    {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(AppColors.cardBackground)
            .background(.ultraThinMaterial.opacity(0.12))
    }
    
    // border overlay for username text field
    private var usernameFieldBorder: some View
    {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(
                focusedField == .username
                    ? AppColors.accentColorSemi
                    : AppColors.cardBackgroundStrong,
                lineWidth: focusedField == .username ? 2 : 1
            )
            .animation(.easeInOut(duration: 0.2), value: focusedField)
    }
    
    // background for password text field
    private var passwordFieldBackground: some View
    {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(AppColors.cardBackground)
            .background(.ultraThinMaterial.opacity(0.12))
    }
    
    // border overlay for password text field
    private var passwordFieldBorder: some View
    {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(
                passwordBorderColor,
                lineWidth: focusedField == .password ? 2 : 1
            )
            .animation(.easeInOut(duration: 0.25), value: passwordBorderColor)
    }
    
    // background for confirm password text field
    private var confirmFieldBackground: some View
    {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(AppColors.cardBackground)
            .background(.ultraThinMaterial.opacity(0.12))
    }
    
    // border overlay for confirm password text field
    private var confirmFieldBorder: some View
    {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(
                confirmBorderColor,
                lineWidth: focusedField == .confirm ? 2 : 1
            )
            .animation(.easeInOut(duration: 0.25), value: confirmBorderColor)
    }
    
    // password strength indicator with progress bar
    private func passwordStrengthIndicator(
        result: PasswordValidationResult
    ) -> some View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            HStack(spacing: 8)
            {
                Text("Password Strength")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppColors.tertiaryText)
                
                Spacer()
                
                Text("\(result.score)/\(result.maxScore)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(passwordBorderColor)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            
            GeometryReader
            { _geometry in
                ZStack(alignment: .leading)
                {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(AppColors.borderColor)
                        .frame(height: 6)
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(passwordBorderColor)
                        .frame(
                            width: _geometry.size.width * (Double(result.score) / Double(result.maxScore)),
                            height: 6
                        )
                        .animation(.easeInOut(duration: 0.3), value: result.score)
                }
            }
            .frame(height: 6)
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            
            if !result.passed
            {
                VStack(alignment: .leading, spacing: 4)
                {
                    ForEach(
                        Array(result.failedMessages.enumerated()),
                        id: \.offset
                    )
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
                            value: result.failedMessages.count
                        )
                    }
                }
            }
        }
        .padding(.horizontal, 4)
        .transition(.opacity.combined(with: .move(edge: .top)))
        .animation(.easeInOut(duration: 0.4), value: passwordIssuesCount)
    }
    
    // verify username button with press animation
    private var verifyUsernameButton: some View
    {
        Button(action: { viewModel.verifyUsername() })
        {
            Text("Verify Username")
                .font(.system(size: 18, weight: .semibold))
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
            .spring(response: 0.25, dampingFraction: 0.8),
            value: isPressed
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in isPressed = false }
        )
    }
    
    // reset password button with press animation
    private var resetPasswordButton: some View
    {
        Button(action: { viewModel.resetPassword() })
        {
            Text("Reset Password")
                .font(.system(size: 18, weight: .semibold))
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
            .spring(response: 0.25, dampingFraction: 0.8),
            value: isPressed
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in isPressed = false }
        )
        .disabled(!(viewModel.passwordsMatch && viewModel.isPasswordStrongEnough))
        .opacity(
            (viewModel.passwordsMatch && viewModel.isPasswordStrongEnough)
                ? 1.0
                : 0.6
        )
    }
    
    // back to login button
    private var backToSignInButton: some View
    {
        Button(action:
        {
            withAnimation(.easeInOut(duration: 0.2))
            {
                currentScreen = .login
            }
        })
        {
            Text("Back to sign in")
                .font(.system(size: 16, weight: .semibold))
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
                    .stroke(AppColors.cardBackgroundStrong, lineWidth: 1)
                )
                .foregroundStyle(AppColors.textOpacity90)
        }
        .buttonStyle(.plain)
    }
    
    // main content card background
    private var contentCardBackground: some View
    {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(.ultraThinMaterial)
            .shadow(
                color: AppColors.textShadowColor,
                radius: 30,
                x: 0,
                y: 18
            )
    }
}
