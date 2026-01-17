// humanised

import SwiftUI

struct PasswordPromptView: View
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
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    @State private var isUnlocked: Bool = false
    @State private var shakeOffset: CGFloat = 0
    @FocusState private var isPasswordFocused: Bool
    @FocusState private var isConfirmPasswordFocused: Bool
    
    var body: some View
    {
        VStack(spacing: 24)
        {
            VStack(spacing: 12)
            {
                Image(systemName:
                    {
                        if isUnlocked
                        {
                            return "lock.open"
                        }
                        return "lock"
                    }()
                )
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(AppColors.accentColor)
                    .symbolEffect(.bounce, value: isUnlocked)
                    .scaleEffect(
                        {
                            if isUnlocked
                            {
                                return 1.1
                            }
                            return 1.0
                        }()
                    )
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
            
            VStack(spacing: 16)
            {
                VStack(alignment: .leading, spacing: 8)
                {
                    SecureField("Password", text: $password)
                        .textFieldStyle(.plain)
                        .padding(14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                .fill(.ultraThinMaterial)
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                .stroke(
                                    {
                                        let _color: Color
                                        if showError && password.isEmpty
                                        {
                                            _color = AppColors.errorColor
                                        }
                                        else if isPasswordFocused
                                        {
                                            _color = AppColors.accentColor
                                        }
                                        else
                                        {
                                            _color = AppColors.borderColor
                                        }
                                        return _color
                                    }(),
                                    lineWidth:
                                    {
                                        if isPasswordFocused
                                        {
                                            return 2
                                        }
                                        return 1
                                    }()
                                )
                        )
                            .focused($isPasswordFocused)
                        .scaleEffect(
                            {
                                if isPasswordFocused
                                {
                                    return 1.02
                                }
                                return 1.0
                            }()
                        )
                        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPasswordFocused)
                        .onSubmit
                        {
                            if isForUnlock || !confirmPassword.isEmpty
                            {
                                handleConfirm()
                            }
                            else if !isForUnlock
                            {
                                isConfirmPasswordFocused = true
                            }
                        }
                    
                    if showError && !isForUnlock && password.isEmpty
                    {
                        HStack(spacing: 6)
                        {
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
                
                if !isForUnlock
                {
                    VStack(alignment: .leading, spacing: 8)
                    {
                        SecureField("Confirm Password", text: $confirmPassword)
                            .textFieldStyle(.plain)
                            .padding(14)
                            .background(
                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                    .fill(AppColors.inputBackground)
                                    .glassEffect(.regular, in: .rect(cornerRadius: 12))
                            )
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                    .stroke(
                                        {
                                            let _color: Color
                                            if showError && (confirmPassword.isEmpty || password != confirmPassword)
                                            {
                                                _color = AppColors.errorColor
                                            }
                                            else if isConfirmPasswordFocused
                                            {
                                                _color = AppColors.accentColor
                                            }
                                            else
                                            {
                                                _color = AppColors.borderColor
                                            }
                                            return _color
                                        }(),
                                        lineWidth:
                                        {
                                            if isConfirmPasswordFocused
                                            {
                                                return 2
                                            }
                                            return 1
                                        }()
                                    )
                            )
                            .focused($isConfirmPasswordFocused)
                            .scaleEffect(
                                {
                                    if isConfirmPasswordFocused
                                    {
                                        return 1.02
                                    }
                                    return 1.0
                                }()
                            )
                            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isConfirmPasswordFocused)
                            .onSubmit
                            {
                                handleConfirm()
                            }
                        
                        // inline error message for confirm password field
                        if showError && (confirmPassword.isEmpty || password != confirmPassword)
                        {
                            HStack(spacing: 6)
                            {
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
                
                // error message for unlock (incorrect password)
                if showError && isForUnlock
                {
                    HStack(spacing: 8)
                    {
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
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(AppColors.errorBackground)
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                    .stroke(AppColors.errorColor.opacity(0.3), lineWidth: 1)
                            )
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            .padding(.horizontal, 24)
            .offset(x: shakeOffset)
            
            Spacer()
            
            // buttons - macOS native style
            HStack(spacing: 12)
            {
                // cancel button
                Button(action:
                {
                    onCancel()
                })
                {
                    Text("Cancel")
                        .font(.body.weight(.medium))
                        .foregroundStyle(AppColors.primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .fill(AppColors.cardBackgroundLight)
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .stroke(AppColors.borderColor, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape)
                
                // primary action button
                Button(action:
                {
                    handleConfirm()
                })
                {
                    Text(
                        {
                            if isForUnlock
                            {
                                return "Unlock"
                            }
                            return "Lock"
                        }()
                    )
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                .fill(
                                    {
                                        let _color: Color
                                        if password.isEmpty || (!isForUnlock && confirmPassword.isEmpty)
                                        {
                                            _color = AppColors.accentColor.opacity(0.5)
                                        }
                                        else
                                        {
                                            _color = AppColors.accentColor
                                        }
                                        return _color
                                    }()
                                )
                        )
                }
                .buttonStyle(.plain)
                .disabled(password.isEmpty || (!isForUnlock && confirmPassword.isEmpty))
                .keyboardShortcut(.return)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .frame(width: 400, height:
            {
                if isForUnlock
                {
                    return 320
                }
                return 400
            }()
        )
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColors.popupBackground)
                .shadow(color: AppColors.textShadowColor, radius: 24, x: 0, y: 16)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .onAppear
        {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1)
            {
                isPasswordFocused = true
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
            
            // verify password if verification closure provided
            if let _verify = verifyPassword
            {
                if _verify(password)
                {
                    // password correct - animate unlock
                    showError = false
                    animateUnlockThenConfirm()
                }
                else
                {
                    // password incorrect - show error with shake animation
                    showError = true
                    errorMessage = "Incorrect password"
                    triggerShakeAnimation()
                    password = "" // clear password on incorrect attempt
                }
            }
            else
            {
                // no verification closure, just confirm
                showError = false
                onConfirm(password)
            }
        }
        else
        {
            if password.isEmpty
            {
                showError = true
                errorMessage = "Password cannot be empty"
                triggerShakeAnimation()
                return
            }
            if password != confirmPassword
            {
                showError = true
                errorMessage = "Passwords do not match"
                triggerShakeAnimation()
                return
            }
            if password.count < 4
            {
                showError = true
                errorMessage = "Password must be at least 4 characters"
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
        // animate to unlocked state with enhanced animation
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6))
        {
            isUnlocked = true
        }
        
        // wait for animation to complete, then confirm
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7)
        {
            onConfirm(password)
        }
    }
}

