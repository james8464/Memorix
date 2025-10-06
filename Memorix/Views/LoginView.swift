import SwiftUI
import SQLite3

// view model for login screen logic
class LoginScreenViewModel: ObservableObject
{
    @Published var username: String = ""
    @Published var password: String = ""
    @Published var isLoggedIn: Bool = false
    @Published var showLoginError: Bool = false
    @Published var loginErrorMessage: String = ""

    // attempts to sign in with the entered credentials
    func signIn()
    {
        let _trimmedUser = username
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let _trimmedPass = password
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !_trimmedUser.isEmpty, !_trimmedPass.isEmpty else
        {
            loginErrorMessage = "Please enter both username and password"
            Sound.error()
            showLoginError = true
            return
        }
        do
        {
            let _exists = try checkCredentials(
                username: _trimmedUser,
                password: _trimmedPass
            )
            if _exists
            {
                UserSession.setCurrentUsername(_trimmedUser)
                isLoggedIn = true
            }
            else
            {
                loginErrorMessage = "Invalid username or password"
                Sound.error()
                showLoginError = true
            }
        }
        catch
        {
            loginErrorMessage =
            "Couldn't check credentials\n\n" + error.localizedDescription
            Sound.error()
            showLoginError = true
        }
    }

    // checks the supplied credentials against the database
    private func checkCredentials(
        username: String,
        password: String
    ) throws -> Bool
    {
        _ = try DatabaseManager.ensureDatabaseExists()
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(_db))
            throw NSError(
                domain: "LoginViewModel",
                code: 200,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Failed to open database: \(_message)"
                ]
            )
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }

        // select the stored salted password hash for this username
        let _safeUsername = username
            .replacingOccurrences(of: "'", with: "''")
        let _sql = "SELECT password FROM users WHERE username='\(_safeUsername)' LIMIT 1;"
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(_db))
            throw NSError(
                domain: "LoginViewModel",
                code: 201,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Failed to prepare SELECT: \(_message)"
                ]
            )
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }

        let _stepResult = sqlite3_step(_stmt)
        if _stepResult == SQLITE_ROW
        {
            if let _cStr = sqlite3_column_text(_stmt, 0)
            {
                let _storedHash = String(cString: _cStr)
                return PasswordHash.verify(
                    password: password,
                    stored: _storedHash
                )
            }
            else
            {
                return false
            }
        }
        else if _stepResult == SQLITE_DONE
        {
            return false
        }
        else
        {
            let _message = String(cString: sqlite3_errmsg(_db))
            throw NSError(
                domain: "LoginViewModel",
                code: 202,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Failed to execute SELECT: \(_message)"
                ]
            )
        }
    }
}

// main login screen view
struct LoginView: View
{
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel = LoginScreenViewModel()
    @FocusState private var focusedField: Field?
    @State private var cardAppear: Bool = false
    @State private var isPressed: Bool = false

    private enum Field
    {
        case username
        case password
    }

    // renders the login screen view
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
                            .frame(width: 88, height: 88)
                            .glassEffect(
                                .regular.interactive(),
                                in: .circle
                            )
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                            .foregroundStyle(Color.white.opacity(0.9))
                    }
                    .transition(
                        .scale
                        .combined(with: .opacity)
                    )
                    Text("Sign in")
                        .font(
                            .system(
                                size: 38,
                                weight: .bold,
                                design: .default
                            )
                        )
                        .foregroundStyle(Color.white)
                }
                VStack(spacing: 14)
                {
                    TextField(
                        "Username",
                        text: $viewModel.username
                    )
                    .textFieldStyle(.plain)
                    .textContentType(.username)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
                        .fill(Color.white.opacity(0.04))
                        .background(
                            .ultraThinMaterial.opacity(0.12)
                        )
                    )
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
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
                    .onSubmit
                    {
                        focusedField = .password
                    }
                    SecureField(
                        "Password",
                        text: $viewModel.password
                    )
                    .textFieldStyle(.plain)
                    .textContentType(.password)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
                        .fill(Color.white.opacity(0.04))
                        .background(
                            .ultraThinMaterial.opacity(0.12)
                        )
                    )
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: 14,
                            style: .continuous
                        )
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
                    .submitLabel(.go)
                    .onSubmit
                    {
                        viewModel.signIn()
                    }
                }
                Button
                {
                    viewModel.signIn()
                }
                label:
                {
                    Text("Sign in")
                        .font(
                            .system(
                                size: 18,
                                weight: .semibold
                            )
                        )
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
                    .spring(
                        response: 0.25,
                        dampingFraction: 0.8
                    ),
                    value: isPressed
                )
                .pressEvents(
                    onPress: { isPressed = true },
                    onRelease: { isPressed = false }
                )
                Button
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        currentScreen = .createAccount
                    }
                }
                label:
                {
                    Text("Create account")
                        .font(
                            .system(
                                size: 16,
                                weight: .semibold
                            )
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(
                                cornerRadius: 14,
                                style: .continuous
                            )
                            .fill(Color.white.opacity(0.06))
                        )
                        .overlay(
                            RoundedRectangle(
                                cornerRadius: 14,
                                style: .continuous
                            )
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
                RoundedRectangle(
                    cornerRadius: 24,
                    style: .continuous
                )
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
            .onAppear
            {
                cardAppear = true
            }
            .onChange(of: viewModel.isLoggedIn)
            { _, loggedIn in
                if loggedIn
                {
                    focusedField = nil
                    withAnimation(.easeInOut)
                    {
                        currentScreen = .home
                    }
                }
            }
            Spacer(minLength: 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .ignoresSafeArea()
        .alert(
            "Unable to Log In",
            isPresented: $viewModel.showLoginError
        )
        {
            Button("OK", role: .cancel)
            {
            }
        }
        message:
        {
            Text(viewModel.loginErrorMessage)
        }
    }
}

// view modifier for press events
fileprivate struct PressEvents: ViewModifier
{
    let onPress: () -> Void
    let onRelease: () -> Void

    // adds press events that fire on press and release gestures
    func body(content: Content) -> some View
    {
        content
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in onPress() }
                    .onEnded { _ in onRelease() }
            )
    }
}

// extension for adding press events to views
fileprivate extension View
{
    // attaches press event handlers to any view
    func pressEvents(
        onPress: @escaping () -> Void,
        onRelease: @escaping () -> Void
    ) -> some View
    {
        self.modifier(
            PressEvents(
                onPress: onPress,
                onRelease: onRelease
            )
        )
    }
}

#Preview
{
    StatefulPreviewWrapper(AppScreen.login)
    { binding in
        LoginView(currentScreen: binding)
    }
}
