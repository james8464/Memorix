// Initialization & properties
import SwiftUI
import SQLite3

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
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPass = password.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedConfirm = confirmPassword.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedUser.isEmpty || trimmedPass.isEmpty || trimmedConfirm.isEmpty
        {
            errorMessage = "Please fill in all fields"
            Sound.error()
            showError = true
            return
        }
        if trimmedPass != trimmedConfirm
        {
            errorMessage = "Passwords do not match"
            Sound.error()
            showError = true
            return
        }
        if trimmedUser.contains(":") || trimmedUser.contains("\n") || trimmedUser.contains("\r")
        {
            errorMessage = "Username cannot contain ':' or newlines"
            Sound.error()
            showError = true
            return
        }
        let validation = passwordValidator.validate(password: trimmedPass)
        passwordValidation = validation
        if !validation.passed
        {
            let bullets = validation.failedMessages.map { "• \($0)" }.joined(separator: "\n")
            errorMessage = "Password is not strong enough\n\n\(bullets)"
            Sound.error()
            showError = true
            return
        }
        do
        {
            try insertUser(username: trimmedUser, password: trimmedPass)
        }
        catch
        {
            errorMessage = "Couldn't save credentials to database\n\n" + error.localizedDescription
            Sound.error()
            showError = true
            return
        }
        do
        {
            try DatabaseManager.ensureUserFolderExists(username: trimmedUser)
        }
        catch
        {
            errorMessage = "Account created, but failed to create user folder: \(error.localizedDescription)"
            Sound.error()
            showError = true
            return
        }
        didCreate = true
        successMessage = "Your account for " + trimmedUser + " has been created successfully"
        Sound.createAccount()
        showSuccess = true
        username = ""
        password = ""
        confirmPassword = ""
        passwordValidation = nil
    }

    // inserts a new user into the database
    private func insertUser(username: String, password: String) throws
    {
        _ = try DatabaseManager.ensureDatabaseExists()
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK
        {
            let cmsg = sqlite3_errmsg(db)
            let message: String
            if let cmsg = cmsg
            {
                message = String(cString: cmsg)
            }
            else
            {
                message = "Unknown database open error"
            }
            throw NSError(domain: "CreateAccountVM", code: 100, userInfo: [NSLocalizedDescriptionKey: "Failed to open database: \(message)"])
        }
        defer
        {
            if let dbPointer = db
            {
                sqlite3_close(dbPointer)
            }
        }
        let safeUsername = username.replacingOccurrences(of: "'", with: "''")
        let safePassword = password.replacingOccurrences(of: "'", with: "''")
        let sql = "INSERT INTO users (username, password) VALUES ('\(safeUsername)', '\(safePassword)');"
        var errMsg: UnsafeMutablePointer<Int8>? = nil
        let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK
        {
            let message: String
            if let err = errMsg
            {
                message = String(cString: err)
                sqlite3_free(errMsg)
            }
            else if let dbPointer = db
            {
                if let dbErr = sqlite3_errmsg(dbPointer)
                {
                    message = String(cString: dbErr)
                }
                else
                {
                    message = "Unknown SQLite error"
                }
            }
            else
            {
                message = "Unknown SQLite error"
            }
            throw NSError(domain: "CreateAccountVM", code: Int(rc), userInfo: [NSLocalizedDescriptionKey: "Failed to insert user: \(message)"])
        }
    }
}

// Main body
struct CreateAccountView: View {
    @Binding var currentScreen: AppScreen

    @StateObject private var viewModel = CreateAccountVM()

    @FocusState private var focusedField: Field?
    @State private var cardAppear: Bool = false
    @State private var isPressed: Bool = false

    private enum Field {
        case username
        case password
        case confirm
    }

    private var confirmBorderColor: Color {
        if viewModel.passwordsMatch {
            return Color.green.opacity(0.7)
        }
        if focusedField == .confirm {
            return Color.red.opacity(0.7)
        }
        return Color.white.opacity(0.12)
    }

    private func passwordStrengthColor(result: PasswordValidationResult) -> Color {
        let ratio = Double(result.score) / Double(result.maxScore)
        if result.passed { return Color.green }
        if ratio >= 0.6 { return Color.yellow }
        return Color.red
    }
    
    private var passwordIssuesCount: Int {
        if let result = viewModel.passwordValidation, !viewModel.password.isEmpty {
            return result.passed ? 0 : result.failedMessages.count
        }
        return 0
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        currentScreen = .login
                    }
                }) {
                    Label("Back", systemImage: "chevron.left")
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.top)
            .padding(.horizontal)

            Spacer(minLength: 32)

            VStack(spacing: 28) {
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .frame(width: 88, height: 88)
                            .glassEffect(.regular.interactive(), in: .circle)
                        Image(systemName: "person.crop.circle.badge.plus")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                            .foregroundStyle(Color.white.opacity(0.9))
                    }
                    .transition(.scale.combined(with: .opacity))

                    Text("Create account")
                        .font(.system(size: 38, weight: .bold, design: .default))
                        .foregroundStyle(Color.white)
                }

                VStack(spacing: 14) {
                    TextField("Username", text: $viewModel.username)
                        .textFieldStyle(.plain)
                        .textContentType(.username)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(0.04))
                                .background(
                                    .ultraThinMaterial.opacity(0.12)
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    focusedField == .username
                                        ? Color.accentColor.opacity(0.5)
                                        : Color.white.opacity(0.12),
                                    lineWidth: focusedField == .username ? 2 : 1
                                )
                                .animation(
                                    .easeInOut(duration: 0.2),
                                    value: focusedField
                                )
                        )
                        .foregroundStyle(Color.white)
                        .focused($focusedField, equals: .username)
                        .submitLabel(.next)
                        .onSubmit {
                            focusedField = .password
                        }

                    SecureField("Password", text: $viewModel.password)
                        .textFieldStyle(.plain)
                        .textContentType(.newPassword)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(0.04))
                                .background(
                                    .ultraThinMaterial.opacity(0.12)
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    focusedField == .password
                                        ? Color.accentColor.opacity(0.5)
                                        : Color.white.opacity(0.12),
                                    lineWidth: focusedField == .password ? 2 : 1
                                )
                                .animation(
                                    .easeInOut(duration: 0.2),
                                    value: focusedField
                                )
                        )
                        .foregroundStyle(Color.white)
                        .focused($focusedField, equals: .password)
                        .submitLabel(.next)
                        .onSubmit {
                            focusedField = .confirm
                        }
                        .onChange(of: viewModel.password) { _, _ in
                            viewModel.updatePasswordValidation()
                        }

                    if let result = viewModel.passwordValidation, !viewModel.password.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                ProgressView(value: Double(result.score), total: Double(result.maxScore))
                                    .tint(passwordStrengthColor(result: result))
                                Text("Strength: \(result.score)/\(result.maxScore)")
                                    .font(.caption)
                                    .foregroundStyle(Color.white.opacity(0.85))
                            }
                            if !result.passed {
                                VStack(alignment: .leading, spacing: 4) {
                                    ForEach(result.failedMessages, id: \.self) { msg in
                                        HStack(alignment: .top, spacing: 6) {
                                            Image(systemName: "exclamationmark.circle")
                                                .foregroundStyle(Color.yellow)
                                            Text(msg)
                                                .font(.caption)
                                                .foregroundStyle(Color.white.opacity(0.9))
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .animation(.easeInOut(duration: 0.35), value: passwordIssuesCount)
                    }

                    SecureField("Confirm Password", text: $viewModel.confirmPassword)
                        .textFieldStyle(.plain)
                        .textContentType(.newPassword)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(0.04))
                                .background(
                                    .ultraThinMaterial.opacity(0.12)
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    confirmBorderColor,
                                    lineWidth: focusedField == .confirm ? 2 : 1
                                )
                                .animation(
                                    .easeInOut(duration: 0.25),
                                    value: confirmBorderColor
                                )
                        )
                        .foregroundStyle(Color.white)
                        .focused($focusedField, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit {
                            viewModel.createAccount()
                        }
                }

                Button(action: {
                    viewModel.createAccount()
                }) {
                    Text("Create account")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .glassEffect(
                            .regular.tint(Color.accentColor),
                            in: .rect(cornerRadius: 14)
                        )
                        .foregroundStyle(Color.white)
                }
                .buttonStyle(.plain)
                .scaleEffect(isPressed ? 0.98 : 1.0)
                .animation(
                    .spring(response: 0.25, dampingFraction: 0.8),
                    value: isPressed
                )
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            isPressed = true
                        }
                        .onEnded { _ in
                            isPressed = false
                        }
                )
                .disabled(!(viewModel.passwordsMatch && viewModel.isPasswordStrongEnough))
                .opacity((viewModel.passwordsMatch && viewModel.isPasswordStrongEnough) ? 1.0 : 0.6)

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        currentScreen = .login
                    }
                }) {
                    Text("Back to sign in")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(0.06))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    Color.white.opacity(0.12),
                                    lineWidth: 1
                                )
                        )
                        .foregroundStyle(Color.white.opacity(0.9))
                }
                .buttonStyle(.plain)
            }
            .padding(28)
            .frame(maxWidth: 480)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 24)
                    )
                    .shadow(
                        color: Color.black.opacity(0.35),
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
            .onAppear {
                cardAppear = true
            }
            .onChange(of: viewModel.showSuccess) { _, shown in
                if !shown {
                    withAnimation(.easeInOut) {
                        currentScreen = .login
                    }
                }
            }

            Spacer(minLength: 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .ignoresSafeArea()
        .alert("Unable to Create Account", isPresented: $viewModel.showError) {
            Button("OK", role: .cancel) {
            }
        } message: {
            Text(viewModel.errorMessage)
        }
        .alert("Account Created", isPresented: $viewModel.showSuccess) {
            Button("OK") {
                withAnimation(.easeInOut) {
                    currentScreen = .login
                }
            }
        } message: {
            if viewModel.successMessage.isEmpty {
                Text("Your account has been created successfully.")
            } else {
                Text(viewModel.successMessage)
            }
        }
    }
}

#Preview {
    StatefulPreviewWrapper(AppScreen.createAccount) { binding in
        CreateAccountView(currentScreen: binding)
    }
}

