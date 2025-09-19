import SwiftUI
import Foundation

final class LoginViewModel: ObservableObject {
    // Inputs
    @Published var username: String = ""
    @Published var password: String = ""

    // UI state
    @Published var isLoggedIn: Bool = false
    @Published var showLoginError: Bool = false
    @Published var loginErrorMessage: String = ""

    // MARK: - Public API
    func signIn() {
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
            } else {
                loginErrorMessage = "Incorrect username or password."
                showLoginError = true
            }
        } catch {
            loginErrorMessage = "Could not read credentials file.\n\n\(error.localizedDescription)"
            showLoginError = true
        }
    }

    // MARK: - File IO
    private func credentialsFileURL() -> URL {
        let fileManager = FileManager.default
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let memorixDir = appSupport.appendingPathComponent("Memorix", isDirectory: true)
        if !fileManager.fileExists(atPath: memorixDir.path) {
            try? fileManager.createDirectory(at: memorixDir, withIntermediateDirectories: true, attributes: nil)
        }
        return memorixDir.appendingPathComponent("Credentials.txt")
    }

    private func loadCredentials() throws -> [String: String] {
        let url = credentialsFileURL()
        let data = try Data(contentsOf: url)
        guard let raw = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "LoginViewModel", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to decode credentials file as UTF-8."])
        }
        var dict: [String: String] = [:]
        let lines = raw.split(separator: "\n", omittingEmptySubsequences: false)
        for lineSub in lines {
            let line = lineSub.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            if line.hasPrefix("#") { continue }
            guard let sep = line.firstIndex(of: ":") else { continue }
            let user = String(line[..<sep]).trimmingCharacters(in: .whitespacesAndNewlines)
            let pass = String(line[line.index(after: sep)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if user.isEmpty { continue }
            dict[user] = pass
        }
        return dict
    }
}
