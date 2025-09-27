import SwiftUI
import Foundation
import SQLite3

// SQLite doesn't expose SQLITE_TRANSIENT in Swift; define it so sqlite3 makes a private copy of the text.
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions {
    /// Duplicate the provided node.
    static func duplicate(_ node: Node) {
        // Resolve the current user's root folder in Application Support
        guard let root = resolveUserRoot() else {
            notImplemented("No current user session; cannot duplicate")
            return
        }

        let fm = FileManager.default

        switch node {
        case .folder(let folder):
            // Locate the source folder URL
            guard let sourceURL = findFolderURL(named: folder.name, under: root) else {
                #if DEBUG
                print("[AllDecksActions] Folder not found for duplication: \(folder.name)")
                #endif
                return
            }
            // Prevent duplicating the main user root folder
            if sourceURL.standardizedFileURL == root.standardizedFileURL {
                rr_showInfo(title: "Not Allowed", message: "You can't duplicate your main user folder.")
                return
            }
            let parentURL = sourceURL.deletingLastPathComponent()
            let newName = nextAvailableName(for: sourceURL.lastPathComponent, in: parentURL, isDirectory: true, fileExtension: nil)
            let destURL = parentURL.appendingPathComponent(newName, isDirectory: true)

            do {
                try fm.copyItem(at: sourceURL, to: destURL)
                #if DEBUG
                print("[AllDecksActions] Duplicated folder to: \(destURL.path)")
                #endif
                dbEnsureFolderRowForDuplicatedFolder(sourceURL: sourceURL, destURL: destURL)
                AllDecksActions.notifyDataChanged()
            } catch {
                #if DEBUG
                print("[AllDecksActions] Failed to duplicate folder: \(error.localizedDescription)")
                #endif
            }

        case .set(let set):
            // Locate the source set file URL
            guard let sourceURL = findSetFileURL(named: set.name, under: root) else {
                #if DEBUG
                print("[AllDecksActions] Set file not found for duplication: \(set.name)")
                #endif
                return
            }
            let parentURL = sourceURL.deletingLastPathComponent()
            let baseName = sourceURL.deletingPathExtension().lastPathComponent
            let ext = sourceURL.pathExtension
            let newBase = nextAvailableName(for: baseName, in: parentURL, isDirectory: false, fileExtension: ext)
            let destURL = parentURL.appendingPathComponent(newBase).appendingPathExtension(ext)

            do {
                try fm.copyItem(at: sourceURL, to: destURL)
                #if DEBUG
                print("[AllDecksActions] Duplicated set to: \(destURL.path)")
                #endif
                dbInsertDuplicatedSet(sourceURL: sourceURL, destURL: destURL)
                // DB insert for the new set is optional; the UI lists from filesystem.
                AllDecksActions.notifyDataChanged()
            } catch {
                #if DEBUG
                print("[AllDecksActions] Failed to duplicate set: \(error.localizedDescription)")
                #endif
            }
        }
    }
}

extension AllDecksActions {
    /// Choose a non-colliding name like "Name copy", "Name copy2", "Name copy3", ... in a directory.
    static func nextAvailableName(for base: String, in parent: URL, isDirectory: Bool, fileExtension: String?) -> String {
        // Determine the root name and starting index based on existing suffix
        let copyToken = " copy"
        let rootBase: String
        let startIndex: Int

        if let range = base.range(of: copyToken, options: .backwards) {
            // Check if the token is at the end and whether it has a numeric suffix
            let suffix = base[range.upperBound...]
            if suffix.isEmpty {
                // Ends with " copy"
                rootBase = String(base[..<range.lowerBound])
                startIndex = 2
            } else if suffix.allSatisfy({ $0.isNumber }) {
                // Ends with " copyN" where N is a number
                rootBase = String(base[..<range.lowerBound])
                let n = Int(suffix) ?? 1
                startIndex = n + 1
            } else {
                // Has " copy" earlier but not as a suffix pattern; treat as plain base
                rootBase = base
                startIndex = 1
            }
        } else {
            rootBase = base
            startIndex = 1
        }

        let fm = FileManager.default
        var n = startIndex
        while true {
            let candidateBase: String = (n == 1) ? "\(rootBase) copy" : "\(rootBase) copy\(n)"

            let candidateURL: URL
            if isDirectory {
                candidateURL = parent.appendingPathComponent(candidateBase, isDirectory: true)
            } else {
                if let ext = fileExtension, !ext.isEmpty {
                    candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
                } else {
                    candidateURL = parent.appendingPathComponent(candidateBase)
                }
            }

            if !fm.fileExists(atPath: candidateURL.path) {
                return candidateBase
            }
            n += 1
        }
    }
}

extension AllDecksActions {
    /// Ensure a DB folder row exists for the duplicated folder, mirroring the hierarchy under the same parent.
    fileprivate static func dbEnsureFolderRowForDuplicatedFolder(sourceURL: URL, destURL: URL) {
        guard let username = UserSession.currentUsername else { return }
        var db: OpaquePointer?
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK { return }
        defer { if let db { sqlite3_close(db) } }

        guard let userId = SetPersistence.dbUserId(for: username, db: db) else { return }
        // Build components from root for both source and dest
        let root = DatabaseManager.userFolderURL(username: username)
        let destRel = destURL.path.replacingOccurrences(of: root.path + "/", with: "")
        let destComponents = destRel.split(separator: "/").map(String.init)
        // Create the chain of folders; parent_id is nil at root level
        var parentId: Int? = nil
        for name in destComponents where !name.isEmpty {
            if let existingId = SetPersistence.dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db) {
                parentId = existingId
            } else {
                return
            }
        }
        // Optionally, walk source subtree and mirror structure; skipped for brevity.
    }

    /// Insert a flashcard_sets row for the duplicated set file, assigning it to the proper folder_id.
    fileprivate static func dbInsertDuplicatedSet(sourceURL: URL, destURL: URL) {
        guard let username = UserSession.currentUsername else { return }
        SetPersistence.dbInsertSetRecord(fileURL: destURL, setName: destURL.deletingPathExtension().lastPathComponent, username: username)
    }
}

