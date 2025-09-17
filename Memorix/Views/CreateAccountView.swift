import SwiftUI

struct CreateAccountView: View {
    @Binding var currentScreen: AppScreen

    @State private var username: String = ""
    @State private var password: String = ""
    @State private var confirmPassword: String = ""

    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    @State private var didCreate: Bool = false
    @State private var showSuccess: Bool = false
    @State private var successMessage: String = ""

    @FocusState private var focusedField: Field?
    @State private var cardAppear: Bool = false
    @State private var isPressed: Bool = false

    private enum Field {
        case username
        case password
        case confirm
    }

    private var passwordsMatch: Bool {
        return !password.isEmpty && confirmPassword == password
    }

    private var confirmBorderColor: Color {
        if passwordsMatch {
            return Color.green.opacity(0.7)
        }
        if focusedField == .confirm {
            return Color.red.opacity(0.7)
        }
        return Color.white.opacity(0.12)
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
                    .transition(
                        .scale
                        .combined(with: .opacity)
                    )

                    Text("Create account")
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
                    TextField("Username", text: $username)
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

                    SecureField("Password", text: $password)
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

                    SecureField("Confirm Password", text: $confirmPassword)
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
                            createAccount()
                        }
                }

                Button(action: {
                    createAccount()
                }) {
                    Text("Create account")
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

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        currentScreen = .login
                    }
                }) {
                    Text("Back to sign in")
                        .font(
                            .system(
                                size: 16,
                                weight: .semibold
                            )
                        )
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
            .onAppear {
                cardAppear = true
            }

            Spacer(minLength: 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .ignoresSafeArea()
        .alert("Unable to Create Account", isPresented: $showError) {
            Button("OK", role: .cancel) {
            }
        } message: {
            Text(errorMessage)
        }
        .alert("Account Created", isPresented: $showSuccess) {
            Button("OK") {
                withAnimation(.easeInOut) {
                    currentScreen = .login
                }
            }
        } message: {
            if successMessage.isEmpty {
                Text("Your account has been created successfully.")
            } else {
                Text(successMessage)
            }
        }
    }

    private func createAccount() {
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPass = password.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedConfirm = confirmPassword.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedUser.isEmpty || trimmedPass.isEmpty || trimmedConfirm.isEmpty {
            errorMessage = "Please fill in all fields."
            showError = true
            return
        }

        if trimmedPass != trimmedConfirm {
            errorMessage = "Passwords do not match."
            showError = true
            return
        }

        if trimmedUser.contains(":") || trimmedUser.contains("\n") || trimmedUser.contains("\r") {
            errorMessage = "Username cannot contain ':' or newlines."
            showError = true
            return
        }

        do {
            try ensureCredentialsFileExists()
        } catch {
            errorMessage = "Couldn't prepare credentials file.\n\n" + error.localizedDescription
            showError = true
            return
        }

        do {
            let exists = try usernameExists(trimmedUser)
            if exists {
                errorMessage = "That username already exists."
                showError = true
                return
            }
        } catch {
            errorMessage = "Couldn't read credentials file.\n\n" + error.localizedDescription
            showError = true
            return
        }

        let url = credentialsFileURL()
        let newLine = trimmedUser + ":" + trimmedPass + "\n"
        do {
            let existingData = try Data(contentsOf: url)
            var dataToWrite = Data()
            if let last = existingData.last {
                if last != 0x0A {
                    if let newlineData = "\n".data(using: .utf8) {
                        dataToWrite.append(newlineData)
                    }
                }
            }
            if let newLineData = newLine.data(using: .utf8) {
                dataToWrite.append(newLineData)
            }

            let handle = try FileHandle(forWritingTo: url)
            try handle.seekToEnd()
            try handle.write(contentsOf: dataToWrite)
            try handle.close()
        } catch {
            errorMessage = "Couldn't save credentials.\n\n" + error.localizedDescription
            showError = true
            return
        }

        didCreate = true
        successMessage = "Your account for " + trimmedUser + " has been created successfully."
        showSuccess = true

        username = ""
        password = ""
        confirmPassword = ""
    }

    private func credentialsFileURL() -> URL {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let memorixDir = appSupport.appendingPathComponent("Memorix", isDirectory: true)
        if !fm.fileExists(atPath: memorixDir.path) {
            try? fm.createDirectory(at: memorixDir, withIntermediateDirectories: true, attributes: nil)
        }
        return memorixDir.appendingPathComponent("Credentials.txt")
    }

    private func ensureCredentialsFileExists() throws {
        let url = credentialsFileURL()
        let dirURL = url.deletingLastPathComponent()
        let fm = FileManager.default
        if !fm.fileExists(atPath: dirURL.path) {
            try fm.createDirectory(at: dirURL, withIntermediateDirectories: true, attributes: nil)
        }
        if !fm.fileExists(atPath: url.path) {
            let header =
                "# Credentials.txt\n" +
                "# This file contains username:password pairs, one per line.\n" +
                "# WARNING: Passwords are stored in plaintext. Demo only.\n"
            try header.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    private func usernameExists(_ username: String) throws -> Bool {
        let url = credentialsFileURL()
        let contents = try String(contentsOf: url, encoding: .utf8)
        let lines = contents.components(separatedBy: .newlines)
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                continue
            }
            if trimmed.hasPrefix("#") {
                continue
            }
            if trimmed.hasPrefix(username + ":") {
                return true
            }
        }
        return false
    }
}

#Preview {
    StatefulPreviewWrapper(AppScreen.createAccount) { binding in
        CreateAccountView(currentScreen: binding)
    }
}
