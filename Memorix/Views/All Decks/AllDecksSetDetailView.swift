import SwiftUI
import Foundation
import SQLite3
import Combine

// displays the details for a flashcard set
struct SetDetailView: View
{
    let set: FlashcardSet
    let selectionPath: [Node]
    @StateObject private var model = SetDetailModel()
    @State private var showDeleteConfirm = false
    @State private var showMemoryLadderError = false
    
    init(set: FlashcardSet, selectionPath: [Node] = [])
    {
        self.set = set
        self.selectionPath = selectionPath
    }

    var body: some View
    {
        VStack(alignment: .leading, spacing: 18)
        {
            HStack(spacing: 10)
            {
                Image(systemName: "rectangle.stack")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.white)
                Text(set.name)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                
                // Show lock icon if set is locked
                if let username = UserSession.currentUsername,
                   ItemLockManager.isLocked(itemType: "set", itemName: set.name, username: username)
                {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.7))
                }
                Spacer()
                HStack(spacing: 10)
                {
                    Button(action: {
                        guard let username = UserSession.currentUsername else { return }
                        AllDecksActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: username)
                        {
                            AllDecksActions.rename(.set(set))
                        }
                    })
                    {
                        Label("Rename", systemImage: "pencil")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .glassEffect(.regular, in: .rect(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    Button(action:
                    {
                        guard let username = UserSession.currentUsername else { return }
                        AllDecksActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: username)
                        {
                            NotificationCenter.default.post(name: .navigateToNewCardsRequested, object: set)
                        }
                    })
                    {
                        Label("Edit", systemImage: "square.and.pencil")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .glassEffect(.regular, in: .rect(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    Button(action: {
                        guard let username = UserSession.currentUsername else { return }
                        AllDecksActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: username)
                        {
                            showDeleteConfirm = true
                        }
                    })
                    {
                        Image(systemName: "trash")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .glassEffect(.regular.tint(Color.red.opacity(0.45)), in: .rect(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
                .fixedSize(horizontal: true, vertical: true)
            }
            ZStack
            {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 22))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(Color.white.opacity(0.10), lineWidth: 1)
                    )
                VStack(spacing: 10)
                {
                    if let term = model.firstTerm, let def = model.firstDefinition, (model.cardsCount ?? 0) > 0
                    {
                        Text(term)
                            .multilineTextAlignment(.center)
                        Text(def)
                            .multilineTextAlignment(.center)
                    }
                    else if (model.cardsCount ?? 0) == 0
                    {
                        Text("Empty set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.85))
                    }
                    else
                    {
                        Text("Preview unavailable")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.85))
                    }
                }
                .padding(.horizontal, 24)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 260)
            VStack(alignment: .leading, spacing: 8)
            {
                Text("Flashcard Set: \(set.name)")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                HStack(spacing: 18)
                {
                    if let created = model.createdAt
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "calendar")
                            Text("Created: \(created)")
                        }
                        .foregroundStyle(Color.white.opacity(0.85))
                    }
                    if let count = model.cardsCount
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "square.grid.2x2")
                            Text("Cards: \(count)")
                        }
                        .foregroundStyle(Color.white.opacity(0.85))
                    }
                }
                .font(.subheadline)
            }
            let gameModes = ["Flashcard", "Quiz", "Blocks", "Memory Ladder", "Tic Tac Toe"]
            LazyVGrid(
                columns: [
                    GridItem(.flexible(minimum: 120), spacing: 12),
                    GridItem(.flexible(minimum: 120), spacing: 12),
                    GridItem(.flexible(minimum: 120), spacing: 12)
                ],
                spacing: 12
            )
            {
                ForEach(gameModes, id: \.self)
                { title in
                    Button(action: {
                        guard let username = UserSession.currentUsername else { return }
                        
                        // Check if set is locked and require password before proceeding
                        AllDecksActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: username)
                        {
                            // Unlocked or not locked, proceed with game mode
                            if title == "Flashcard" {
                                NotificationCenter.default.post(name: .startFlashcardMode, object: set)
                            } else if title == "Quiz" {
                                NotificationCenter.default.post(name: .startQuizMode, object: set)
                            } else if title == "Blocks" {
                                NotificationCenter.default.post(name: .startBlocksMode, object: set)
                            } else if title == "Tic Tac Toe" {
                                NotificationCenter.default.post(name: .startTicTacToeMode, object: set)
                            } else if title == "Memory Ladder" {
                                // Check if set has at least 15 flashcards
                                if let count = model.cardsCount, count >= 15 {
                                    NotificationCenter.default.post(name: .startMemoryLadderMode, object: set)
                                } else {
                                    // Play error sound if system sounds are enabled
                                    Sound.error()
                                    
                                    // Show error message
                                    showMemoryLadderError = true
                                }
                            }
                        }
                    })
                    {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .glassEffect(.regular, in: .rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
        .onAppear { model.load(for: set) }
        .onChange(of: set.id) { _, _ in model.load(for: set) }
        .onReceive(NotificationCenter.default.publisher(for: .allDecksDataDidChange)) { _ in model.load(for: set) }
        .confirmationDialog("Delete this set?", isPresented: $showDeleteConfirm, titleVisibility: .visible)
        {
            Button("Delete", role: .destructive)
            {
                // Password check is already done in the button that triggers showDeleteConfirm
                print("[SetDetailView] Deleting set '\(set.name)' with selectionPath count: \(selectionPath.count)")
                AllDecksActions.delete(.set(set), selectionPath: selectionPath, skipPasswordCheck: true)
            }
            Button("Cancel", role: .cancel) {}
        } message:
        {
            Text("This action cannot be undone.")
        }
        .alert("Insufficient Flashcards", isPresented: $showMemoryLadderError)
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
                .foregroundStyle(Color.white)
            Spacer()
            Text(value)
                .foregroundStyle(Color.white.opacity(0.8))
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
        guard let setURL = UserSession.getSetURL(for: set.name),
              let root = UserSession.getCurrentUserRoot() else { return }
        filePath = setURL.path
        let relPrefix = root.path.hasSuffix("/") ? root.path : root.path + "/"
        relativePath = setURL.path.replacingOccurrences(of: relPrefix, with: "")
        if let attrs = try? FileOperations.attributesOfItem(atPath: setURL.path), let size = attrs[.size] as? NSNumber
        {
            fileSize = humanReadableByteCount(size.int64Value)
        }
        if let data = try? Data(contentsOf: setURL), let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any], let cardsAny = json["cards"] as? [Any]
        {
            cardsCount = cardsAny.count
            if let first = cardsAny.first as? [String: Any]
            {
                let termKeys = ["term", "front", "question", "prompt"]
                let defKeys = ["definition", "back", "answer", "response"]
                if let termString = termKeys.compactMap({ key in first[key] as? String }).first,
                   let defString = defKeys.compactMap({ key in first[key] as? String }).first
                {
                    firstTerm = MarkupParser.parseSavedMarkup(
                        termString,
                        defaultFontSize: 24,
                        defaultFontWeight: .bold,
                        defaultTextColor: .white
                    )
                    firstDefinition = MarkupParser.parseSavedMarkup(
                        defString,
                        defaultFontSize: 18,
                        defaultFontWeight: .regular,
                        defaultTextColor: Color.white.opacity(0.85)
                    )
                }
            }
        }
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }
        guard let username = UserSession.currentUsername,
              let userId = dbUserId(for: username, db: db) else { return }
        let selectSetSQL = "SELECT id, folder_id, created_at, updated_at FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, selectSetSQL, -1, &stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, nil)
            if sqlite3_step(stmt) == SQLITE_ROW
            {
                let folderIdValue = sqlite3_column_type(stmt, 1) == SQLITE_NULL ? nil : Int(sqlite3_column_int64(stmt, 1))
                if let cStr = sqlite3_column_text(stmt, 2) { createdAt = parseISO8601(String(cString: cStr)) }
                if let uStr = sqlite3_column_text(stmt, 3) { updatedAt = parseISO8601(String(cString: uStr)) }
                if let folderId = folderIdValue
                {
                    let selectFolderSQL = "SELECT name FROM folders WHERE id=? LIMIT 1;"
                    var stmt2: OpaquePointer?
                    if sqlite3_prepare_v2(db, selectFolderSQL, -1, &stmt2, nil) == SQLITE_OK
                    {
                        sqlite3_bind_int64(stmt2, 1, sqlite3_int64(folderId))
                        if sqlite3_step(stmt2) == SQLITE_ROW
                        {
                            if let nameC = sqlite3_column_text(stmt2, 0)
                            {
                                folderName = String(cString: nameC)
                            }
                        }
                        sqlite3_finalize(stmt2)
                    }
                }
                else
                {
                    folderName = "(None)"
                }
            }
            sqlite3_finalize(stmt)
        }
    }

    // gets the user id from the database
    private func dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, nil)
        if sqlite3_step(stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    // formats a byte count as a human readable string
    private func humanReadableByteCount(_ bytes: Int64) -> String
    {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var b = Double(bytes)
        var i = 0
        while b >= 1024 && i < units.count - 1
        {
            b /= 1024
            i += 1
        }
        return String(format: i == 0 ? "%.0f %@" : "%.1f %@", b, units[i])
    }

    // parses an ISO8601 date string to a readable format
    private func parseISO8601(_ s: String) -> String
    {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        if let d = fmt.date(from: s)
        {
            let out = DateFormatter()
            out.locale = Locale.current
            out.timeZone = TimeZone.current
            out.dateStyle = .medium
            out.timeStyle = .short
            return out.string(from: d)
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
