import SwiftUI
import Foundation
import SQLite3
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions {
    static func newFlashcardSet(in node: Node) {
        if Thread.isMainThread == false {
            DispatchQueue.main.async {
                AllDecksActions.newFlashcardSet(in: node)
            }
            return
        }

        switch node {
        case .folder(let folder):
            break
        default:
            notImplemented("newFlashcardSet can only be used on folders")
            return
        }

        guard let username = UserSession.currentUsername else {
            #if DEBUG
            print("[AllDecksActions] No current user session; cannot create flashcard set")
            #endif
            return
        }

        let root = DatabaseManager.userFolderURL(username: username)
        var parentURL: URL? = nil
        switch node {
        case .folder(let folder):
            parentURL = AllDecksActions.nsf_findFolderURL(named: folder.name, under: root)
        default:
            parentURL = nil
        }
        if parentURL == nil {
            #if DEBUG
            var folderName: String = ""
            switch node {
            case .folder(let folder):
                folderName = folder.name
            default:
                folderName = ""
            }
            print("[AllDecksActions] Parent folder not found for new set: \(folderName)")
            #endif
            return
        }

        #if os(macOS)
        let alert = NSAlert()
        alert.alertStyle = NSAlert.Style.informational
        alert.messageText = "New Flashcard Set"
        alert.informativeText = "Enter a name for the new set."
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")

        let textField = NSTextField(string: "New Set")
        textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        alert.accessoryView = textField

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response != NSApplication.ModalResponse.alertFirstButtonReturn {
            return
        }

        let enteredName = textField.stringValue.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)

        if AllDecksActions.nsf_isValidSetName(enteredName) == false {
            AllDecksActions.nsf_showInfo(title: "Invalid Name", message: "Please enter a valid name. Names cannot be empty, '.', '..', or contain '/' or ':'.")
            return
        }

        let destURL = parentURL!.appendingPathComponent(enteredName).appendingPathExtension("json")
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: destURL.path, isDirectory: &isDir) {
            AllDecksActions.nsf_showInfo(title: "Name Taken", message: "A flashcard set named ‘\(enteredName)’ already exists in this folder.")
            return
        }

        let payload: [String: Any] = [
            "name": enteredName,
            "cards": []
        ]

        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [JSONSerialization.WritingOptions.prettyPrinted])
            try data.write(to: destURL, options: [Data.WritingOptions.atomic])
            #if DEBUG
            print("[AllDecksActions] Created flashcard set file at: \(destURL.path)")
            #endif
        } catch {
            #if DEBUG
            print("[AllDecksActions] Failed to write new set JSON: \(error.localizedDescription)")
            #endif
            return
        }

        SetPersistence.dbInsertSetRecord(fileURL: destURL, setName: enteredName, username: username)

        AllDecksActions.notifyDataChanged()
        #else
        notImplemented("newFlashcardSet prompt UI not implemented on this platform")
        #endif
    }
}

fileprivate extension AllDecksActions {
    static func nsf_findFolderURL(named name: String, under root: URL) -> URL? {
        if root.lastPathComponent == name {
            return root
        }
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [URLResourceKey.isDirectoryKey]
        let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: [FileManager.DirectoryEnumerationOptions.skipsHiddenFiles, FileManager.DirectoryEnumerationOptions.skipsPackageDescendants])
        if enumerator == nil {
            return nil
        }
        for item in enumerator! {
            if let url = item as? URL {
                let values = try? url.resourceValues(forKeys: keys)
                if values != nil && values!.isDirectory == true && url.lastPathComponent == name {
                    return url
                }
            }
        }
        return nil
    }

    static func nsf_nextAvailableFile(inParent parent: URL, base: String, ext: String) -> (url: URL, base: String) {
        let fm = FileManager.default
        var candidateBase = base
        var candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
        var counter = 2
        while fm.fileExists(atPath: candidateURL.path) {
            candidateBase = base + " " + String(counter)
            candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
            counter = counter + 1
        }
        return (candidateURL, candidateBase)
    }

    static func nsf_isValidSetName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if trimmed.isEmpty {
            return false
        }
        if trimmed.contains("/") {
            return false
        }
        if trimmed.contains(":") {
            return false
        }
        if trimmed == "." {
            return false
        }
        if trimmed == ".." {
            return false
        }
        return true
    }

    @discardableResult
    static func nsf_showInfo(title: String, message: String) -> NSApplication.ModalResponse {
        #if os(macOS)
        let alert = NSAlert()
        alert.alertStyle = NSAlert.Style.informational
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
        #else
        notImplemented("Info alert not implemented on this platform: \(title) - \(message)")
        return NSApplication.ModalResponse.abort
        #endif
    }

    static func nsf_relativeComponents(of url: URL, under root: URL) -> [String] {
        let uComps = url.standardizedFileURL.pathComponents
        let rComps = root.standardizedFileURL.pathComponents
        if uComps.count >= rComps.count {
            let prefix = uComps.prefix(rComps.count)
            var isEqual = true
            for (a, b) in zip(prefix, rComps) {
                if a != b {
                    isEqual = false
                    break
                }
            }
            if isEqual {
                return Array(uComps.dropFirst(rComps.count))
            }
        }
        return []
    }
}
