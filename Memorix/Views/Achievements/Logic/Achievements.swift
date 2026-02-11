import Foundation
import SQLite

final class AchievementsViewModel: ObservableObject
{
    enum Filter: String, CaseIterable
    {
        case all = "All"
        case earned = "Earned"
        case locked = "Locked"
    }

    @Published var earned: [AchievementRow] = []
    @Published var locked: [AchievementRow] = []
    @Published var filter: Filter = .all

    func load() //OBJECTIVE AC-5.2
    {
        guard let _username = UserSession.currentUsername else { return }
        _ = try? DatabaseManager.checkIfDatabaseExists()
        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else { return }
        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        let _userIdQuery: String =
        """
        SELECT id
        FROM users
        WHERE username=?
        LIMIT 1;
        """
        let _userStatement = try? _database.prepare(_userIdQuery, _username)
        let _userRow = _userStatement?.makeIterator().next()
        let _userId: Int64
        if let _resolvedUserRow = _userRow
        {
            _userId = int64(_resolvedUserRow[0])
        }
        else
        {
            _userId = 0
        }
        guard _userId != 0 else { return }

        var _earnedWithDates: [(row: AchievementRow, unlockedAt: String)] = []
        let _earnedQuery: String =
        """
        SELECT a.key, a.title, a.description, a.icon, a.points, a.category, ua.unlocked_at
        FROM user_achievements ua
        JOIN achievements a ON a.id = ua.achievement_id
        WHERE ua.user_id=?
        ORDER BY ua.unlocked_at DESC, a.points DESC;
        """
        if let _statement = try? _database.prepare(_earnedQuery, _userId)
        {
            for _row in _statement
            {
                let _r = AchievementRow.from(_row)
                let _unlockedAt: String
                if _row.count > 6
                {
                    if let _unlockedText = _row[6] as? String
                    {
                        _unlockedAt = _unlockedText
                    }
                    else
                    {
                        _unlockedAt = ""
                    }
                }
                else
                {
                    _unlockedAt = ""
                }
                _earnedWithDates.append((row: _r, unlockedAt: _unlockedAt))
            }
        }

        var _lockedRows: [AchievementRow] = []
        let _lockedQuery: String =
        """
        SELECT a.key, a.title, a.description, a.icon, a.points, a.category
        FROM achievements a
        WHERE a.id NOT IN (
          SELECT achievement_id FROM user_achievements WHERE user_id=?
        ) AND a.is_hidden=0
        ORDER BY a.points DESC, a.title ASC;
        """
        if let _statement = try? _database.prepare(_lockedQuery, _userId)
        {
            for _row in _statement
            {
                _lockedRows.append(AchievementRow.from(_row))
            }
        }

        var _earnedRows: [AchievementRow] = []
        for _item in _earnedWithDates
        {
            _earnedRows.append(_item.row)
        }

        self.earned = _earnedRows
        self.locked = _lockedRows
    }
}


struct AchievementRow
{
    let key: String
    let title: String
    let description: String
    let icon: String
    let points: Int
    let category: String

    // processes from
    static func from(_ row: [SQLite.Binding?]) -> AchievementRow
    {
        let _key = string(row, 0)
        let _title = string(row, 1)
        let _rawDesc = string(row, 2)
        let _desc = capitaliseFirst(_rawDesc)
        let _icon = string(row, 3)
        let _pointsValueOption = row[safe: 4]
        let _pointsValue: SQLite.Binding?
        if let _resolvedPointsValue = _pointsValueOption
        {
            _pointsValue = _resolvedPointsValue
        }
        else
        {
            _pointsValue = nil
        }
        let _points = Int(int64(_pointsValue))
        let _category = string(row, 5)
        return AchievementRow(key: _key, title: _title, description: _desc, icon: _icon, points: _points, category: _category)
    }
}


// converts value to int
private func int64(_ v: SQLite.Binding?) -> Int64
{
    if let _x = v as? Int64 { return _x }
    if let _x = v as? Int { return Int64(_x) }
    if let _x = v as? Double { return Int64(_x) }
    if let _x = v as? String
    {
        if let _number = Int64(_x)
        {
            return _number
        }
        return 0
    }
    return 0
}

// converts value to string
private func string(_ row: [SQLite.Binding?], _ _index: Int) -> String
{
    guard _index >= 0, _index < row.count else {
        print("Index \(_index) out of bounds for row with \(row.count) columns")
        return ""
    }

    // try to extract as String first (most common case)
    if let _s = row[_index] as? String { return _s }

    // fallback: convert any non-nil value to string representation
    if let _x = row[_index] { return String(describing: _x) }

    // handle nil values
    return ""
}


private extension Array
{
    subscript(safe index: Int) -> Element?
    {
        if index >= 0 && index < count
        {
            return self[index]
        }
        return nil
    }
}


// processes capitalise first
private func capitaliseFirst(_ s: String) -> String
{
    guard let _first = s.first else { return s }
    return String(_first).uppercased() + s.dropFirst()
}
