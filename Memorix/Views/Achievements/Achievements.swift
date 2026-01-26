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

    func load()
    {
        guard let _username = UserSession.currentUsername else { return }
        _ = try? DatabaseManager.ensureDatabaseExists()
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else { return }
        _ = try? _db.run("PRAGMA foreign_keys = ON;")

        let _userIdSQL: String =
        """
        SELECT id
        FROM users
        WHERE username=?
        LIMIT 1;
        """
        let _userStmt = try? _db.prepare(_userIdSQL, _username)
        let _userRow = _userStmt?.makeIterator().next()
        let _uid = int64(_userRow?[0] ?? nil)
        guard _uid != 0 else { return }

        var _earnedWithDates: [(row: AchievementRow, unlockedAt: String)] = []
        let _earnedSQL: String =
        """
        SELECT a.key, a.title, a.description, a.icon, a.points, a.category, ua.unlocked_at
        FROM user_achievements ua
        JOIN achievements a ON a.id = ua.achievement_id
        WHERE ua.user_id=?
        ORDER BY ua.unlocked_at DESC, a.points DESC;
        """
        if let _stmt = try? _db.prepare(_earnedSQL, _uid)
        {
            for _row in _stmt
            {
                let _r = AchievementRow.from(_row)
                let _unlockedAt = _row.count > 6 ? (_row[6] as? String ?? "") : ""
                _earnedWithDates.append((row: _r, unlockedAt: _unlockedAt))
            }
        }

        var _lockedRows: [AchievementRow] = []
        let _lockedSQL: String =
        """
        SELECT a.key, a.title, a.description, a.icon, a.points, a.category
        FROM achievements a
        WHERE a.id NOT IN (
          SELECT achievement_id FROM user_achievements WHERE user_id=?
        ) AND a.is_hidden=0
        ORDER BY a.points DESC, a.title ASC;
        """
        if let _stmt = try? _db.prepare(_lockedSQL, _uid)
        {
            for _row in _stmt
            {
                _lockedRows.append(AchievementRow.from(_row))
            }
        }

        self.earned = _earnedWithDates.map { $0.row }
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

    static func from(_ row: [SQLite.Binding?]) -> AchievementRow
    {
        let _key = string(row, 0)
        let _title = string(row, 1)
        let _rawDesc = string(row, 2)
        let _desc = capitaliseFirst(_rawDesc)
        let _icon = string(row, 3)
        let _pts = Int(int64(row[safe: 4] ?? nil))
        let _cat = string(row, 5)
        return AchievementRow(key: _key, title: _title, description: _desc, icon: _icon, points: _pts, category: _cat)
    }
}

private func int64(_ v: SQLite.Binding?) -> Int64
{
    if let _x = v as? Int64 { return _x }
    if let _x = v as? Int { return Int64(_x) }
    if let _x = v as? Double { return Int64(_x) }
    if let _x = v as? String { return Int64(_x) ?? 0 }
    return 0
}

private func string(_ row: [SQLite.Binding?], _ idx: Int) -> String
{
    guard idx >= 0, idx < row.count else {
        print("Index \(idx) out of bounds for row with \(row.count) columns")
        return ""
    }

    // Try to extract as String first (most common case)
    if let _s = row[idx] as? String { return _s }

    // Fallback: convert any non-nil value to string representation
    if let _x = row[idx] { return String(describing: _x) }

    // Handle nil values
    return ""
}

private extension Array
{
    subscript(safe index: Int) -> Element?
    {
        (index >= 0 && index < count) ? self[index] : nil
    }
}

private func capitaliseFirst(_ s: String) -> String
{
    guard let _first = s.first else { return s }
    return String(_first).uppercased() + s.dropFirst()
}
