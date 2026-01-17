import Foundation
import SwiftUI
import AppKit
import SQLite

struct AchievementsView: SwiftUI.View
{
    @State private var earned: [AchievementRow] = []
    @State private var locked: [AchievementRow] = []
    @State private var filter: Filter = .all
    
    enum Filter: String, CaseIterable { case all = "All", earned = "Earned", locked = "Locked" }
    
    private var totalAchievements: Int { earned.count + locked.count }
    private var totalPoints: Int { earned.reduce(0) { $0 + $1.points } }
    private var progressPercentage: Double {
        guard totalAchievements > 0 else { return 0 }
        return Double(earned.count) / Double(totalAchievements) * 100
    }
    
    var body: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            HStack
            {
                Text("Achievements")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Spacer()
                Picker("Filter", selection: $filter)
                {
                    ForEach(Filter.allCases, id: \.self)
                    { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
            }
            .padding(.horizontal)
            .padding(.top, 24)
            
            // summary section
            if totalAchievements > 0
            {
                summarySection
                    .padding(.horizontal)
            }
            
            ScrollView(showsIndicators: false)
            {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 16)],
                    spacing: 16
                )
                {
                    if filter == .all || filter == .earned
                    {
                        ForEach(earned, id: \.key)
                        { row in
                            AchievementCard(row: row, isLocked: false)
                        }
                    }
                    if filter == .all || filter == .locked
                    {
                        ForEach(locked, id: \.key)
                        { row in
                            AchievementCard(row: row, isLocked: true)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.never)
        }
        .ignoresSafeArea(.container, edges: .top)
        .onAppear { load() }
    }
    
    private var summarySection: some SwiftUI.View
    {
        HStack(spacing: 16)
        {
            summaryCard(title: "Earned", value: "\(earned.count)/\(totalAchievements)", subtitle: "\(Int(progressPercentage))%")
            summaryCard(title: "Total Points", value: "\(totalPoints)", subtitle: "points")
        }
    }
    
    private func summaryCard(title: String, value: String, subtitle: String) -> some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppColors.textOpacity70)
            HStack(alignment: .firstTextBaseline, spacing: 8)
            {
                Text(value)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity70)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .shadow(color: AppColors.textShadowColor, radius: 16, x: 0, y: 8)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // legacy helper no longer used but kept for clarity of filter behaviour
    private func rowsToShow() -> [AchievementRow] { earned + locked }

    // loads earned and remaining achievements for the current user
    private func load()
    {
        guard let username = UserSession.currentUsername else { return }
        _ = try? DatabaseManager.ensureDatabaseExists()

        guard let db = try? Connection(DatabaseManager.databaseURL.path) else { return }
        _ = try? db.run("PRAGMA foreign_keys = ON;")

        // user id
        let userIdSQL = "SELECT id FROM users WHERE username=? LIMIT 1;"
        let userStmt = try? db.prepare(userIdSQL, username)
        let userRow = userStmt?.makeIterator().next()
        let uid = int64(userRow?[0] ?? nil)
        guard uid != 0 else { return }

        // earned (join avoids per-row queries)
        var earnedWithDates: [(row: AchievementRow, unlockedAt: String)] = []
        let earnedSQL = """
            SELECT a.key, a.title, a.description, a.icon, a.points, a.category, ua.unlocked_at
            FROM user_achievements ua
            JOIN achievements a ON a.id = ua.achievement_id
            WHERE ua.user_id=?
            ORDER BY ua.unlocked_at DESC, a.points DESC;
        """
        if let stmt = try? db.prepare(earnedSQL, uid)
        {
            for row in stmt
            {
                let r = AchievementRow.from(row)
                let unlockedAt = (row.count > 6 ? (row[6] as? String ?? "") : "")
                earnedWithDates.append((row: r, unlockedAt: unlockedAt))
            }
        }

        // locked
        var lockedRows: [AchievementRow] = []
        let lockedSQL = """
            SELECT a.key, a.title, a.description, a.icon, a.points, a.category
            FROM achievements a
            WHERE a.id NOT IN (
              SELECT achievement_id FROM user_achievements WHERE user_id=?
            ) AND a.is_hidden=0
            ORDER BY a.points DESC, a.title ASC;
        """
        if let stmt = try? db.prepare(lockedSQL, uid)
        {
            for row in stmt
            {
                lockedRows.append(AchievementRow.from(row))
            }
        }

        self.earned = earnedWithDates.map { $0.row }
        self.locked = lockedRows
    }
}

private func int64(_ v: SQLite.Binding?) -> Int64
{
    if let x = v as? Int64 { return x }
    if let x = v as? Int { return Int64(x) }
    if let x = v as? Double { return Int64(x) }
    if let x = v as? String { return Int64(x) ?? 0 }
    return 0
}

private func string(_ row: [SQLite.Binding?], _ idx: Int) -> String
{
    guard idx >= 0, idx < row.count else { return "" }
    if let s = row[idx] as? String { return s }
    if let x = row[idx] { return String(describing: x) }
    return ""
}

private extension Array
{
    subscript(safe index: Int) -> Element?
    {
        (index >= 0 && index < count) ? self[index] : nil
    }
}

private struct AchievementRow
{
    let key: String
    let title: String
    let description: String
    let icon: String
    let points: Int
    let category: String

    // SQLite.swift statement rows are `[Binding?]`
    static func from(_ row: [SQLite.Binding?]) -> AchievementRow
    {
        let key = string(row, 0)
        let title = string(row, 1)
        let rawDesc = string(row, 2)
        let desc = capitaliseFirst(rawDesc)
        let icon = string(row, 3)
        let pts = Int(int64(row[safe: 4] ?? nil))
        let cat = string(row, 5)
        return AchievementRow(key: key, title: title, description: desc, icon: icon, points: pts, category: cat)
    }
}

// capitalises the first character of a sentence without affecting the rest
private func capitaliseFirst(_ s: String) -> String
{
    guard let first = s.first else { return s }
    return String(first).uppercased() + s.dropFirst()
}

private struct AchievementCard: SwiftUI.View
{
    let row: AchievementRow
    let isLocked: Bool
    
    @State private var hoveringCard: Bool = false

    var body: some SwiftUI.View
    {
        VStack(spacing: 12)
        {
            ZStack
            {
                Circle()
                    .fill(isLocked ? AnyShapeStyle(Material.ultraThinMaterial) : AnyShapeStyle(AppColors.accentColor.opacity(0.12)))
                    .overlay(
                        Circle()
                            .stroke(
                                isLocked ? AppColors.borderColor : AppColors.accentColor.opacity(0.4),
                                lineWidth: isLocked ? 1 : 2
                            )
                    )
                    .frame(width: 140, height: 140)
                Image(systemName: row.icon)
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundColor(isLocked ? AppColors.textOpacity50 : AppColors.accentColor)
            }

            VStack(alignment: .center, spacing: 6)
            {
                Text(row.title)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                    .multilineTextAlignment(.center)

                Text(row.description)
                    .font(.subheadline)
                    .foregroundColor(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
            }

            if row.points > 0
            {
                Text("\(row.points) pts")
                    .font(.footnote)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(AppColors.accentColor.opacity(0.12)))
                    .overlay(Capsule().stroke(AppColors.borderColor, lineWidth: 1))
            }
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .grayscale(isLocked ? 1.0 : 0.0)
        .opacity(isLocked ? 0.55 : 1.0)
        .frame(minHeight: 280)
        .contentShape(Rectangle())
        .scaleEffect(hoveringCard ? 1.02 : 1.0)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: hoveringCard)
        .onHover
        { _inside in
            hoveringCard = _inside
        }
    }
}
