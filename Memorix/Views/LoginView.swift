import SwiftUI

struct LoginView: View {
    @Binding var currentScreen: AppScreen

    @State private var username: String = ""
    @State private var password: String = ""
    @State private var isLoggedIn: Bool = false
    @State private var showLoginError: Bool = false
    @State private var loginErrorMessage: String = ""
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
                        text: $username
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
                        text: $password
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
                        performSignIn()
                    }
                }

                Button(action: {
                    performSignIn()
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
            isPresented: $showLoginError
        ) {
            Button("OK", role: .cancel) {
            }
        } message: {
            Text(loginErrorMessage)
        }
    }

    private func performSignIn() {
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPass = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedUser.isEmpty, !trimmedPass.isEmpty else {
            loginErrorMessage = "Please enter both a username and a password."
            showLoginError = true
            return
        }

        do {
            let credentials = try loadCredentials()
            if let storedPass = credentials[trimmedUser], storedPass == trimmedPass {
                isLoggedIn = true
                focusedField = nil
                withAnimation(.easeInOut) {
                    currentScreen = .home
                }
            } else {
                loginErrorMessage = "Incorrect username or password."
                showLoginError = true
            }
        } catch {
            loginErrorMessage = "Could not read credentials file.\n\n\(error.localizedDescription)"
            showLoginError = true
        }
    }

    private func credentialsFileURL() -> URL {
        let fileManager = FileManager.default
        let appSupport = fileManager.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        let memorixDir = appSupport.appendingPathComponent(
            "Memorix",
            isDirectory: true
        )
        if !fileManager.fileExists(atPath: memorixDir.path) {
            try? fileManager.createDirectory(
                at: memorixDir,
                withIntermediateDirectories: true,
                attributes: nil
            )
        }
        return memorixDir.appendingPathComponent("Credentials.txt")
    }

    private func loadCredentials() throws -> [String: String] {
        let url = credentialsFileURL()
        let data = try Data(contentsOf: url)
        guard let raw = String(data: data, encoding: .utf8) else {
            throw NSError(
                domain: "LoginView",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey: "Unable to decode credentials file as UTF-8."
                ]
            )
        }
        var dict: [String: String] = [:]
        let lines = raw.split(
            separator: "\n",
            omittingEmptySubsequences: false
        )
        for lineSub in lines {
            let line = lineSub.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty {
                continue
            }
            if line.hasPrefix("#") {
                continue
            }
            guard let sep = line.firstIndex(of: ":") else {
                continue
            }
            let user = String(line[..<sep]).trimmingCharacters(in: .whitespacesAndNewlines)
            let pass = String(line[line.index(after: sep)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if user.isEmpty {
                continue
            }
            dict[user] = pass
        }
        return dict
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
