import SwiftUI

struct PasswordPromptView: View //OBJECTIVE FS-2.1
{
    let title: String
    let message: String
    let isForUnlock: Bool
    let onConfirm: (String) -> Void
    let onCancel: () -> Void
    let verifyPassword: ((String) -> Bool)?

    init(title: String, message: String, isForUnlock: Bool, onConfirm: @escaping (String) -> Void, onCancel: @escaping () -> Void, verifyPassword: ((String) -> Bool)? = nil)
    {
        self.title = title
        self.message = message
        self.isForUnlock = isForUnlock
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        self.verifyPassword = verifyPassword
    }

    @State private var password: String = ""
    @State private var confirmPassword: String = ""
    @State private var passwordValidation: PasswordValidationResult? = nil
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    @State private var isUnlocked: Bool = false
    @State private var shakeOffset: CGFloat = 0

    @FocusState private var focusedField: Field?

    private let passwordValidator: PasswordValidaton = PasswordValidaton()

    private enum Field
    {
        case password
        case confirm
    }

    private var passwordsMatch: Bool
    {
        return !password.isEmpty && confirmPassword == password
    }

    private var isPasswordStrongEnough: Bool
    {
        return passwordValidation?.passed ?? false
    }

    private var passwordIssuesCount: Int
    {
        if let _result = passwordValidation, !password.isEmpty
        {
            return _result.passed ? 0 : _result.failedMessages.count
        }
        return 0
    }

    private func passwordStrengthColor(result: PasswordValidationResult) -> Color
    {
        let _ratio: Double = Double(result.score) / Double(result.maxScore)

        if result.passed
        {
            return AppColours.successColor
        }

        if _ratio >= 0.6
        {
            return AppColours.statusYellow
        }

        return AppColours.errorColor
    }

    private var passwordBorderColor: Color
    {
        if password.isEmpty
        {
            return AppColours.cardBackgroundStrong
        }

        if let _result = passwordValidation
        {
            return passwordStrengthColor(result: _result)
        }

        return AppColours.cardBackgroundStrong
    }

    private var confirmBorderColor: Color
    {
        if passwordsMatch && !confirmPassword.isEmpty
        {
            return AppColours.statusGreen
        }

        if focusedField == .confirm
        {
            return AppColours.statusRed
        }

        return AppColours.cardBackgroundStrong
    }

    private var unlockBorderColor: Color
    {
        if focusedField == .password
        {
            return AppColours.accentColor
        }

        return AppColours.cardBackgroundStrong
    }

    var body: some View
    {
        VStack(spacing: 24)
        {
            VStack(spacing: 12)
            {
                Image(systemName: isUnlocked ? "lock.open" : "lock")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(AppColours.accentColor)
                    .symbolEffect(.bounce, value: isUnlocked)
                    .scaleEffect(isUnlocked ? 1.1 : 1.0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6), value: isUnlocked)

                Text(title)
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColours.primaryText)

                Text(message)
                    .font(.callout)
                    .foregroundStyle(AppColours.textOpacity70)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }
            .padding(.top, 32)

            VStack(spacing: 16)
            {
                SecureField("Password", text: $password)
                    .textFieldStyle(.plain)
                    .textContentType(isForUnlock ? .password : .newPassword)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                            .fill(AppColours.cardBackground)
                            .background(.ultraThinMaterial.opacity(0.12))
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                            .stroke(isForUnlock ? unlockBorderColor : passwordBorderColor, lineWidth: focusedField == .password ? 2 : 1)
                            .animation(.easeInOut(duration: 0.25), value: isForUnlock ? unlockBorderColor : passwordBorderColor)
                    )
                    .foregroundStyle(AppColours.primaryText)
                    .focused($focusedField, equals: .password)
                    .submitLabel(isForUnlock ? .go : .next)
                    .onSubmit
                    {
                        if isForUnlock
                        {
                            handleConfirm()
                        }
                        else
                        {
                            focusedField = .confirm
                        }
                    }
                    .onChange(of: password)
                    { _, _ in
                        if !isForUnlock
                        {
                            passwordValidation = passwordValidator.validate(password: password)
                        }
                        showError = false
                    }

                if !isForUnlock, let _result = passwordValidation
                {
                    VStack(alignment: .leading, spacing: 8)
                    {
                        HStack(spacing: 8)
                        {
                            Text("Password Strength")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppColours.tertiaryText)

                            Spacer()

                            Text("\(_result.score)/\(_result.maxScore)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(passwordBorderColor)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))

                        GeometryReader
                        { _geometry in
                            ZStack(alignment: .leading)
                            {
                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                    .fill(AppColours.borderColor)
                                    .frame(height: 6)

                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                    .fill(passwordBorderColor)
                                    .frame(width: _geometry.size.width * (Double(_result.score) / Double(_result.maxScore)), height: 6)
                                    .animation(.easeInOut(duration: 0.3), value: _result.score)
                            }
                        }
                        .frame(height: 6)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))

                    }
                    .padding(.horizontal, 4)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .animation(.easeInOut(duration: 0.4), value: passwordIssuesCount)
                }

                if !isForUnlock
                {
                    SecureField("Confirm Password", text: $confirmPassword)
                        .textFieldStyle(.plain)
                        .textContentType(.newPassword)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .fill(AppColours.cardBackground)
                                .background(.ultraThinMaterial.opacity(0.12))
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .stroke(confirmBorderColor, lineWidth: focusedField == .confirm ? 2 : 1)
                                .animation(.easeInOut(duration: 0.25), value: confirmBorderColor)
                        )
                        .foregroundStyle(AppColours.primaryText)
                        .focused($focusedField, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit { handleConfirm() }
                }

                if showError && isForUnlock
                {
                    HStack(spacing: 8)
                    {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.subheadline)
                            .foregroundStyle(AppColours.errorColor)
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(AppColours.errorColor)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 10)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .fill(AppColours.errorBackground)
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                    .stroke(AppColours.errorColor.opacity(0.3), lineWidth: 1)
                            )
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            .padding(.horizontal, 24)
            .offset(x: shakeOffset)

            Spacer()

            HStack(spacing: 12)
            {
                Button(action: { onCancel() })
                {
                    Text("Cancel")
                        .font(.body.weight(.medium))
                        .foregroundStyle(AppColours.primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill(AppColours.cardBackgroundLight)
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                        .stroke(AppColours.borderColor, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape)

                Button(action: { handleConfirm() })
                {
                    Text(isForUnlock ? "Unlock" : "Lock")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppColours.primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .glassEffect(.regular.tint(AppColours.accentColor), in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(isForUnlock ? password.isEmpty : !(passwordsMatch && isPasswordStrongEnough))
                .opacity(isForUnlock ? (password.isEmpty ? 0.6 : 1.0) : ((passwordsMatch && isPasswordStrongEnough) ? 1.0 : 0.6))
                .keyboardShortcut(.return)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .frame(width: 420, height: isForUnlock ? 360 : 460)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColours.popupBackground)
                .shadow(color: AppColours.textShadowColor, radius: 24, x: 0, y: 16)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
        .onAppear
        {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1)
            {
                focusedField = .password
            }
            if !isForUnlock
            {
                passwordValidation = passwordValidator.validate(password: password)
            }
        }
        .animation(.default, value: showError)
    }

    private func handleConfirm()
    {
        if isForUnlock
        {
            if password.isEmpty
            {
                showError = true
                errorMessage = "Password cannot be empty"
                triggerShakeAnimation()
                return
            }

            if let _verify = verifyPassword
            {
                if _verify(password)
                {
                    showError = false
                    animateUnlockThenConfirm()
                }
                else
                {
                    showError = true
                    errorMessage = "Incorrect password"
                    triggerShakeAnimation()
                    password = ""
                }
            }
            else
            {
                showError = false
                onConfirm(password)
            }
        }
        else
        {
            if !passwordsMatch || !isPasswordStrongEnough
            {
                triggerShakeAnimation()
                return
            }

            showError = false
            onConfirm(password)
        }
    }

    private func triggerShakeAnimation()
    {
        withAnimation(.spring(response: 0.1, dampingFraction: 0.3).repeatCount(3, autoreverses: true))
        {
            shakeOffset = 10
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3)
        {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.7))
            {
                shakeOffset = 0
            }
        }
    }

    private func animateUnlockThenConfirm()
    {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6))
        {
            isUnlocked = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7)
        {
            onConfirm(password)
        }
    }
}
