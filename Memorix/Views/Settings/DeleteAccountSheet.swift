import SwiftUI

// MARK: - Delete Account Confirmation Sheet

struct DeleteAccountSheet: View
{
    @Binding var isPresented: Bool
    @Binding var currentScreen: AppScreen
    let onDelete: () -> Void
    
    @State private var _confirmationText: String = ""
    @State private var _isDeleting: Bool = false
    @State private var _showError: Bool = false
    @State private var _errorMessage: String = ""
    
    private let _requiredText = "delete"
    
    var body: some View
    {
        VStack(spacing: 24)
        {
            // Header
            VStack(spacing: 12)
            {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(AppColors.errorColor)
                
                Text("Delete Account")
                    .font(.title.weight(.bold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("This action cannot be undone")
                    .font(.headline)
                    .foregroundStyle(AppColors.errorColor)
            }
            
            // Warning Message
            VStack(spacing: 16)
            {
                Text("⚠️ WARNING ⚠️")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(AppColors.errorColor)
                
                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Deleting your account will permanently remove:")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppColors.primaryText)
                    
                    VStack(alignment: .leading, spacing: 4)
                    {
                        Text("• All your flashcard sets and cards")
                        Text("• Your study progress and statistics")
                        Text("• Your folders and organization")
                        Text("• Your search history and preferences")
                        Text("• All account data and settings")
                    }
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity80)
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(AppColors.errorColor.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppColors.errorColor.opacity(0.3), lineWidth: 1)
            )
            
            // Confirmation Input
            VStack(spacing: 12)
            {
                Text("To confirm deletion, type '\(_requiredText)' below:")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppColors.primaryText)
                
                TextField("Type '\(_requiredText)' to confirm", text: $_confirmationText)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
            }
            
            // Error Message
            if _showError
            {
                Text(_errorMessage)
                    .font(.caption)
                    .foregroundStyle(AppColors.errorColor)
                    .padding(.horizontal)
            }
            
            // Buttons
            HStack(spacing: 16)
            {
                Button("Cancel")
                {
                    isPresented = false
                }
                .buttonStyle(.bordered)
                .disabled(_isDeleting)
                
                Button("Delete Account")
                {
                    deleteAccount()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColors.errorColor)
                .disabled(!canDelete || _isDeleting)
            }
        }
        .padding(32)
        .background(AppColors.background)
        .frame(maxWidth: 500)
    }
    
    // MARK: - Computed Properties
    
    private var canDelete: Bool
    {
        return _confirmationText.lowercased() == _requiredText
    }
    
    // MARK: - Private Methods
    
    private func deleteAccount()
    {
        guard let _username = UserSession.currentUsername
        else
        {
            _errorMessage = "No current user found"
            _showError = true
            return
        }
        
        _isDeleting = true
        _showError = false
        
        AccountDeletionManager.deleteAccount(
            username: _username,
            onSuccess: {
                // Clear user session
                UserSession.setCurrentUsername(nil)
                
                // Clear login persistence file
                LoginPersistenceManager.shared.clearLoginState()
                
                // Navigate to welcome screen
                withAnimation(.easeInOut(duration: 0.3))
                {
                    currentScreen = .welcome
                }
                
                // Close the sheet
                isPresented = false
            },
            onError: { error in
                _errorMessage = error
                _showError = true
                _isDeleting = false
            }
        )
    }
}


