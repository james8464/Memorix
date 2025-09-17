//
//  CredentialsStore.swift
//
//  Created by CredentialsStore Generator
//
//  This file manages simple username:password pairs stored in a Credentials.txt file
//  in the app's documents directory.
//
//  WARNING: This implementation stores passwords in plaintext and is intended for demo purposes only.
//  Do NOT use this in production or for sensitive data.
//

import Foundation

/// A thread-safe store for managing simple username:password credentials.
/// 
/// ### Usage:
/// - Use `CredentialsStore.shared` to access the store.
/// - Call `createUser(username:password:)` to add new user credentials.
/// - Call `validate(username:password:)` to check if credentials exist and are correct.
/// 
/// ### Security Caveats:
/// - Passwords are stored in plaintext in a file inside the app's documents directory.
/// - This implementation is for demonstration only and is NOT secure.
/// - Do NOT use this for production or sensitive information.
public struct CredentialsStore {
    /// Shared singleton instance for convenience.
    public static let shared = CredentialsStore()
    
    private init() {}
    
    /// Serial queue to ensure thread-safe file access.
    private let queue = DispatchQueue(label: "CredentialsStore.queue")
    
    /// URL to the app's Application Support/Memorix directory.
    private var applicationSupportURL: URL {
        // Build explicit path: ~/Library/Application Support/Memorix
        let home = FileManager.default.homeDirectoryForCurrentUser
        let appSupport = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let appDir = appSupport.appendingPathComponent("Memorix", isDirectory: true)
        if !FileManager.default.fileExists(atPath: appDir.path) {
            do {
                try FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true, attributes: nil)
            } catch {
                // Directory creation errors will surface on use
            }
        }
        return appDir
    }
    
    /// URL to the Credentials.txt file in the Application Support/Memorix directory.
    private var credentialsFileURL: URL {
        applicationSupportURL.appendingPathComponent("Credentials.txt")
    }
    
    /// Ensures that the Credentials.txt file exists in the Application Support directory.
    /// If it does not exist, attempts to copy from the bundled resource.
    /// If no bundled resource exists, creates a new file with header comments.
    private func ensureCredentialsFileExists() throws {
        // Ensure Application Support directory exists
        _ = applicationSupportURL
        if FileManager.default.fileExists(atPath: credentialsFileURL.path) {
            return
        }
        
        // Attempt to copy bundled Credentials.txt
        if let bundledURL = Bundle.main.url(forResource: "Credentials", withExtension: "txt") {
            do {
                try FileManager.default.copyItem(at: bundledURL, to: credentialsFileURL)
                print("[CredentialsStore] Using credentials file at: \(credentialsFileURL.path)")
            } catch {
                throw CredentialsError.ioError("Failed to copy bundled Credentials.txt: \(error.localizedDescription)")
            }
        } else {
            // Create an empty file with header comments
            let header = """
# Credentials.txt
# Store of username:password pairs.
# WARNING: Passwords are stored in plaintext.
""" + "\n"
            do {
                try header.write(to: credentialsFileURL, atomically: true, encoding: .utf8)
                print("[CredentialsStore] Using credentials file at: \(credentialsFileURL.path)")
            } catch {
                throw CredentialsError.ioError("Failed to create Credentials.txt: \(error.localizedDescription)")
            }
        }
    }
    
    /// Creates a new user with the given username and password.
    /// - Parameters:
    ///   - username: The username; must be non-empty and not contain ':' or newline.
    ///   - password: The password; must be non-empty.
    /// - Throws:
    ///   - `CredentialsError.invalidUsername` if username is invalid.
    ///   - `CredentialsError.invalidPassword` if password is empty.
    ///   - `CredentialsError.userAlreadyExists` if username already exists.
    ///   - `CredentialsError.ioError` for file system errors.
    public func createUser(username: String, password: String) throws {
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedUsername.isEmpty,
              !trimmedUsername.contains(":"),
              !trimmedUsername.contains("\n"),
              !trimmedUsername.contains("\r") else {
            throw CredentialsError.invalidUsername
        }
        
        guard !password.isEmpty else {
            throw CredentialsError.invalidPassword
        }
        
        try queue.sync {
            try ensureCredentialsFileExists()
            
            let contents = try String(contentsOf: credentialsFileURL, encoding: .utf8)
            let lines = contents.components(separatedBy: .newlines)
            
            // Collect existing usernames, ignoring comments and blank lines
            var existingUsernames = Set<String>()
            for line in lines {
                let trimmedLine = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmedLine.isEmpty || trimmedLine.hasPrefix("#") {
                    continue
                }
                // Parse username:password
                let components = trimmedLine.components(separatedBy: ":")
                guard components.count >= 2 else { continue }
                let existingUsername = components[0]
                existingUsernames.insert(existingUsername)
            }
            
            if existingUsernames.contains(trimmedUsername) {
                throw CredentialsError.userAlreadyExists
            }
            
            print("[CredentialsStore] Appending credentials to: \(credentialsFileURL.path)")
            
            // Open for append and ensure newline separation
            let fileHandle: FileHandle
             do {
                 fileHandle = try FileHandle(forWritingTo: credentialsFileURL)
             } catch {
                 throw CredentialsError.ioError("Unable to open credentials file for writing: \(error.localizedDescription)")
             }
             defer {
                 try? fileHandle.close()
             }
             // Move to end for appending
             try fileHandle.seekToEnd()
             // Ensure file ends with a single newline before appending
             let fileData = try Data(contentsOf: credentialsFileURL)
             let needsLeadingNewline: Bool = {
                 guard let lastByte = fileData.last else { return false }
                 return lastByte != 0x0A // '\n'
             }()
             let prefix = needsLeadingNewline ? "\n" : ""
             let newEntry = "\(prefix)\(trimmedUsername):\(password)\n"
             guard let data = newEntry.data(using: .utf8) else {
                 throw CredentialsError.ioError("Unable to encode new credentials.")
             }
             try fileHandle.write(contentsOf: data)
        }
    }
    
    /// Validates if a username and password pair exists in the credentials file.
    /// - Parameters:
    ///   - username: The username to validate.
    ///   - password: The password to validate.
    /// - Returns: `true` if the pair exists and matches, `false` otherwise.
    /// - Throws: `CredentialsError.ioError` for file system errors.
    public func validate(username: String, password: String) throws -> Bool {
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        
        return try queue.sync {
            try ensureCredentialsFileExists()
            
            print("[CredentialsStore] Validating against credentials file: \(credentialsFileURL.path)")
            
            let contents = try String(contentsOf: credentialsFileURL, encoding: .utf8)
            let lines = contents.components(separatedBy: .newlines)
            let targetLine = "\(trimmedUsername):\(password)"
            
            for line in lines {
                let trimmedLine = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmedLine.isEmpty || trimmedLine.hasPrefix("#") {
                    continue
                }
                if trimmedLine == targetLine {
                    return true
                }
            }
            
            return false
        }
    }
    
    /// Errors related to CredentialsStore operations.
    public enum CredentialsError: Error, LocalizedError {
        case invalidUsername
        case invalidPassword
        case userAlreadyExists
        case ioError(String)
        
        public var errorDescription: String? {
            switch self {
            case .invalidUsername:
                return "Invalid username. Username must be non-empty and cannot contain ':' or newline characters."
            case .invalidPassword:
                return "Invalid password. Password must be non-empty."
            case .userAlreadyExists:
                return "The username already exists."
            case .ioError(let message):
                return "I/O error: \(message)"
            }
        }
    }
}

