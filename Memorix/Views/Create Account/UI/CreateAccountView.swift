import SwiftUI
import Foundation

struct CreateAccountView: View //OBJECTIVE UA-1.1
{
    @Binding var currentScreen: AppScreen

    @StateObject private var viewModel: CreateAccountVM = CreateAccountVM()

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
            return AppColours.statusGreen
        }

        if focusedField == .confirm
        {
            return AppColours.statusRed
        }

        return AppColours.cardBackgroundStrong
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

    private var passwordIssuesCount: Int
    {
        if let _result = viewModel.passwordValidation, !viewModel.password.isEmpty
        {
            return _result.passed ? 0 : _result.failedMessages.count
        }
        return 0
    }

    private var passwordBorderColor: Color
    {
        if viewModel.password.isEmpty
        {
            return AppColours.cardBackgroundStrong
        }

        if let _result = viewModel.passwordValidation
        {
            return passwordStrengthColor(result: _result)
        }

        return AppColours.cardBackgroundStrong
    }

    private var usernameBorderColor: Color
    {
        if viewModel.username.isEmpty
        {
            return AppColours.cardBackgroundStrong
        }

        if let _result = viewModel.usernameValidation
        {
            return _result.isValid ? AppColours.successColor : AppColours.errorColor
        }

        return AppColours.cardBackgroundStrong
    }

    private var recoveryCodeAlertMessage: String
    {
        let _baseMessage: String

        if viewModel.successMessage.isEmpty
        {
            _baseMessage = "Your account has been created successfully"
        }
        else
        {
            _baseMessage = viewModel.successMessage
        }

        if viewModel.recoveryCode.isEmpty
        {
            return _baseMessage
        }

        return _baseMessage + "\n\nRecovery code: " + viewModel.recoveryCode + "\n\nStore this code safely. It is needed to reset your password."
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

                        Image(systemName: "person.crop.circle.badge.plus")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                            .foregroundStyle(AppColours.textOpacity90)
                    }
                    .transition(.scale.combined(with: .opacity))

                    Text("Create account")
                        .font(.system(size: 38, weight: .bold, design: .default))
                        .foregroundStyle(AppColours.primaryText)
                }

                VStack(spacing: 14)
                {
                    TextField("Username", text: $viewModel.username)
                        .textFieldStyle(.plain)
                        .textContentType(.username)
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
                                .stroke(focusedField == .username ? AppColours.accentColorSemi : usernameBorderColor, lineWidth: focusedField == .username ? 2 : 1)
                                .animation(.easeInOut(duration: 0.25), value: usernameBorderColor)
                                .animation(.easeInOut(duration: 0.2), value: focusedField)
                        )
                        .foregroundStyle(AppColours.primaryText)
                        .focused($focusedField, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .password }
                        .onChange(of: viewModel.username) { _, _ in viewModel.updateUsernameValidation() }

                    if let _result = viewModel.usernameValidation, !viewModel.username.isEmpty
                    {
                        VStack(alignment: .leading, spacing: 8)
                        {
                            HStack(spacing: 8)
                            {
                                Text("Username Status")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColours.tertiaryText)

                                Spacer()

                                Text(_result.isValid ? "Valid" : "Invalid")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(usernameBorderColor)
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
                                        .fill(usernameBorderColor)
                                        .frame(width: _geometry.size.width * (_result.isValid ? 1.0 : 0.0), height: 6)
                                        .animation(.easeInOut(duration: 0.3), value: _result.isValid)
                                }
                            }
                            .frame(height: 6)
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))

                            if !_result.isValid
                            {
                                VStack(alignment: .leading, spacing: 4)
                                {
                                    if let _errorMessage = _result.errorMessage
                                    {
                                        HStack(alignment: .top, spacing: 6)
                                        {
                                            Image(systemName: "exclamationmark.circle")
                                                .foregroundStyle(AppColours.statusYellow)

                                            Text(_errorMessage)
                                                .font(.caption)
                                                .foregroundStyle(AppColours.textOpacity90)
                                        }
                                        .transition(.opacity.combined(with: .move(edge: .top)))
                                        .animation(.easeInOut(duration: 0.3), value: _result.errorMessage)
                                    }
                                }
                            }
                            else
                            {
                                HStack(alignment: .top, spacing: 6)
                                {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(AppColours.successColor)

                                    Text("Username is available")
                                        .font(.caption)
                                        .foregroundStyle(AppColours.successColor)
                                }
                                .transition(.opacity.combined(with: .move(edge: .top)))
                                .animation(.easeInOut(duration: 0.3), value: _result.isValid)
                            }
                        }
                        .padding(.horizontal, 4)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .animation(.easeInOut(duration: 0.4), value: viewModel.usernameValidation)
                    }

                    SecureField("Password", text: $viewModel.password)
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
                                .stroke(passwordBorderColor, lineWidth: focusedField == .password ? 2 : 1)
                                .animation(.easeInOut(duration: 0.25), value: passwordBorderColor)
                        )
                        .foregroundStyle(AppColours.primaryText)
                        .focused($focusedField, equals: .password)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .confirm }
                        .onChange(of: viewModel.password) { _, _ in viewModel.updatePasswordValidation() }

                    if let _result = viewModel.passwordValidation, !viewModel.password.isEmpty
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

                            if !_result.passed
                            {
                                VStack(alignment: .leading, spacing: 4)
                                {
                                    ForEach(Array(_result.failedMessages.enumerated()), id: \.offset)
                                    { _index, _msg in
                                        HStack(alignment: .top, spacing: 6)
                                        {
                                            Image(systemName: "exclamationmark.circle")
                                                .foregroundStyle(AppColours.statusYellow)

                                            Text(_msg)
                                                .font(.caption)
                                                .foregroundStyle(AppColours.textOpacity90)
                                        }
                                        .transition(.opacity.combined(with: .move(edge: .top)))
                                        .animation(.easeInOut(duration: 0.3).delay(Double(_index) * 0.1), value: _result.failedMessages.count)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .animation(.easeInOut(duration: 0.4), value: passwordIssuesCount)
                    }

                    SecureField("Confirm Password", text: $viewModel.confirmPassword)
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
                        .onSubmit { viewModel.createAccount() }
                }

                Button(action: { viewModel.createAccount() })
                {
                    Text("Create account")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .glassEffect(.regular.tint(AppColours.accentColor), in: .rect(cornerRadius: 14))
                        .foregroundStyle(AppColours.primaryText)
                }
                .buttonStyle(.plain)
                .scaleEffect(isPressed ? 0.98 : 1.0)
                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: isPressed)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in isPressed = true }
                        .onEnded { _ in isPressed = false }
                )
                .disabled(!(viewModel.isUsernameValid && viewModel.passwordsMatch && viewModel.isPasswordStrongEnough))
                .opacity((viewModel.isUsernameValid && viewModel.passwordsMatch && viewModel.isPasswordStrongEnough) ? 1.0 : 0.6)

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
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill(AppColours.cardBackgroundLight)
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .stroke(AppColours.cardBackgroundStrong, lineWidth: 1)
                        )
                        .foregroundStyle(AppColours.textOpacity90)
                }
                .buttonStyle(.plain)
            }
            .padding(28)
            .frame(maxWidth: 480)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(.ultraThinMaterial)
                    .shadow(color: AppColours.textShadowColor, radius: 30, x: 0, y: 18)
            )
            .padding(.horizontal, 28)
            .opacity(cardAppear ? 1 : 0)
            .offset(y: cardAppear ? 0 : 12)
            .animation(.easeOut(duration: 0.25), value: cardAppear)
            .animation(.easeInOut(duration: 0.35), value: passwordIssuesCount)
            .onAppear { cardAppear = true }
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
        .background(AppColours.background)
        .ignoresSafeArea()
        .alert("Unable to Create Account", isPresented: $viewModel.showError)
        {
            Button("OK", role: .cancel) { }
        }
        message:
        {
            Text(viewModel.errorMessage)
        }
        .alert("Save Recovery Code", isPresented: $viewModel.showSuccess)
        {
            Button("I Saved It")
            {
                withAnimation(.easeInOut)
                {
                    currentScreen = .login
                }
            }
        }
        message:
        {
            Text(recoveryCodeAlertMessage)
        }
    }
}
