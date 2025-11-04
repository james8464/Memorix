import SwiftUI

/// A password prompt dialog for locking/unlocking items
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
            // Header with lock icon
            VStack(spacing: 12)
            {
                Image(systemName: isUnlocked ? "lock.open" : "lock")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(isUnlocked ? AppColors.accentColor : AppColors.accentColor)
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
            
            // Password fields with error state
            VStack(spacing: 16)
            {
                VStack(alignment: .leading, spacing: 8)
                {
                    SecureField("Password", text: $password)
                        .textFieldStyle(.plain)
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(AppColors.inputBackground)
                                .glassEffect(.regular, in: .rect(cornerRadius: 12))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(
                                    showError && password.isEmpty ? AppColors.errorColor : 
                                    (isPasswordFocused ? AppColors.accentColor : AppColors.borderColor),
                                    lineWidth: isPasswordFocused ? 2 : 1
                                )
                        )
                        .focused($isPasswordFocused)
                        .scaleEffect(isPasswordFocused ? 1.02 : 1.0)
                        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPasswordFocused)
                        .onSubmit {
                            if isForUnlock || !confirmPassword.isEmpty
                            {
                                handleConfirm()
                            }
                            else if !isForUnlock
                            {
                                isConfirmPasswordFocused = true
                            }
                        }
                    
                    // Inline error message for password field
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
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(AppColors.inputBackground)
                                    .glassEffect(.regular, in: .rect(cornerRadius: 12))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(
                                        showError && (confirmPassword.isEmpty || password != confirmPassword) ? AppColors.errorColor :
                                        (isConfirmPasswordFocused ? AppColors.accentColor : AppColors.borderColor),
                                        lineWidth: isConfirmPasswordFocused ? 2 : 1
                                    )
                            )
                            .focused($isConfirmPasswordFocused)
                            .scaleEffect(isConfirmPasswordFocused ? 1.02 : 1.0)
                            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isConfirmPasswordFocused)
                            .onSubmit {
                                handleConfirm()
                            }
                        
                        // Inline error message for confirm password field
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
                
                // Error message for unlock (incorrect password)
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
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(AppColors.errorBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(AppColors.errorColor.opacity(0.3), lineWidth: 1)
                            )
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            .padding(.horizontal, 24)
            .offset(x: shakeOffset)
            
            Spacer()
            
            // Buttons - macOS native style
            HStack(spacing: 12)
            {
                // Cancel button
                Button(action: {
                    onCancel()
                })
                {
                    Text("Cancel")
                        .font(.body.weight(.medium))
                        .foregroundStyle(AppColors.primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(AppColors.cardBackgroundLight)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(AppColors.borderColor, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape)
                
                // Primary action button
                Button(action: {
                    handleConfirm()
                })
                {
                    Text(isForUnlock ? "Unlock" : "Lock")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(
                                    password.isEmpty || (!isForUnlock && confirmPassword.isEmpty) ?
                                    AppColors.accentColor.opacity(0.5) :
                                    AppColors.accentColor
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
        .frame(width: 400, height: isForUnlock ? 320 : 400)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .shadow(color: AppColors.textShadowColor, radius: 24, x: 0, y: 16)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .onAppear
        {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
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
            
            // Verify password if verification closure provided
            if let verify = verifyPassword
            {
                if verify(password)
                {
                    // Password correct - animate unlock
                    showError = false
                    animateUnlockThenConfirm()
                }
                else
                {
                    // Password incorrect - show error with shake animation
                    showError = true
                    errorMessage = "Incorrect password"
                    triggerShakeAnimation()
                    password = "" // Clear password on incorrect attempt
                }
            }
            else
            {
                // No verification closure, just confirm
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
        withAnimation(.spring(response: 0.1, dampingFraction: 0.3).repeatCount(3, autoreverses: true)) {
            shakeOffset = 10
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                shakeOffset = 0
            }
        }
    }
    
    private func animateUnlockThenConfirm()
    {
        // Animate to unlocked state with enhanced animation
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
            isUnlocked = true
        }
        
        // Wait for animation to complete, then confirm
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            onConfirm(password)
        }
    }
}

