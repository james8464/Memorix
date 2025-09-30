import SwiftUI
import Foundation
import AppKit

extension AllDecksActions {
    /// Combine other flashcard set(s) into the selected target set. After combining, the source set files are deleted.
    static func combine(_ node: Node) {
        // Ensure we're on main thread to present panels/alerts
        if !Thread.isMainThread {
            DispatchQueue.main.async { AllDecksActions.combine(node) }
            return
        }

        guard case .set(let targetSet) = node else { return }
        guard let root = resolveUserRoot() else {
            notImplemented("No current user session; cannot combine")
            return
        }
        guard let targetURL = findSetFileURL(named: targetSet.name, under: root) else {
            rr_showInfo(title: "Set Not Found", message: "Could not locate the target set to combine into.")
            return
        }

        cb_presentCombinePicker(root: root, targetURL: targetURL, targetName: targetSet.name) { sourceURLs in
            if sourceURLs.isEmpty {
                rr_showInfo(title: "No Sets Selected", message: "Choose one or more sets to combine.")
                return
            }
            do {
                try cb_combineSets(into: targetURL, from: sourceURLs)
                if let username = UserSession.currentUsername {
                    SetPersistence.dbInsertSetRecord(fileURL: targetURL, setName: targetSet.name, username: username)
                }
                for src in sourceURLs {
                    let srcName = src.deletingPathExtension().lastPathComponent
                    AllDecksActions.delete(.set(FlashcardSet(name: srcName)))
                }
                rr_showInfo(title: "Combined", message: "Merged \(sourceURLs.count) set\(sourceURLs.count == 1 ? "" : "s") into ‘\(targetSet.name)’." )
            } catch {
                #if DEBUG
                print("[AllDecksActions] Combine failed: \(error.localizedDescription)")
                #endif
                rr_showInfo(title: "Combine Failed", message: error.localizedDescription)
            }
            notifyDataChanged()
        }
        return
    }
}

// MARK: - Implementation
fileprivate extension AllDecksActions {
    /// Merge cards from multiple source set files into the target set file.
    /// - Throws: If reading or writing JSON fails.
    static func cb_combineSets(into targetURL: URL, from sources: [URL]) throws {
        // Load target JSON
        var targetDict = try cb_readSetJSON(at: targetURL)
        var targetCards = (targetDict["cards"] as? [[String: Any]]) ?? []

        // Append cards from each source
        for src in sources {
            let srcDict = try cb_readSetJSON(at: src)
            if let srcCards = srcDict["cards"] as? [[String: Any]] {
                targetCards.append(contentsOf: srcCards)
            }
        }

        // Keep target name as-is (prefer JSON name; fallback to file name)
        let finalName: String
        if let name = targetDict["name"] as? String, !name.isEmpty {
            finalName = name
        } else {
            finalName = targetURL.deletingPathExtension().lastPathComponent
        }

        // Write back updated JSON
        try cb_writeSetJSON(name: finalName, cards: targetCards, to: targetURL)
    }

    /// Read a set JSON file into a dictionary.
    static func cb_readSetJSON(at url: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        let obj = try JSONSerialization.jsonObject(with: data, options: [])
        guard let dict = obj as? [String: Any] else {
            throw NSError(domain: "AllDecksActions", code: 1001, userInfo: [NSLocalizedDescriptionKey: "Invalid set file format: \(url.lastPathComponent)"])
        }
        return dict
    }

    /// Serialize and write a set JSON file with given name and cards.
    static func cb_writeSetJSON(name: String, cards: [[String: Any]], to url: URL) throws {
        var dict: [String: Any] = [
            "name": name,
            "cards": cards
        ]
        let data = try JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted])
        try data.write(to: url, options: [.atomic])
    }

    fileprivate static func cb_presentCombinePicker(root: URL, targetURL: URL, targetName: String, onComplete: @escaping ([URL]) -> Void) {
        class WindowBox { var window: NSWindow? }
        let box = WindowBox()
        let content = AllDecksCombinePicker(rootURL: root, targetURL: targetURL, targetName: targetName) { selected in
            if let w = box.window { w.sheetParent?.endSheet(w); w.close() }
            onComplete(selected)
        } onCancel: {
            if let w = box.window { w.sheetParent?.endSheet(w); w.close() }
        }
        let hosting = NSHostingController(rootView: content)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Combine Sets"
        window.setContentSize(NSSize(width: 560, height: 520))
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        box.window = window
        if let key = NSApp.keyWindow {
            key.beginSheet(window, completionHandler: nil)
        } else {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
