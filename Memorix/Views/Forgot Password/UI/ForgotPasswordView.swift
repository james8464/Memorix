import SwiftUI

struct ForgotPasswordView: View
{
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel: ForgotPasswordViewModel = ForgotPasswordViewModel()
    @FocusState private var focusedField: Field?
    @State private var cardAppear: Bool = false
    @State private var isPressed: Bool = false

    private enum Field
    {
        case username
        case recoveryCode
        case password
        case confirm
    }

    private func fieldBackground() -> some View
    {
        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
            .fill(AppColors.cardBackground)
            .background(.ultraThinMaterial.opacity(0.12))
    }

    private func fieldBorder(color: Color, focused: Bool) -> some View
    {
        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
            .stroke(color, lineWidth: focused ? 2 : 1)
    }

    private func actionButton(_ title: String, disabled: Bool = false, action: @escaping () -> Void) -> some View
    {
        Button(action: action)
        {
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .glassEffect(.regular.tint(AppColors.accentColor), in: .rect(cornerRadius: 14))
                .foregroundStyle(AppColors.primaryText)
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.98 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: isPressed)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in isPressed = false }
        )
        .disabled(disabled)
        .opacity(disabled ? 0.6 : 1.0)
    }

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

    private var passwordIssuesCount: Int
    {
        guard let _result = viewModel.passwordValidation, !viewModel.newPassword.isEmpty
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
                    usernameVerificationView.transition(.opacity)
                }
                else
                {
                    passwordResetView.transition(.opacity)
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
            .onAppear { cardAppear = true }
            .onChange(of: viewModel.showSuccess)
            { _, shown in
                if !shown
                {
                    withAnimation(.easeInOut) { currentScreen = .login }
                }
            }

            Spacer(minLength: 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .ignoresSafeArea()
        .alert("Unable to Reset Password", isPresented: $viewModel.showError)
        {
            Button("OK", role: .cancel) { }
        }
        message:
        {
            Text(viewModel.errorMessage)
        }
        .alert("Password Reset", isPresented: $viewModel.showSuccess)
        {
            Button("OK")
            {
                withAnimation(.easeInOut) { currentScreen = .login }
            }
        }
        message:
        {
            Text(viewModel.successMessage)
        }
    }

    private var usernameVerificationView: some View
    {
        VStack(spacing: 20)
        {
            Text("Enter your username and recovery code to reset your password")
                .font(.subheadline)
                .foregroundStyle(AppColors.textOpacity70)
                .multilineTextAlignment(.center)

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
                .submitLabel(.next)
                .onSubmit { focusedField = .recoveryCode }

            TextField("Recovery code (123-456-789)", text: $viewModel.recoveryCode)
                .textFieldStyle(.plain)
                .textContentType(.oneTimeCode)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .background(recoveryCodeFieldBackground)
                .overlay(recoveryCodeFieldBorder)
                .foregroundStyle(AppColors.primaryText)
                .focused($focusedField, equals: .recoveryCode)
                .submitLabel(.go)
                .onSubmit { viewModel.verifyUsername() }

            verifyUsernameButton
        }
    }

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
                .onSubmit { focusedField = .confirm }
                .onChange(of: viewModel.newPassword) { _, _ in viewModel.updatePasswordValidation() }

            if let _result = viewModel.passwordValidation, !viewModel.newPassword.isEmpty
            {
                passwordStrengthIndicator(result: _result)
            }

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
                .onSubmit { viewModel.resetPassword() }

            resetPasswordButton
        }
    }

    private var usernameFieldBackground: some View { fieldBackground() }

    private var usernameFieldBorder: some View
    {
        fieldBorder(color: focusedField == .username ? AppColors.accentColorSemi : AppColors.cardBackgroundStrong, focused: focusedField == .username)
            .animation(.easeInOut(duration: 0.2), value: focusedField)
    }

    private var passwordFieldBackground: some View { fieldBackground() }

    private var passwordFieldBorder: some View
    {
        fieldBorder(color: passwordBorderColor, focused: focusedField == .password)
            .animation(.easeInOut(duration: 0.25), value: passwordBorderColor)
    }

    private var recoveryCodeFieldBackground: some View { fieldBackground() }

    private var recoveryCodeFieldBorder: some View
    {
        fieldBorder(color: focusedField == .recoveryCode ? AppColors.accentColorSemi : AppColors.cardBackgroundStrong, focused: focusedField == .recoveryCode)
            .animation(.easeInOut(duration: 0.2), value: focusedField)
    }

    private var confirmFieldBackground: some View { fieldBackground() }

    private var confirmFieldBorder: some View
    {
        fieldBorder(color: confirmBorderColor, focused: focusedField == .confirm)
            .animation(.easeInOut(duration: 0.25), value: confirmBorderColor)
    }

    private func passwordStrengthIndicator(result: PasswordValidationResult) -> some View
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
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .fill(AppColors.borderColor)
                        .frame(height: 6)

                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .fill(passwordBorderColor)
                        .frame(width: _geometry.size.width * (Double(result.score) / Double(result.maxScore)), height: 6)
                        .animation(.easeInOut(duration: 0.3), value: result.score)
                }
            }
            .frame(height: 6)
            .transition(.opacity.combined(with: .scale(scale: 0.95)))

            if !result.passed
            {
                VStack(alignment: .leading, spacing: 4)
                {
                    ForEach(Array(result.failedMessages.enumerated()), id: \.offset)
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
                        .animation(.easeInOut(duration: 0.3).delay(Double(_index) * 0.1), value: result.failedMessages.count)
                    }
                }
            }
        }
        .padding(.horizontal, 4)
        .transition(.opacity.combined(with: .move(edge: .top)))
        .animation(.easeInOut(duration: 0.4), value: passwordIssuesCount)
    }

    private var verifyUsernameButton: some View
    {
        actionButton("Verify Account", disabled: !viewModel.canVerifyIdentity) { viewModel.verifyUsername() }
    }

    private var resetPasswordButton: some View
    {
        actionButton("Reset Password", disabled: !(viewModel.passwordsMatch && viewModel.isPasswordStrongEnough))
        {
            viewModel.resetPassword()
        }
    }

    private var backToSignInButton: some View
    {
        Button(action:
        {
            withAnimation(.easeInOut(duration: 0.2)) { currentScreen = .login }
        })
        {
            Text("Back to sign in")
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                        .fill(AppColors.cardBackgroundLight)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.cardBackgroundStrong, lineWidth: 1)
                )
                .foregroundStyle(AppColors.textOpacity90)
        }
        .buttonStyle(.plain)
    }

    private var contentCardBackground: some View
    {
        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
            .fill(.ultraThinMaterial)
            .shadow(color: AppColors.textShadowColor, radius: 30, x: 0, y: 18)
    }
}
