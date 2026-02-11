
import SwiftUI
import Foundation
import AppKit

extension AllSetsActions
{
    // processes combine
    static func combine(_ node: Node) //OBJECTIVE FS-2.9
    {
        if !Thread.isMainThread
        {
            DispatchQueue.main.async
            {
                AllSetsActions.combine(node)
            }
            return
        }

        guard case .set(let targetSet) = node else
        {
            return
        }
        guard let _root = resolveUserRoot() else
        {
            notImplemented("No current user session; cannot combine")
            return
        }
        guard let _targetURL = findSetFileURL(named: targetSet.name, under: _root) else
        {
            Sound.error()
            rr_showInfo(title: "Set Not Found", message: "Could not locate the target set to combine into.")
            return
        }

        cb_presentCombinePicker(root: _root, targetURL: _targetURL, targetName: targetSet.name)
        { sourceURLs in
            if sourceURLs.isEmpty
            {
                Sound.error()
                rr_showInfo(title: "No Sets Selected", message: "Choose one or more sets to combine.")
                return
            }
            do
            {
                try cb_combineSets(into: _targetURL, from: sourceURLs)
                if let _username = UserSession.currentUsername
                {
                    SetPersistence.databaseInsertSetRecord(fileURL: _targetURL, setName: targetSet.name, username: _username)
                    SetPersistence.syncFlashcardsForSet(fileURL: _targetURL, username: _username)
                    SetPersistence.migrateProgressToTarget(targetURL: _targetURL, sourceURLs: sourceURLs, username: _username)
                }
                for _src in sourceURLs
                {
                    let _srcName = _src.deletingPathExtension().lastPathComponent
                    AllSetsActions.delete(.set(FlashcardSet(name: _srcName)))
                }
                let _message: String
                if sourceURLs.count == 1
                {
                    _message = "Merged 1 set into '\(targetSet.name)'"
                }
                else
                {
                    _message = "Merged \(sourceURLs.count) sets into '\(targetSet.name)'"
                }
                rr_showInfo(title: "Combined", message: _message)
            }
            catch
            {
                Sound.error()
                rr_showInfo(title: "Combine Failed", message: error.localizedDescription)
            }
            notifyDataChanged()
        }
    }
}

fileprivate extension AllSetsActions
{
    // processes cb combine sets
    static func cb_combineSets(into targetURL: URL, from sources: [URL]) throws
    {
        let _targetDict = try cb_readSetJSON(at: targetURL)
        var _targetCards: [[String: Any]]
        if let _existingTargetCards = _targetDict["cards"] as? [[String: Any]]
        {
            _targetCards = _existingTargetCards
        }
        else
        {
            _targetCards = []
        }

        for _src in sources
        {
            let _srcDict = try cb_readSetJSON(at: _src)
            if let _srcCards = _srcDict["cards"] as? [[String: Any]]
            {
                _targetCards.append(contentsOf: _srcCards)
            }
        }

        let _finalName: String
        if let _name = _targetDict["name"] as? String
        {
            if !_name.isEmpty
            {
                _finalName = _name
            }
            else
            {
                _finalName = targetURL.deletingPathExtension().lastPathComponent
            }
        }
        else
        {
            _finalName = targetURL.deletingPathExtension().lastPathComponent
        }

        try cb_writeSetJSON(name: _finalName, cards: _targetCards, to: targetURL)
    }

    // read a set JSON file into a dictionary
    static func cb_readSetJSON(at url: URL) throws -> [String: Any]
    {
        let _data = try Data(contentsOf: url)
        let _obj = try JSONSerialization.jsonObject(with: _data, options: [])
        guard let _dict = _obj as? [String: Any] else
        {
            throw NSError(domain: "AllSetsActions", code: 1001, userInfo: [NSLocalizedDescriptionKey: "Invalid set file format: \(url.lastPathComponent)"])
        }
        return _dict
    }

    // serialise and write a set JSON file with given name and cards
    static func cb_writeSetJSON(name: String, cards: [[String: Any]], to url: URL) throws
    {
        let _dict: [String: Any] = ["name": name, "cards": cards]
        let _data = try JSONSerialization.data(withJSONObject: _dict, options: [.prettyPrinted])
        try _data.write(to: url, options: [.atomic])
    }

    // present a picker to select sets to combine
    static func cb_presentCombinePicker(root: URL, targetURL: URL, targetName: String, onComplete: @escaping ([URL]) -> Void)
    {
        class WindowBox { var window: NSWindow? }
        let _box = WindowBox()
        let _content = CombineSelectorView(rootURL: root, targetURL: targetURL, targetName: targetName)
        { _selected in
            if let _w = _box.window
            {
                _w.sheetParent?.endSheet(_w)
                _w.close()
            }
            onComplete(_selected)
        }
        onCancel:
        {
            if let _w = _box.window
            {
                _w.sheetParent?.endSheet(_w)
                _w.close()
            }
        }
        let _hosting = NSHostingController(rootView: _content)
        let _window = NSWindow(contentViewController: _hosting)
        _window.title = "Combine Sets"
        _window.setContentSize(NSSize(width: 640, height: 520))
        _window.styleMask = [.titled, .closable, .miniaturizable]
        _window.isReleasedWhenClosed = false
        _box.window = _window
        if let _key = NSApp.keyWindow
        {
            _key.beginSheet(_window, completionHandler: nil)
        }
        else
        {
            _window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
