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
    @FocusState private var isPasswordFocused: Bool
    
    var body: some View
    {
        VStack(spacing: 20)
        {
            // Header
            VStack(spacing: 8)
            {
                Image(systemName: isUnlocked ? "lock.open" : "lock")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(AppColors.accentColor)
                    .symbolEffect(.bounce, value: isUnlocked)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6), value: isUnlocked)
                
                Text(title)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColors.primaryText)
                
                Text(message)
                    .font(.body)
                    .foregroundStyle(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 24)
            
            // Password fields
            VStack(spacing: 16)
            {
                SecureField("Password", text: $password)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AppColors.cardBackgroundLight)
                            .glassEffect(.regular, in: .rect(cornerRadius: 12))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isPasswordFocused ? AppColors.accentColor : AppColors.borderColor, lineWidth: isPasswordFocused ? 2 : 1)
                    )
                    .focused($isPasswordFocused)
                    .onSubmit {
                        if isForUnlock || !confirmPassword.isEmpty
                        {
                            handleConfirm()
                        }
                        else
                        {
                            // Move focus to confirm password field
                        }
                    }
                
                if !isForUnlock
                {
                    SecureField("Confirm Password", text: $confirmPassword)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(AppColors.cardBackgroundLight)
                                .glassEffect(.regular, in: .rect(cornerRadius: 12))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                        .onSubmit {
                            handleConfirm()
                        }
                }
            }
            .padding(.horizontal, 24)
            
            // Error message
            if showError
            {
                HStack(spacing: 8)
                {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                }
                .padding(.horizontal, 24)
            }
            
            Spacer()
            
            // Buttons
            HStack(spacing: 12)
            {
                Button("Cancel")
                {
                    onCancel()
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.escape)
                
                Button(isForUnlock ? "Unlock" : "Lock")
                {
                    handleConfirm()
                }
                .buttonStyle(.borderedProminent)
                .disabled(password.isEmpty || (!isForUnlock && confirmPassword.isEmpty))
                .keyboardShortcut(.return)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .frame(width: 400, height: isForUnlock ? 280 : 360)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
                .shadow(color: AppColors.textShadowColor, radius: 20, x: 0, y: 12)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .onAppear
        {
            isPasswordFocused = true
        }
    }
    
    private func handleConfirm()
    {
        if isForUnlock
        {
            if password.isEmpty
            {
                showError = true
                errorMessage = "Password cannot be empty"
                return
            }
            
            // Verify password if verification closure provided
            if let verify = verifyPassword
            {
                if verify(password)
                {
                    // Password correct - animate unlock
                    animateUnlockThenConfirm()
                }
                else
                {
                    // Password incorrect - show error but don't dismiss
                    showError = true
                    errorMessage = "Incorrect password"
                    // Shake animation for error
                    withAnimation(.default.repeatCount(3, autoreverses: true)) {
                        // Trigger a visual shake
                    }
                }
            }
            else
            {
                // No verification closure, just confirm
                onConfirm(password)
            }
        }
        else
        {
            if password.isEmpty
            {
                showError = true
                errorMessage = "Password cannot be empty"
                return
            }
            if password != confirmPassword
            {
                showError = true
                errorMessage = "Passwords do not match"
                return
            }
            if password.count < 4
            {
                showError = true
                errorMessage = "Password must be at least 4 characters"
                return
            }
            showError = false
            onConfirm(password)
        }
    }
    
    private func animateUnlockThenConfirm()
    {
        // Animate to unlocked state
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
            isUnlocked = true
        }
        
        // Wait for animation, then confirm
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            onConfirm(password)
        }
    }
}

