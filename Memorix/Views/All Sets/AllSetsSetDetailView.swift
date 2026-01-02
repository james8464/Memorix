// humanised

import SwiftUI
import Foundation
import SQLite3
import Combine

struct SetDetailView: View
{
    let set: FlashcardSet
    let selectionPath: [Node]
    @StateObject private var model = SetDetailModel()
    @State private var showDeleteConfirm = false
    @State private var showLadderError = false
    
    init(set: FlashcardSet, selectionPath: [Node] = [])
    {
        self.set = set
        self.selectionPath = selectionPath
    }

    @Environment(\.colorScheme) private var colorScheme
    
    private func forceForegroundColor(_ input: AttributedString, to color: Color) -> AttributedString
    {
        var _result = input
        for _run in _result.runs
        {
            _result[_run.range].foregroundColor = color
        }
        return _result
    }
    
    private var previewText: Color
    {
        return Color(NSColor.labelColor)
    }
    
    private var previewSecondary: Color
    {
        return Color(NSColor.secondaryLabelColor)
    }

    var body: some View
    {
        VStack(alignment: .leading, spacing: 18)
        {
            HStack(spacing: 10)
            {
                Image(systemName: "rectangle.stack")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                Text(set.name)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                
                if let _username = UserSession.currentUsername
                {
                    let _isLocked = ItemLockManager.isLocked(itemType: "set", itemName: set.name, username: _username)
                    if _isLocked
                    {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppColors.secondaryText)
                    }
                }
                Spacer()
                HStack(spacing: 10)
                {
                    Button(action:
                    {
                        guard let _username = UserSession.currentUsername else
                        {
                            return
                        }
                        AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: _username)
                        {
                            AllSetsActions.rename(.set(set))
                        }
                    })
                    {
                        Label("Rename", systemImage: "pencil")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppColors.primaryText)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .liquidGlassPill(cornerRadius: 12, fallbackMaterial: .ultraThinMaterial)
                    }
                    .buttonStyle(.plain)
                    Button(action:
                    {
                        guard let _username = UserSession.currentUsername else
                        {
                            return
                        }
                        AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: _username)
                    {
                        NotificationCenter.default.post(name: .navigateToNewSetRequested, object: set)
                        }
                    })
                    {
                        Label("Edit", systemImage: "square.and.pencil")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppColors.primaryText)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .liquidGlassPill(cornerRadius: 12, fallbackMaterial: .ultraThinMaterial)
                    }
                    .buttonStyle(.plain)
                    Button(action:
                    {
                        guard let _username = UserSession.currentUsername else
                        {
                            return
                        }
                        AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: _username)
                        {
                            showDeleteConfirm = true
                        }
                    })
                    {
                        Image(systemName: "trash")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppColors.primaryText)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .liquidGlassPill(
                                cornerRadius: 12,
                                fallbackMaterial: .ultraThinMaterial,
                                tint: Color.red.opacity(0.45)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .fixedSize(horizontal: true, vertical: true)
            }
            ZStack
            {
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(.ultraThinMaterial)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                VStack(spacing: 10)
                {
                    if let _term = model.firstTerm, let _def = model.firstDefinition, (model.cardsCount ?? 0) > 0
                    {
                        Text(forceForegroundColor(_term, to: previewText))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(previewText)
                        Text(forceForegroundColor(_def, to: previewSecondary))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(previewSecondary)
                    }
                    else if (model.cardsCount ?? 0) == 0
                    {
                        Text("Empty set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(previewSecondary)
                    }
                    else
                    {
                        Text("Preview unavailable")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(previewSecondary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 260)
            VStack(alignment: .leading, spacing: 8)
            {
                Text("Flashcard Set: \(set.name)")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                HStack(spacing: 18)
                {
                    if let _created = model.createdAt
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "calendar")
                            Text("Created: \(_created)")
                        }
                        .foregroundStyle(AppColors.secondaryText)
                    }
                    if let _count = model.cardsCount
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "square.grid.2x2")
                            Text("Cards: \(_count)")
                        }
                        .foregroundStyle(AppColors.secondaryText)
                    }
                }
                .font(.subheadline)
            }
            let _gameModes = ["Flashcard", "Quiz", "Blocks", "Memory Ladder", "Tic Tac Toe"]
            LazyVGrid(
                columns: [
                    GridItem(.flexible(minimum: 120), spacing: 12),
                    GridItem(.flexible(minimum: 120), spacing: 12),
                    GridItem(.flexible(minimum: 120), spacing: 12)
                ],
                spacing: 12
            )
            {
                ForEach(_gameModes, id: \.self)
                { _title in
                    Button(action:
                    {
                        guard let _username = UserSession.currentUsername else
                        {
                            return
                        }
                        
                        // check if set is locked and require password before proceeding
                        AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: _username)
                        {
                            // unlocked or not locked, proceed with game mode
                        if _title == "Flashcard"
                        {
                            NotificationCenter.default.post(name: .startFlashcardMode, object: set)
                        }
                        else if _title == "Quiz"
                        {
                            NotificationCenter.default.post(name: .startQuizMode, object: set)
                        }
                        else if _title == "Blocks"
                        {
                            NotificationCenter.default.post(name: .startBlocksMode, object: set)
                        }
                        else if _title == "Tic Tac Toe"
                        {
                            NotificationCenter.default.post(name: .startTicTacToeMode, object: set)
                        }
                        else if _title == "Memory Ladder"
                        {
                            // check if set has at least 15 flashcards
                            if let _count = model.cardsCount, _count >= 15
                            {
                                NotificationCenter.default.post(name: .startMemoryLadderMode, object: set)
                            }
                            else
                            {
                                // play error sound if system sounds are enabled
                                Sound.error()
                                
                                // show error message
                                showLadderError = true
                                }
                            }
                        }
                    })
                    {
                        Text(_title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppColors.primaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .liquidGlassPill(cornerRadius: 14, fallbackMaterial: .ultraThinMaterial)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
        .onAppear
        {
            model.load(for: set)
        }
        .onChange(of: set.id)
        { _, _ in
            model.load(for: set)
        }
        .onReceive(NotificationCenter.default.publisher(for: .allSetsDataDidChange))
        { _ in
            model.load(for: set)
        }
        .confirmationDialog("Delete this set?", isPresented: $showDeleteConfirm, titleVisibility: .visible)
        {
            Button("Delete", role: .destructive)
            {
                // password check is already done in the button that triggers showDeleteConfirm
                AllSetsActions.delete(.set(set), selectionPath: selectionPath, skipPasswordCheck: true)
            }
            Button("Cancel", role: .cancel) {}
        } message:
        {
            Text("This action cannot be undone.")
        }
        .alert("Insufficient Flashcards", isPresented: $showLadderError)
        {
            Button("OK", role: .cancel) { }
        } message:
        {
            Text("Memory Ladder requires at least 15 flashcards. This set only has \(model.cardsCount ?? 0) flashcards.")
        }
    }

    // displays a metadata row for the set
    @ViewBuilder
    private func metaRow(label: String, value: String) -> some View
    {
        HStack
        {
            Text(label)
                .foregroundStyle(AppColors.primaryText)
            Spacer()
            Text(value)
                .foregroundStyle(AppColors.secondaryText)
                .multilineTextAlignment(.trailing)
        }
    }
}

// manages and loads set details
final class SetDetailModel: ObservableObject
{
    @Published var cardsCount: Int?
    @Published var fileSize: String?
    @Published var createdAt: String?
    @Published var updatedAt: String?
    @Published var folderName: String?
    @Published var filePath: String?
    @Published var relativePath: String?
    @Published var firstTerm: AttributedString?
    @Published var firstDefinition: AttributedString?

    // loads set details from disk and database
    func load(for set: FlashcardSet)
    {
        cardsCount = nil
        fileSize = nil
        createdAt = nil
        updatedAt = nil
        folderName = nil
        filePath = nil
        relativePath = nil
        firstTerm = nil
        firstDefinition = nil
        guard let _setURL = UserSession.getSetURL(for: set.name),
              let _root = UserSession.getCurrentUserRoot() else
        {
            return
        }
        filePath = _setURL.path
        let _relPrefix = _root.path.hasSuffix("/") ? _root.path : _root.path + "/"
        relativePath = _setURL.path.replacingOccurrences(of: _relPrefix, with: "")
        var _attrs: [FileAttributeKey: Any]? = nil
        do
        {
            _attrs = try FileOperations.attributesOfItem(atPath: _setURL.path)
        }
        catch
        {
        }
        if let _attrs = _attrs, let _size = _attrs[.size] as? NSNumber
        {
            fileSize = humanReadableByteCount(_size.int64Value)
        }
        
        var _data: Data? = nil
        do
        {
            _data = try Data(contentsOf: _setURL)
        }
        catch
        {
        }
        var _json: [String: Any]? = nil
        if let _data = _data
        {
            do
            {
                _json = try JSONSerialization.jsonObject(with: _data, options: []) as? [String: Any]
            }
            catch
            {
            }
        }
        if let _json = _json, let _cardsAny = _json["cards"] as? [Any]
        {
            cardsCount = _cardsAny.count
            if let _first = _cardsAny.first as? [String: Any]
            {
                let _termKeys = ["term", "front", "question", "prompt"]
                let _defKeys = ["definition", "back", "answer", "response"]
                if let _termString = _termKeys.compactMap({ _key in
                    _first[_key] as? String
                }).first,
                   let _defString = _defKeys.compactMap({ _key in
                    _first[_key] as? String
                }).first
                {
                    firstTerm = MarkupParser.parseSavedMarkup(
                        _termString,
                        defaultFontSize: 24,
                        defaultFontWeight: .bold,
                        defaultTextColor: Color(NSColor.labelColor)
                    )
                    firstDefinition = MarkupParser.parseSavedMarkup(
                        _defString,
                        defaultFontSize: 18,
                        defaultFontWeight: .regular,
                        defaultTextColor: Color(NSColor.secondaryLabelColor)
                    )
                }
            }
        }
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        guard let _username = UserSession.currentUsername,
              let _userId = dbUserId(for: _username, db: _db) else
        {
            return
        }
        let _selectSetSQL = "SELECT id, folder_id, created_at, updated_at FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _selectSetSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_userId))
            sqlite3_bind_text(_stmt, 2, (_setURL.path as NSString).utf8String, -1, nil)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _folderIdValue = sqlite3_column_type(_stmt, 1) == SQLITE_NULL ? nil : Int(sqlite3_column_int64(_stmt, 1))
                if let _cStr = sqlite3_column_text(_stmt, 2)
                {
                    createdAt = parseISO8601(String(cString: _cStr))
                }
                if let _uStr = sqlite3_column_text(_stmt, 3)
                {
                    updatedAt = parseISO8601(String(cString: _uStr))
                }
                if let _folderId = _folderIdValue
                {
                    let _selectFolderSQL = "SELECT name FROM folders WHERE id=? LIMIT 1;"
                    var _stmt2: OpaquePointer?
                    if sqlite3_prepare_v2(_db, _selectFolderSQL, -1, &_stmt2, nil) == SQLITE_OK
                    {
                        sqlite3_bind_int64(_stmt2, 1, sqlite3_int64(_folderId))
                        if sqlite3_step(_stmt2) == SQLITE_ROW
                        {
                            if let _nameC = sqlite3_column_text(_stmt2, 0)
                            {
                                folderName = String(cString: _nameC)
                            }
                        }
                        sqlite3_finalize(_stmt2)
                    }
                }
                else
                {
                    folderName = "(None)"
                }
            }
            sqlite3_finalize(_stmt)
        }
    }

    // gets the user id from the database
    private func dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, nil)
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(_stmt, 0))
        }
        return nil
    }

    // formats a byte count as a human readable string
    private func humanReadableByteCount(_ bytes: Int64) -> String
    {
        let _units = ["B", "KB", "MB", "GB", "TB"]
        var _b = Double(bytes)
        var _i = 0
        while _b >= 1024 && _i < _units.count - 1
        {
            _b /= 1024
            _i += 1
        }
        return String(format: _i == 0 ? "%.0f %@" : "%.1f %@", _b, _units[_i])
    }

    // parses an ISO8601 date string to a readable format
    private func parseISO8601(_ s: String) -> String
    {
        let _fmt = DateFormatter()
        _fmt.locale = Locale(identifier: "en_US_POSIX")
        _fmt.timeZone = TimeZone(secondsFromGMT: 0)
        _fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        if let _d = _fmt.date(from: s)
        {
            let _out = DateFormatter()
            _out.locale = Locale.current
            _out.timeZone = TimeZone.current
            _out.dateStyle = .medium
            _out.timeStyle = .short
            return _out.string(from: _d)
        }
        return s
    }
}

extension Notification.Name {
    static let startQuizMode = Notification.Name("startQuizMode")
    static let startBlocksMode = Notification.Name("startBlocksMode")
    static let startTicTacToeMode = Notification.Name("startTicTacToeMode")
    static let startMemoryLadderMode = Notification.Name("startMemoryLadderMode")
    
}
