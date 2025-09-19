import SwiftUI
import Foundation

final class CreateAccountViewModel: ObservableObject {
    // Inputs
    @Published var username: String = ""
    @Published var password: String = ""
    @Published var confirmPassword: String = ""

    // UI state
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""
    @Published var showSuccess: Bool = false
    @Published var successMessage: String = ""

    // MARK: - Public API
    func createAccount() {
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

        do { try ensureCredentialsFileExists() } catch {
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
            if let last = existingData.last, last != 0x0A {
                if let newlineData = "\n".data(using: .utf8) { dataToWrite.append(newlineData) }
            }
            if let newLineData = newLine.data(using: .utf8) { dataToWrite.append(newLineData) }

            let handle = try FileHandle(forWritingTo: url)
            try handle.seekToEnd()
            try handle.write(contentsOf: dataToWrite)
            try handle.close()
        } catch {
            errorMessage = "Couldn't save credentials.\n\n" + error.localizedDescription
            showError = true
            return
        }

        successMessage = "Your account for " + trimmedUser + " has been created successfully."
        showSuccess = true

        username = ""
        password = ""
        confirmPassword = ""
    }

    // MARK: - File IO helpers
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
            let header = "# Credentials.txt\n" +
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
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("#") { continue }
            if trimmed.hasPrefix(username + ":") { return true }
        }
        return false
    }
}
