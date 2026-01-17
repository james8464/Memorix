// humanised

import Foundation
import SwiftUI
import AppKit
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct AchievementsView: View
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
    
    var body: some View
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
    
    private var summarySection: some View
    {
        HStack(spacing: 16)
        {
            summaryCard(title: "Earned", value: "\(earned.count)/\(totalAchievements)", subtitle: "\(Int(progressPercentage))%")
            summaryCard(title: "Total Points", value: "\(totalPoints)", subtitle: "points")
        }
    }
    
    private func summaryCard(title: String, value: String, subtitle: String) -> some View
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
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let d = db { sqlite3_close(d) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // get user id
        var uid: Int64 = 0
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id FROM users WHERE username=? LIMIT 1;", -1, &stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(stmt) == SQLITE_ROW { uid = sqlite3_column_int64(stmt, 0) }
            sqlite3_finalize(stmt)
        }
        guard uid != 0 else { return }
        
        // earned
        // get user achievement IDs first
        var _userAchievementData: [(achievementId: Int64, unlockedAt: String)] = []
        let _getUserAchievementsSQL = "SELECT achievement_id, unlocked_at FROM user_achievements WHERE user_id=?;"
        if sqlite3_prepare_v2(db, _getUserAchievementsSQL, -1, &stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(stmt, 1, uid)
            while sqlite3_step(stmt) == SQLITE_ROW
            {
                let _achievementId = sqlite3_column_int64(stmt, 0)
                let _unlockedAt = String(cString: sqlite3_column_text(stmt, 1))
                _userAchievementData.append((achievementId: _achievementId, unlockedAt: _unlockedAt))
            }
            sqlite3_finalize(stmt)
        }
        
        // get achievement details for each
        var _earnedWithData: [(row: AchievementRow, unlockedAt: String)] = []
        for _userAchievement in _userAchievementData
        {
            let _getAchievementSQL = "SELECT key, title, description, icon, points, category FROM achievements WHERE id=? LIMIT 1;"
            if sqlite3_prepare_v2(db, _getAchievementSQL, -1, &stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(stmt, 1, _userAchievement.achievementId)
                if sqlite3_step(stmt) == SQLITE_ROW
                {
                    let _row = AchievementRow.from(stmt)
                    _earnedWithData.append((row: _row, unlockedAt: _userAchievement.unlockedAt))
                }
                sqlite3_finalize(stmt)
            }
        }
        
        // sort by unlocked_at DESC, then points DESC
        _earnedWithData.sort
        {
            if $0.unlockedAt != $1.unlockedAt
            {
                return $0.unlockedAt > $1.unlockedAt
            }
            return $0.row.points > $1.row.points
        }
        
        let earnedRows = _earnedWithData.map { $0.row }
        
        // locked (remaining)
        var lockedRows: [AchievementRow] = []
        let lockedSQL = """
            SELECT a.key, a.title, a.description, a.icon, a.points, a.category
            FROM achievements a
            WHERE a.id NOT IN (
              SELECT achievement_id FROM user_achievements WHERE user_id=?
            ) AND a.is_hidden=0
            ORDER BY a.points DESC, a.title ASC;
        """
        if sqlite3_prepare_v2(db, lockedSQL, -1, &stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(stmt, 1, uid)
            while sqlite3_step(stmt) == SQLITE_ROW
            {
                lockedRows.append(AchievementRow.from(stmt))
            }
            sqlite3_finalize(stmt)
        }
        
        self.earned = earnedRows
        self.locked = lockedRows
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

    static func from(_ stmt: OpaquePointer?) -> AchievementRow
    {
        let key = String(cString: sqlite3_column_text(stmt, 0))
        let title = String(cString: sqlite3_column_text(stmt, 1))
        let rawDesc = String(cString: sqlite3_column_text(stmt, 2))
        let desc = capitaliseFirst(rawDesc)
        let icon = String(cString: sqlite3_column_text(stmt, 3))
        let pts = Int(sqlite3_column_int64(stmt, 4))
        let cat = String(cString: sqlite3_column_text(stmt, 5))
        return AchievementRow(key: key, title: title, description: desc, icon: icon, points: pts, category: cat)
    }
}

// capitalises the first character of a sentence without affecting the rest
private func capitaliseFirst(_ s: String) -> String
{
    guard let first = s.first else { return s }
    return String(first).uppercased() + s.dropFirst()
}

private struct AchievementCard: View
{
    let row: AchievementRow
    let isLocked: Bool
    
    @State private var hoveringCard: Bool = false

    var body: some View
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

// MARK: - Preview

