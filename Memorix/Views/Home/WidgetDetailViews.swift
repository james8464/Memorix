import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - Calendar Day Info

private struct CalendarDayInfo: Hashable
{
    let day: Int
    let isActive: Bool
    let isToday: Bool
}

// MARK: - Achievement Info

struct AchievementInfo
{
    let key: String
    let title: String
    let description: String
    let icon: String
    let points: Int
}

// MARK: - Streak Detail View

struct StreakDetailView: View
{
    let activeDays: Set<String>
    let streak: Int
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColors.background
                .ignoresSafeArea()
            
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            VStack(alignment: .leading, spacing: 20)
            {
                // Stats section - clean, minimal design like Duolingo (no card backgrounds)
                HStack(spacing: 40)
                {
                    // Streak stat - clean text display
                    VStack(alignment: .leading, spacing: 4)
                    {
                        Text("\(streak)")
                            .font(.system(size: 56, weight: .bold))
                            .foregroundStyle(streak > 0 ? .red : AppColors.textOpacity60)
                        
                        Text(streak == 1 ? "Day Streak" : "Days Streak")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(AppColors.textOpacity70)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    // Active days stat - clean text display
                    VStack(alignment: .trailing, spacing: 4)
                    {
                        Text("\(activeDays.count)")
                            .font(.system(size: 56, weight: .bold))
                            .foregroundStyle(AppColors.accentColor)
                        
                        Text("Total Active Days")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(AppColors.textOpacity70)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.leading, 24)
                .padding(.trailing, 60) // Extra trailing padding to avoid close button overlap
                .padding(.top, 24)
                
                // calendar view section
                VStack(alignment: .leading, spacing: 12)
                {
                    Text("Activity Calendar")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(AppColors.primaryText)
                    
                    CalendarView(activeDays: activeDays)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            
            // Close button in top trailing corner - positioned clearly outside stat cards
            Button(action: { dismiss() })
            {
                Image(systemName: "xmark")
                    .foregroundStyle(AppColors.textOpacity85)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(AppColors.cardBackgroundLight)
                            .glassEffect(.regular, in: .circle)
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .padding(.top, 24)
            .padding(.trailing, 24)
        }
        .frame(width: 700, height: 600)
    }
    
}

// MARK: - Calendar View

private struct CalendarView: View
{
    let activeDays: Set<String>
    
    private var dateFormatter: DateFormatter
    {
        let _f = DateFormatter()
        _f.dateFormat = "yyyy-MM-dd"
        return _f
    }
    
    var body: some View
    {
        let _months = getMonthsToShow()
        if let _monthKey = _months.first
        {
            let _days = getDaysForMonth(monthKey: _monthKey)
            
            VStack(alignment: .leading, spacing: 12)
            {
                // month header - compact typography
                HStack
                {
                    Text(formatMonthHeader(_monthKey))
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Spacer()
                }
                
                // day headers - compact spacing (use indices to avoid duplicate IDs)
                HStack(spacing: 0)
                    {
                    let dayHeaders = ["S", "M", "T", "W", "T", "F", "S"]
                    ForEach(Array(dayHeaders.enumerated()), id: \.offset)
                    { index, day in
                            Text(day)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppColors.textOpacity80)
                                .frame(maxWidth: .infinity)
                            .padding(.vertical, 2)
                    }
                }
                
                // calendar grid - compact layout to fit without scrolling
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8)
                {
                    // calendar days (use index for unique IDs since empty cells have same day value)
                    ForEach(Array(_days.enumerated()), id: \.offset)
                    { index, dayInfo in
                            CalendarDayView(
                                day: dayInfo.day,
                                isActive: dayInfo.isActive,
                                isToday: dayInfo.isToday
                            )
                        }
                    }
                }
            .padding(18)
        .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
                .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
        )
        }
        else
        {
            EmptyView()
        }
    }
    
    private func getMonthsToShow() -> [String]
    {
        // show only current month
        let _now = Date()
        let _monthKey = dateFormatter.string(from: _now).prefix(7) // yyyy-MM
        return [String(_monthKey)]
    }
    
    private func getDaysForMonth(monthKey: String) -> [CalendarDayInfo]
    {
        var _days: [CalendarDayInfo] = []
        
        guard let _monthDate = dateFormatter.date(from: "\(monthKey)-01") else { return [] }
        
        let _calendar = Calendar.current
        let _components = _calendar.dateComponents([.year, .month], from: _monthDate)
        
        guard let _year = _components.year, let _month = _components.month else { return [] }
        
        // get first day of month and weekday
        guard let _firstDay = _calendar.date(from: DateComponents(year: _year, month: _month, day: 1)) else { return [] }
        let _firstWeekday = _calendar.component(.weekday, from: _firstDay)
        
        // add empty cells for days before month starts
        let _startOffset = (_firstWeekday + 5) % 7 // Sunday = 0, Monday = 1, etc.
        for _ in 0..<_startOffset
        {
            _days.append(CalendarDayInfo(day: -1, isActive: false, isToday: false))
        }
        
        // get number of days in month
        guard let _range = _calendar.range(of: .day, in: .month, for: _monthDate) else { return [] }
        let _daysInMonth = _range.count
        
        let _today = _calendar.startOfDay(for: Date())
        
        // add days of month
        for _day in 1..._daysInMonth
        {
            let _dateKey = String(format: "%04d-%02d-%02d", _year, _month, _day)
            let _isActive = activeDays.contains(_dateKey)
            let _dayDate = _calendar.startOfDay(for: _calendar.date(from: DateComponents(year: _year, month: _month, day: _day)) ?? Date())
            let _isToday = _calendar.isDate(_dayDate, inSameDayAs: _today)
            
            _days.append(CalendarDayInfo(day: _day, isActive: _isActive, isToday: _isToday))
        }
        
        return _days
    }
    
    private func formatMonthHeader(_ monthKey: String) -> String
    {
        let _components = monthKey.split(separator: "-")
        guard _components.count == 2,
              let _year = Int(_components[0]),
              let _month = Int(_components[1]) else { return monthKey }
        
        let _date = Calendar.current.date(from: DateComponents(year: _year, month: _month, day: 1)) ?? Date()
        let _formatter = DateFormatter()
        _formatter.dateFormat = "MMMM yyyy"
        return _formatter.string(from: _date)
    }
}

private struct CalendarDayView: View
{
    let day: Int
    let isActive: Bool
    let isToday: Bool
    
    @State private var isHovered = false
    
    var body: some View
    {
        if day > 0
        {
            ZStack
            {
                // Background circle - improved styling with larger size per HIG
                Circle()
                    .fill(
                        isToday 
                            ? AppColors.accentColor.opacity(0.25)
                            : (isActive ? AppColors.accentColor.opacity(0.18) : Color.clear)
                    )
                    .overlay(
                        Circle()
                            .stroke(
                                isToday 
                                    ? AppColors.accentColor 
                                    : (isActive ? AppColors.accentColor.opacity(0.5) : Color.clear),
                                lineWidth: isToday ? 2.5 : 1.5
                            )
                    )
                    .brightness(isHovered && !isToday ? 0.05 : 0.0)
                
                // Day number - compact but readable typography
                Text("\(day)")
                    .font(.system(size: 14, weight: isToday ? .semibold : (isActive ? .medium : .regular)))
                    .foregroundStyle(
                        isToday 
                            ? AppColors.accentColor
                            : (isActive ? AppColors.primaryText : AppColors.textOpacity80)
                    )
            }
            .frame(width: 38, height: 38)
            .scaleEffect(isHovered ? 1.08 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
        }
        else
        {
            Color.clear
                .frame(width: 38, height: 38)
        }
    }
}

// MARK: - Questions Detail View

struct QuestionsDetailView: View
{
    let totalQuestions: Int
    let totalMinutes: Int
    
    @State private var breakdown: QuestionBreakdown?
    @Environment(\.dismiss) private var dismiss
    
    var body: some View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColors.background
                .ignoresSafeArea()
            
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ScrollView(showsIndicators: false)
            {
                VStack(alignment: .leading, spacing: 24)
                {
                    // header stats
                    HStack(spacing: 32)
                    {
                        VStack(alignment: .leading, spacing: 4)
                        {
                            Text(formatNumber(totalQuestions))
                                .font(.system(size: 48, weight: .bold))
                                .foregroundStyle(AppColors.primaryText)
                            
                            Text("Total Questions")
                                .font(.headline)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 4)
                        {
                            Text(formatTime(totalMinutes))
                                .font(.system(size: 48, weight: .bold))
                                .foregroundStyle(AppColors.accentColor)
                            
                            Text("Time Played")
                                .font(.headline)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    
                    // breakdown by game mode
                    if let _breakdown = breakdown
                    {
                        VStack(alignment: .leading, spacing: 16)
                        {
                            Text("Breakdown by Mode")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundStyle(AppColors.primaryText)
                            
                            VStack(spacing: 12)
                            {
                                breakdownRow(
                                    title: "Flashcard Review",
                                    count: _breakdown.flashcardReview,
                                    icon: "square.on.square",
                                    color: .blue
                                )
                                
                                breakdownRow(
                                    title: "Quiz",
                                    count: _breakdown.quiz,
                                    icon: "questionmark.circle",
                                    color: .green
                                )
                                
                                breakdownRow(
                                    title: "Blocks",
                                    count: _breakdown.blocks,
                                    icon: "square.grid.3x3",
                                    color: .purple
                                )
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 24)
                    }
                    else
                    {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                }
                .padding(.vertical, 20)
            }
            
            // Close button in top trailing corner
            Button(action: { dismiss() })
            {
                Image(systemName: "xmark")
                    .foregroundStyle(AppColors.textOpacity85)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(AppColors.cardBackgroundLight)
                            .glassEffect(.regular, in: .circle)
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .padding([.top, .trailing], 16)
        }
        .frame(width: 700, height: 600)
            .onAppear
            {
                loadBreakdown()
            }
    }
    
    private func loadBreakdown()
    {
        guard let _username = UserSession.currentUsername else { return }
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
                
                var _db: OpaquePointer?
                guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return }
                defer { sqlite3_close(_db) }
                _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
                
                var _userId: Int64 = 0
                var _stmt: OpaquePointer?
                
                // get user id
                let _userSql = "SELECT id FROM users WHERE username = ? LIMIT 1;"
                if sqlite3_prepare_v2(_db, _userSql, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_text(_stmt, 1, (_username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    if sqlite3_step(_stmt) == SQLITE_ROW { _userId = sqlite3_column_int64(_stmt, 0) }
                    sqlite3_finalize(_stmt)
                }
                
                guard _userId != 0 else { return }
                
                // get breakdown
                var _fr = 0
                var _quiz = 0
                var _blocks = 0
                
                // flashcard review
                let _frSql = "SELECT COALESCE(SUM(cards_reviewed), 0) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;"
                if sqlite3_prepare_v2(_db, _frSql, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_stmt, 1, _userId)
                    if sqlite3_step(_stmt) == SQLITE_ROW { _fr = Int(sqlite3_column_int64(_stmt, 0)) }
                    sqlite3_finalize(_stmt)
                }
                
                // quiz
                let _quizSql = "SELECT COALESCE(SUM(questions_total), 0) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;"
                if sqlite3_prepare_v2(_db, _quizSql, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_stmt, 1, _userId)
                    if sqlite3_step(_stmt) == SQLITE_ROW { _quiz = Int(sqlite3_column_int64(_stmt, 0)) }
                    sqlite3_finalize(_stmt)
                }
                
                // blocks
                let _blocksSql = "SELECT COALESCE(SUM(questions_total), 0) FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL;"
                if sqlite3_prepare_v2(_db, _blocksSql, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_stmt, 1, _userId)
                    if sqlite3_step(_stmt) == SQLITE_ROW { _blocks = Int(sqlite3_column_int64(_stmt, 0)) }
                    sqlite3_finalize(_stmt)
                }
                
                let _breakdown = QuestionBreakdown(
                    flashcardReview: _fr,
                    quiz: _quiz,
                    blocks: _blocks
                )
                
                DispatchQueue.main.async
                {
                    breakdown = _breakdown
                }
            }
            catch
            {
                // ignore errors
            }
        }
    }
    
    private func breakdownRow(title: String, count: Int, icon: String, color: Color) -> some View
    {
        HStack(spacing: 16)
        {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 2)
            {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppColors.primaryText)
                
                Text("\(formatNumber(count)) questions")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity70)
            }
            
            Spacer()
            
            Text("\(formatNumber(count))")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(color)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
        )
    }
    
    private func formatNumber(_ number: Int) -> String
    {
        if number >= 1000000
        {
            return String(format: "%.1fM", Double(number) / 1000000.0)
        }
        else if number >= 1000
        {
            return String(format: "%.1fK", Double(number) / 1000.0)
        }
        else
        {
            return "\(number)"
        }
    }
    
    private func formatTime(_ minutes: Int) -> String
    {
        if minutes >= 60
        {
            let _hours = minutes / 60
            let _mins = minutes % 60
            if _mins == 0
            {
                return "\(_hours)h"
            }
            else
            {
                return "\(_hours)h \(_mins)m"
            }
        }
        else
        {
            return "\(minutes)m"
        }
    }
}

private struct QuestionBreakdown
{
    let flashcardReview: Int
    let quiz: Int
    let blocks: Int
}

// MARK: - Achievement Detail View

struct AchievementDetailView: View
{
    let achievement: AchievementInfo
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View
    {
        NavigationStack
        {
            VStack(spacing: 24)
            {
                Spacer()
                
                // achievement card (full size)
                VStack(spacing: 16)
                {
                    ZStack
                    {
                        Circle()
                            .fill(Color.clear)
                            .glassEffect(.regular, in: .circle)
                            .overlay(Circle().stroke(AppColors.borderColor, lineWidth: 1))
                            .frame(width: 140, height: 140)
                        
                        Image(systemName: achievement.icon)
                            .font(.system(size: 52, weight: .semibold))
                            .foregroundStyle(AppColors.accentColor)
                    }
                    
                    VStack(alignment: .center, spacing: 8)
                    {
                        Text(achievement.title)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppColors.primaryText)
                            .multilineTextAlignment(.center)
                        
                        Text(achievement.description)
                            .font(.title3)
                            .foregroundStyle(AppColors.textOpacity70)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    
                    if achievement.points > 0
                    {
                        Text("\(achievement.points) pts")
                            .font(.headline)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(AppColors.accentColor.opacity(0.12)))
                            .overlay(Capsule().stroke(AppColors.borderColor, lineWidth: 1))
                    }
                }
                .padding(32)
                .frame(maxWidth: 400)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 24))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                        .shadow(
                            color: AppColors.textShadowColor,
                            radius: 24,
                            x: 0,
                            y: 16
                        )
                )
                
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColors.background)
            .navigationTitle("Achievement")
            .toolbar
            {
                ToolbarItem(placement: .cancellationAction)
                {
                    Button("Done")
                    {
                        dismiss()
                    }
                }
            }
        }
        .frame(width: 600, height: 600)
    }
}

// MARK: - Due Cards Detail View

struct DueCardsDetailView: View
{
    let sets: [DueCardSetInfo]
    let onSelectSet: (String) -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColors.background
                .ignoresSafeArea()
            
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ScrollView(showsIndicators: false)
            {
                VStack(alignment: .leading, spacing: 24)
                {
                    // Header
                    VStack(alignment: .leading, spacing: 8)
                    {
                        Text("Cards Due Today")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundStyle(AppColors.primaryText)
                        
                        Text("\(sets.map { $0.dueCount }.reduce(0, +)) cards across \(sets.count) set\(sets.count == 1 ? "" : "s")")
                            .font(.body)
                            .foregroundStyle(AppColors.textOpacity70)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    
                    // Sets list
                    if sets.isEmpty
                    {
                        VStack(spacing: 16)
                        {
                            Image(systemName: "checkmark.circle")
                                .font(.system(size: 48, weight: .light))
                                .foregroundStyle(AppColors.textOpacity60)
                            
                            Text("All caught up!")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundStyle(AppColors.primaryText)
                            
                            Text("No cards due today")
                                .font(.body)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                    }
                    else
                    {
                        VStack(alignment: .leading, spacing: 12)
                        {
                            Text("Sets with Due Cards")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 24)
                            
                            VStack(spacing: 8)
                            {
                                ForEach(sets) { setInfo in
                                    Button(action: {
                                        onSelectSet(setInfo.name)
                                    })
                                    {
                                        HStack(spacing: 16)
                                        {
                                            VStack(alignment: .leading, spacing: 4)
                                            {
                                                Text(setInfo.name)
                                                    .font(.body)
                                                    .fontWeight(.semibold)
                                                    .foregroundStyle(AppColors.primaryText)
                                                
                                                Text("\(setInfo.dueCount) card\(setInfo.dueCount == 1 ? "" : "s") due")
                                                    .font(.caption)
                                                    .foregroundStyle(AppColors.textOpacity70)
                                            }
                                            
                                            Spacer()
                                            
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(AppColors.textOpacity60)
                                        }
                                        .padding(16)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(Color.clear)
                                                .glassEffect(.regular, in: .rect(cornerRadius: 16))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .stroke(AppColors.borderColor, lineWidth: 1)
                                        )
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .contentShape(Rectangle())
                                    .padding(.horizontal, 24)
                                }
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
                .padding(.bottom, 24)
            }
            
            // Close button
            Button(action: { dismiss() })
            {
                Image(systemName: "xmark")
                    .foregroundStyle(AppColors.textOpacity85)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(AppColors.cardBackgroundLight)
                            .glassEffect(.regular, in: .circle)
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .padding([.top, .trailing], 16)
        }
        .frame(width: 600, height: 600)
    }
}

// MARK: - Due Card Set Info

struct DueCardSetInfo: Identifiable
{
    let id: Int
    let name: String
    let dueCount: Int
}

