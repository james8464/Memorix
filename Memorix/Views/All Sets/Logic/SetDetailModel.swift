import SwiftUI
import Foundation
import SQLite
import Combine

// manages and loads set details
final class SetDetailModel: ObservableObject //OBJECTIVE FS-2.1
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
        guard let _setURL = UserSession.getSetURL(for: set.name), let _root = UserSession.getCurrentUserRoot() else
        {
            return
        }
        filePath = _setURL.path
        let _relPrefix: String
        if _root.path.hasSuffix("/")
        {
            _relPrefix = _root.path
        }
        else
        {
            _relPrefix = _root.path + "/"
        }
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

                    var _termString: String? = nil
                    for _key in _termKeys
                    {
                        if let _value = _first[_key] as? String
                        {
                            _termString = _value
                            break
                        }
                    }

                    var _defString: String? = nil
                    for _key in _defKeys
                    {
                        if let _value = _first[_key] as? String
                        {
                            _defString = _value
                            break
                        }
                    }

                    if let _termString = _termString, let _defString = _defString
                    {
                        firstTerm = MarkupParser.parseSavedMarkup(_termString, defaultFontSize: 24, defaultFontWeight: .bold, defaultTextColor: Color(NSColor.labelColor))
                        firstDefinition = MarkupParser.parseSavedMarkup(_defString, defaultFontSize: 18, defaultFontWeight: .regular, defaultTextColor: Color(NSColor.secondaryLabelColor))
                }
            }
        }
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return
        }
        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        guard let _username = UserSession.currentUsername, let _userId = dbUserId(for: _username, database: _database) else
        {
            return
        }

        let _selectSetSQL =
            """
            SELECT id, folder_id, created_at, updated_at
            FROM flashcard_sets
            WHERE user_id=? AND file_path=?
            LIMIT 1;
            """

        let _selectFolderNameSQL =
            """
            SELECT name
            FROM folders
            WHERE id=?
            LIMIT 1;
            """

        if let _row = (try? _database.prepare(_selectSetSQL, _userId, _setURL.path))?.makeIterator().next()
        {
            let _folderIdValue: Int?
            if let _id = _row[1] as? Int64
            {
                _folderIdValue = Int(_id)
            }
            else if let _id = _row[1] as? Int
            {
                _folderIdValue = _id
            }
            else
            {
                _folderIdValue = nil
            }
            
            if let _cStr = _row[2] as? String
            {
                createdAt = parseISO8601(_cStr)
            }
            if let _uStr = _row[3] as? String
            {
                updatedAt = parseISO8601(_uStr)
            }
            
            if let _folderId = _folderIdValue
            {
                if let _folderRow = (try? _database.prepare(_selectFolderNameSQL, _folderId))?.makeIterator().next(), let _name = _folderRow[0] as? String
                {
                    folderName = _name
                }
            }
            else
            {
                folderName = "(None)"
            }
        }
    }

    // gets the user id from the database
    private func dbUserId(for username: String, database _database: Connection?) -> Int?
    {
        guard let _database = _database else { return nil }
        let _sql =
            """
            SELECT id
            FROM users
            WHERE username=?
            LIMIT 1;
            """

        if let _row = (try? _database.prepare(_sql, username))?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                return Int(_id)
            }
            else if let _id = _row[0] as? Int
            {
                return _id
            }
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
        let _format: String
        if _i == 0
        {
            _format = "%.0f %@"
        }
        else
        {
            _format = "%.1f %@"
        }
        return String(format: _format, _b, _units[_i])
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
