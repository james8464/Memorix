import SwiftUI

struct PasswordPromptView: View {
    let title: String
    let message: String
    let isForUnlock: Bool
    let onConfirm: (String) -> Void
    let onCancel: () -> Void
    let verifyPassword: ((String) -> Bool)?

    init(title: String, message: String, isForUnlock: Bool, onConfirm: @escaping (String) -> Void, onCancel: @escaping () -> Void, verifyPassword: ((String) -> Bool)? = nil) {
        self.title = title
        self.message = message
        self.isForUnlock = isForUnlock
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        self.verifyPassword = verifyPassword
    }

    @State private var password: String = ""
    @State private var confirmPassword: String = ""
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    @State private var isUnlocked: Bool = false 
    @State private var shakeOffset: CGFloat = 0
    @FocusState private var isPasswordFocused: Bool
    @FocusState private var isConfirmPasswordFocused: Bool
    
    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 12) {
                Image(systemName: isUnlocked ? "lock.open" : "lock")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(AppColors.accentColor)
                    .symbolEffect(.bounce, value: isUnlocked)
                    .scaleEffect(isUnlocked ? 1.1 : 1.0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6), value: isUnlocked)

                Text(title)
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColors.primaryText)

                Text(message)
                    .font(.callout)
                    .foregroundStyle(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }
            .padding(.top, 32)
            
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    SecureField("Password", text: $password)
                        .textFieldStyle(.plain)
                        .padding(14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .fill(.ultraThinMaterial)
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .stroke(
                                    showError && password.isEmpty ? AppColors.errorColor : isPasswordFocused ? AppColors.accentColor : AppColors.borderColor,
                                    lineWidth: isPasswordFocused ? 2 : 1
                                )
                        )
                        .focused($isPasswordFocused)
                        .scaleEffect(isPasswordFocused ? 1.02 : 1.0)
                        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPasswordFocused)
                        .onSubmit {
                            if isForUnlock || !confirmPassword.isEmpty {
                                handleConfirm()
                            } else if !isForUnlock {
                                isConfirmPasswordFocused = true
                            }
                        }

                    if showError && !isForUnlock && password.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(AppColors.errorColor)
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(AppColors.errorColor)
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                
                if !isForUnlock {
                    VStack(alignment: .leading, spacing: 8) {
                        SecureField("Confirm Password", text: $confirmPassword)
                            .textFieldStyle(.plain)
                            .padding(14)
                            .background(
                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                    .fill(AppColors.inputBackground)
                                    .glassEffect(.regular, in: .rect(cornerRadius: 12))
                            )
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                    .stroke(
                                        showError && (confirmPassword.isEmpty || password != confirmPassword) ? AppColors.errorColor : isConfirmPasswordFocused ? AppColors.accentColor : AppColors.borderColor,
                                        lineWidth: isConfirmPasswordFocused ? 2 : 1
                                    )
                            )
                            .focused($isConfirmPasswordFocused)
                            .scaleEffect(isConfirmPasswordFocused ? 1.02 : 1.0)
                            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isConfirmPasswordFocused)
                            .onSubmit { handleConfirm() }

                        if showError && (confirmPassword.isEmpty || password != confirmPassword) {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(AppColors.errorColor)
                                Text(errorMessage)
                                    .font(.caption)
                                    .foregroundStyle(AppColors.errorColor)
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }
                
                if showError && isForUnlock {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.subheadline)
                            .foregroundStyle(AppColors.errorColor)
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.errorColor)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 10)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .fill(AppColors.errorBackground)
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                    .stroke(AppColors.errorColor.opacity(0.3), lineWidth: 1)
                            )
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            .padding(.horizontal, 24)
            .offset(x: shakeOffset)

            Spacer()

            HStack(spacing: 12) {
                Button(action: { onCancel() }) {
                    Text("Cancel")
                        .font(.body.weight(.medium))
                        .foregroundStyle(AppColors.primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill(AppColors.cardBackgroundLight)
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                        .stroke(AppColors.borderColor, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape)

                Button(action: { handleConfirm() }) {
                    Text(isForUnlock ? "Unlock" : "Lock")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .fill(password.isEmpty || (!isForUnlock && confirmPassword.isEmpty) ? AppColors.accentColor.opacity(0.5) : AppColors.accentColor)
                        )
                }
                .buttonStyle(.plain)
                .disabled(password.isEmpty || (!isForUnlock && confirmPassword.isEmpty))
                .keyboardShortcut(.return)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .frame(width: 400, height: isForUnlock ? 320 : 400)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColors.popupBackground)
                .shadow(color: AppColors.textShadowColor, radius: 24, x: 0, y: 16)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isPasswordFocused = true
            }
        }
        .animation(.default, value: showError)
    }
    
    private func handleConfirm() {
        if isForUnlock {
            if password.isEmpty {
                showError = true
                errorMessage = "Password cannot be empty"
                triggerShakeAnimation()
                return
            }

            if let verify = verifyPassword {
                if verify(password) {
                    showError = false
                    animateUnlockThenConfirm()
                } else {
                    showError = true
                    errorMessage = "Incorrect password"
                    triggerShakeAnimation()
                    password = ""
                }
            } else {
                showError = false
                onConfirm(password)
            }
        } else {
            if password.isEmpty {
                showError = true
                errorMessage = "Password cannot be empty"
                triggerShakeAnimation()
                return
            }
            if password != confirmPassword {
                showError = true
                errorMessage = "Passwords do not match"
                triggerShakeAnimation()
                return
            }
            if password.count < 4 {
                showError = true
                errorMessage = "Password must be at least 4 characters"
                triggerShakeAnimation()
                return
            }
            showError = false
            onConfirm(password)
        }
    }
    
    private func triggerShakeAnimation() {
        withAnimation(.spring(response: 0.1, dampingFraction: 0.3).repeatCount(3, autoreverses: true)) {
            shakeOffset = 10
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                shakeOffset = 0
            }
        }
    }

    private func animateUnlockThenConfirm() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
            isUnlocked = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            onConfirm(password)
        }
    }
}

