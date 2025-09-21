import SwiftUI
import SQLite3

class LoginScreenViewModel: ObservableObject {
    @Published var username: String = ""
    @Published var password: String = ""

    @Published var isLoggedIn: Bool = false
    @Published var showLoginError: Bool = false
    @Published var loginErrorMessage: String = ""

    func signIn() {
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPass = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedUser.isEmpty, !trimmedPass.isEmpty else {
            loginErrorMessage = "Please enter both username and password."
            showLoginError = true
            return
        }

        do {
            let exists = try checkCredentials(username: trimmedUser, password: trimmedPass)
            if exists {
                isLoggedIn = true
            } else {
                loginErrorMessage = "Invalid username or password."
                showLoginError = true
            }
        } catch {
            loginErrorMessage = "Couldn't check credentials.\n\n" + error.localizedDescription
            showLoginError = true
        }
    }

    private func checkCredentials(username: String, password: String) throws -> Bool {
        // Ensure database and schema are ready
        _ = try DatabaseManager.ensureDatabaseExists()

        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "LoginViewModel", code: 200, userInfo: [NSLocalizedDescriptionKey: "Failed to open database: \(message)"])
        }
        defer { if let db { sqlite3_close(db) } }

        // Simple SELECT using sqlite3_exec and a callback to capture the result.
        let safeUsername = username.replacingOccurrences(of: "'", with: "''")
        let safePassword = password.replacingOccurrences(of: "'", with: "''")
        let sql = "SELECT 1 FROM users WHERE username='\(safeUsername)' AND password='\(safePassword)' LIMIT 1;"

        var matchFound = false
        let callback: sqlite3_callback = { _, columnCount, _, _ in
            // If we get at least one row, credentials match
            if columnCount > 0 {
                // Set a flag via the context pointer (we'll capture it via closure)
            }
            return 0
        }

        // We can't mutate Swift variables from the C callback directly without bridging.
        // Instead, run a minimal prepare/step to check if any row exists, still keeping it simple.
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "LoginViewModel", code: 201, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare SELECT: \(message)"])
        }
        defer { sqlite3_finalize(stmt) }

        let stepResult = sqlite3_step(stmt)
        if stepResult == SQLITE_ROW {
            matchFound = true
        } else if stepResult == SQLITE_DONE {
            matchFound = false
        } else {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "LoginViewModel", code: 202, userInfo: [NSLocalizedDescriptionKey: "Failed to execute SELECT: \(message)"])
        }

        return matchFound
    }
}

struct LoginView: View {
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel = LoginScreenViewModel()

    @FocusState private var focusedField: Field?
    @State private var cardAppear: Bool = false
    @State private var isPressed: Bool = false

    private enum Field {
        case username
        case password
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: {
                    currentScreen = .welcome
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

                VStack(spacing: 14) {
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
                    .onSubmit {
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
                    .onSubmit {
                        viewModel.signIn()
                    }
                }

                Button(action: {
                    viewModel.signIn()
                }) {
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
                    onPress: {
                        isPressed = true
                    },
                    onRelease: {
                        isPressed = false
                    }
                )

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        currentScreen = .createAccount
                    }
                }) {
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
            .onAppear {
                cardAppear = true
            }
            .onChange(of: viewModel.isLoggedIn) { _, loggedIn in
                if loggedIn {
                    focusedField = nil
                    withAnimation(.easeInOut) {
                        currentScreen = .home
                    }
                }
            }

            Spacer(minLength: 48)
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
        .background(AppColors.background)
        .ignoresSafeArea()
        .alert(
            "Unable to Log In",
            isPresented: $viewModel.showLoginError
        ) {
            Button("OK", role: .cancel) {
            }
        } message: {
            Text(viewModel.loginErrorMessage)
        }
    }
}

fileprivate struct PressEvents: ViewModifier {
    let onPress: () -> Void
    let onRelease: () -> Void

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        onPress()
                    }
                    .onEnded { _ in
                        onRelease()
                    }
            )
    }
}

fileprivate extension View {
    func pressEvents(
        onPress: @escaping () -> Void,
        onRelease: @escaping () -> Void
    ) -> some View {
        self.modifier(
            PressEvents(
                onPress: onPress,
                onRelease: onRelease
            )
        )
    }
}

#Preview {
    StatefulPreviewWrapper(AppScreen.login) { binding in
        LoginView(currentScreen: binding)
    }
}

