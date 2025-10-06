//
//  NewFlashcardSet.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import SQLite3
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(
    -1,
    to: sqlite3_destructor_type.self
)

// creates a new flashcard set in the selected folder
extension AllDecksActions
{
    static func newFlashcardSet(in node: Node)
    {
        if !Thread.isMainThread
        {
            DispatchQueue.main.async
            {
                AllDecksActions.newFlashcardSet(in: node)
            }
            return
        }
        switch node
        {
        case .folder(_):
            break
        default:
            notImplemented("newFlashcardSet can only be used on folders")
            return
        }
        guard let _username = UserSession.currentUsername else { return }
        let _root = DatabaseManager.userFolderURL(username: _username)
        var _parentUrl: URL? = nil
        switch node
        {
        case .folder(let folder):
            _parentUrl = AllDecksActions.nsf_findFolderURL(
                named: folder.name,
                under: _root
            )
        default:
            _parentUrl = nil
        }
        if _parentUrl == nil { return }
        #if os(macOS)
        let _alert = NSAlert()
        _alert.alertStyle = NSAlert.Style.informational
        _alert.messageText = "New Flashcard Set"
        _alert.informativeText = "Enter a name for the new set"
        _alert.addButton(withTitle: "Create")
        _alert.addButton(withTitle: "Cancel")
        let _textField = NSTextField(string: "New Set")
        _textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        _alert.accessoryView = _textField
        NSApp.activate(ignoringOtherApps: true)
        let _response = _alert.runModal()
        if _response != NSApplication.ModalResponse.alertFirstButtonReturn
        {
            return
        }
        let _enteredName = _textField.stringValue
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if AllDecksActions.nsf_isValidSetName(_enteredName) == false
        {
            Sound.error()
            AllDecksActions.nsf_showInfo(
                title: "Invalid Name",
                message: "Please enter a valid name Names cannot be empty, '.', '..', or contain '/' or ':'"
            )
            return
        }
        let _destUrl = _parentUrl!
            .appendingPathComponent(_enteredName)
            .appendingPathExtension("json")
        var _isDir: ObjCBool = false
        if FileManager.default.fileExists(
            atPath: _destUrl.path,
            isDirectory: &_isDir
        )
        {
            Sound.error()
            AllDecksActions.nsf_showInfo(
                title: "Name Taken",
                message: "A flashcard set named ‘\(_enteredName)’ already exists in this folder"
            )
            return
        }
        let _payload: [String: Any] =
        [
            "name": _enteredName,
            "cards": []
        ]
        do
        {
            let _data = try JSONSerialization.data(
                withJSONObject: _payload,
                options: [.prettyPrinted]
            )
            try _data.write(
                to: _destUrl,
                options: [.atomic]
            )
        }
        catch
        {
            return
        }
        SetPersistence.dbInsertSetRecord(
            fileURL: _destUrl,
            setName: _enteredName,
            username: _username
        )
        AllDecksActions.notifyDataChanged()
        #else
        notImplemented("newFlashcardSet prompt UI not implemented on this platform")
        #endif
    }
}

// finds a folder URL by name under a root
fileprivate extension AllDecksActions
{
    static func nsf_findFolderURL(named name: String, under root: URL) -> URL?
    {
        if root.lastPathComponent == name { return root }
        let _fm = FileManager.default
        let _keys: Set<URLResourceKey> = [.isDirectoryKey]
        let _enumerator = _fm.enumerator(
            at: root,
            includingPropertiesForKeys: Array(_keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )
        if _enumerator == nil { return nil }
        for _item in _enumerator!
        {
            if let _url = _item as? URL
            {
                let _values = try? _url.resourceValues(forKeys: _keys)
                if _values != nil && _values!.isDirectory == true &&
                    _url.lastPathComponent == name
                {
                    return _url
                }
            }
        }
        return nil
    }

    // finds the next available file name in a folder
    static func nsf_nextAvailableFile(
        inParent parent: URL,
        base: String,
        ext: String
    ) -> (url: URL, base: String)
    {
        let _fm = FileManager.default
        var _candidateBase = base
        var _candidateUrl = parent
            .appendingPathComponent(_candidateBase)
            .appendingPathExtension(ext)
        var _counter = 2
        while _fm.fileExists(atPath: _candidateUrl.path)
        {
            _candidateBase = base + " " + String(_counter)
            _candidateUrl = parent
                .appendingPathComponent(_candidateBase)
                .appendingPathExtension(ext)
            _counter = _counter + 1
        }
        return (_candidateUrl, _candidateBase)
    }

    // checks if a set name is valid
    static func nsf_isValidSetName(_ name: String) -> Bool
    {
        let _trimmed = name
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if _trimmed.isEmpty { return false }
        if _trimmed.contains("/") { return false }
        if _trimmed.contains(":") { return false }
        if _trimmed == "." { return false }
        if _trimmed == ".." { return false }
        return true
    }

    // shows an info alert to the user
    @discardableResult
    static func nsf_showInfo(title: String, message: String) -> NSApplication.ModalResponse
    {
        #if os(macOS)
        let _alert = NSAlert()
        _alert.alertStyle = NSAlert.Style.informational
        _alert.messageText = title
        _alert.informativeText = message
        _alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        return _alert.runModal()
        #else
        notImplemented("Info alert not implemented on this platform: \(title) - \(message)")
        return NSApplication.ModalResponse.abort
        #endif
    }

    // gets relative path components of a url under a root
    static func nsf_relativeComponents(of url: URL, under root: URL) -> [String]
    {
        let _uComps = url.standardizedFileURL.pathComponents
        let _rComps = root.standardizedFileURL.pathComponents
        if _uComps.count >= _rComps.count
        {
            let _prefix = _uComps.prefix(_rComps.count)
            var _isEqual = true
            for (_a, _b) in zip(_prefix, _rComps)
            {
                if _a != _b
                {
                    _isEqual = false
                    break
                }
            }
            if _isEqual
            {
                return Array(_uComps.dropFirst(_rComps.count))
            }
        }
        return []
    }
}
