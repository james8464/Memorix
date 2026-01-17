// humanised

import SwiftUI
import Foundation
import SQLite

private struct CalendarDayInfo: Hashable
{
    let day: Int
    let isActive: Bool
    let isToday: Bool
}

struct AchievementInfo
{
    let key: String
    let title: String
    let description: String
    let icon: String
    let points: Int
}

struct StreakDetailView: SwiftUI.View
{
    let activeDays: Set<String>
    let streak: Int
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some SwiftUI.View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColors.background
                .ignoresSafeArea()
            
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ScrollView(showsIndicators: false)
            {
                VStack(alignment: .leading, spacing: 32)
                {
                    // header stats section with improved typography hierarchy
                    HStack(spacing: 48)
                    {
                        // streak stat
                        VStack(alignment: .leading, spacing: 8)
                        {
                            Text("\(streak)")
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(streak > 0 ? .red : AppColors.textOpacity60)
                            
                            Text(streak == 1 ? "Day Streak" : "Days Streak")
                                .font(.title3)
                                .fontWeight(.medium)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        
                        // active days stat
                        VStack(alignment: .trailing, spacing: 8)
                        {
                            Text("\(activeDays.count)")
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(AppColors.accentColor)
                            
                            Text("Total Active Days")
                                .font(.title3)
                                .fontWeight(.medium)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 32)
                    .padding(.trailing, 60) // extra trailing padding to avoid close button overlap
                    
                    // calendar view section with improved spacing
                    VStack(alignment: .leading, spacing: 16)
                    {
                        Text("Activity Calendar")
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundStyle(AppColors.primaryText)
                        
                        CalendarView(activeDays: activeDays)
                    }
                    .padding(.horizontal, 32)
                    .padding(.bottom, 32)
                }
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
            .padding(.top, 24)
            .padding(.trailing, 24)
        }
        .frame(width: 720, height: 640)
    }
}

// MARK: - Calendar View

private struct CalendarView: SwiftUI.View
{
    let activeDays: Set<String>
    
    private var dateFormatter: DateFormatter
    {
        let _f = DateFormatter()
        _f.dateFormat = "yyyy-MM-dd"
        return _f
    }
    
    var body: some SwiftUI.View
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
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
                .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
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
        guard _components.count == 2 else { return monthKey }
        
        guard let _year = Int(_components[0]) else { return monthKey }
        guard let _month = Int(_components[1]) else { return monthKey }
        
        let _dateComponents = DateComponents(year: _year, month: _month, day: 1)
        let _date = Calendar.current.date(from: _dateComponents) ?? Date()
        
        let _formatter = DateFormatter()
        _formatter.dateFormat = "MMMM yyyy"
        return _formatter.string(from: _date)
    }
}

private struct CalendarDayView: SwiftUI.View
{
    let day: Int
    let isActive: Bool
    let isToday: Bool
    
    @State private var isHovered = false
    
    var body: some SwiftUI.View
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
            .animation(.easeInOut(duration: 0.15), value: isHovered)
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

struct QuestionsDetailView: SwiftUI.View
{
    let totalQuestions: Int
    let totalMinutes: Int
    
    @State private var breakdown: QuestionBreakdown?
    @Environment(\.dismiss) private var dismiss
    
    var body: some SwiftUI.View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColors.background
                .ignoresSafeArea()
            
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ScrollView(showsIndicators: false)
            {
                VStack(alignment: .leading, spacing: 32)
                {
                    // header stats with improved typography
                    HStack(spacing: 48)
                    {
                        VStack(alignment: .leading, spacing: 8)
                        {
                            Text(formatNumber(totalQuestions))
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(AppColors.primaryText)
                            
                            Text("Total Questions")
                                .font(.title3)
                                .fontWeight(.medium)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 8)
                        {
                            Text(formatTime(totalMinutes))
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(AppColors.accentColor)
                            
                            Text("Time Played")
                                .font(.title3)
                                .fontWeight(.medium)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 32)
                    .padding(.trailing, 60) // extra trailing padding to avoid close button overlap
                    
                    // breakdown by game mode
                    if let _breakdown = breakdown
                    {
                        VStack(alignment: .leading, spacing: 20)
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
                                    color: SwiftUI.Color.blue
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
                                
                                breakdownRow(
                                    title: "Memory Ladder",
                                    count: _breakdown.memoryLadder,
                                    icon: "brain.head.profile",
                                    color: .orange
                                )
                                
                                breakdownRow(
                                    title: "Tic Tac Toe",
                                    count: _breakdown.ticTacToe,
                                    icon: "gamecontroller",
                                    color: .pink
                                )
                            }
                        }
                        .padding(.horizontal, 32)
                        .padding(.bottom, 32)
                    }
                    else
                    {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    }
                }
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
            .padding(.top, 24)
            .padding(.trailing, 24)
        }
        .frame(width: 720, height: 640)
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
                
                guard let _db = try? Connection(DatabaseManager.databaseURL.path) else { return }
                _ = try? _db.run("PRAGMA foreign_keys = ON;")
                
                // get user id
                var _userId: Int64 = 0
                if let _row = (try? _db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [_username]))?.makeIterator().next()
                {
                    if let _id = _row[0] as? Int64
                    {
                        _userId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _userId = Int64(_id)
                    }
                }
                
                guard _userId != 0 else { return }
                
                // get breakdown
                var _fr = 0
                var _quiz = 0
                var _blocks = 0
                var _memoryLadder = 0
                var _ticTacToe = 0
                
                // flashcard review
                if let _row = (try? _db.prepare("SELECT SUM(cards_reviewed) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                   let _sum = _row[0] as? Int64
                {
                    _fr = Int(_sum)
                }
                else if let _row = (try? _db.prepare("SELECT SUM(cards_reviewed) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                        let _sum = _row[0] as? Int
                {
                    _fr = _sum
                }
                
                // quiz
                if let _row = (try? _db.prepare("SELECT SUM(questions_total) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                   let _sum = _row[0] as? Int64
                {
                    _quiz = Int(_sum)
                }
                else if let _row = (try? _db.prepare("SELECT SUM(questions_total) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                        let _sum = _row[0] as? Int
                {
                    _quiz = _sum
                }
                
                // blocks
                if let _row = (try? _db.prepare("SELECT SUM(questions_total) FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                   let _sum = _row[0] as? Int64
                {
                    _blocks = Int(_sum)
                }
                else if let _row = (try? _db.prepare("SELECT SUM(questions_total) FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                        let _sum = _row[0] as? Int
                {
                    _blocks = _sum
                }
                
                // memory ladder - get session IDs first, then count items
                var _mlSessionIds: [Int64] = []
                if let _stmt = try? _db.prepare("SELECT id FROM ladder_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId])
                {
                    for _row in _stmt
                    {
                        if let _id = _row[0] as? Int64
                        {
                            _mlSessionIds.append(_id)
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _mlSessionIds.append(Int64(_id))
                        }
                    }
                }
                
                // get round IDs for these sessions
                var _mlRoundIds: [Int64] = []
                for _sessionId in _mlSessionIds
                {
                    if let _stmt = try? _db.prepare("SELECT id FROM ladder_rounds WHERE session_id=?;", [_sessionId])
                    {
                        for _row in _stmt
                        {
                            if let _id = _row[0] as? Int64
                            {
                                _mlRoundIds.append(_id)
                            }
                            else if let _id = _row[0] as? Int
                            {
                                _mlRoundIds.append(Int64(_id))
                            }
                        }
                    }
                }
                
                // count items in these rounds
                for _roundId in _mlRoundIds
                {
                    if let _row = (try? _db.prepare("SELECT COUNT(*) FROM ladder_round_items WHERE round_id=?;", [_roundId]))?.makeIterator().next(),
                       let _count = _row[0] as? Int64
                    {
                        _memoryLadder += Int(_count)
                    }
                    else if let _row = (try? _db.prepare("SELECT COUNT(*) FROM ladder_round_items WHERE round_id=?;", [_roundId]))?.makeIterator().next(),
                            let _count = _row[0] as? Int
                    {
                        _memoryLadder += _count
                    }
                }
                
                // tic tac toe - get session IDs first, then sum remediation_count
                var _tttSessionIds: [Int64] = []
                if let _stmt = try? _db.prepare("SELECT id FROM ttt_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId])
                {
                    for _row in _stmt
                    {
                        if let _id = _row[0] as? Int64
                        {
                            _tttSessionIds.append(_id)
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _tttSessionIds.append(Int64(_id))
                        }
                    }
                }
                
                // sum remediation_count for games in these sessions
                for _sessionId in _tttSessionIds
                {
                    if let _row = (try? _db.prepare("SELECT SUM(remediation_count) FROM ttt_games WHERE session_id=?;", [_sessionId]))?.makeIterator().next(),
                       let _sum = _row[0] as? Int64
                    {
                        _ticTacToe += Int(_sum)
                    }
                    else if let _row = (try? _db.prepare("SELECT SUM(remediation_count) FROM ttt_games WHERE session_id=?;", [_sessionId]))?.makeIterator().next(),
                            let _sum = _row[0] as? Int
                    {
                        _ticTacToe += _sum
                    }
                }
                
                let _breakdown = QuestionBreakdown(
                    flashcardReview: _fr,
                    quiz: _quiz,
                    blocks: _blocks,
                    memoryLadder: _memoryLadder,
                    ticTacToe: _ticTacToe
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
    
    private func breakdownRow(title: String, count: Int, icon: String, color: Color) -> some SwiftUI.View
    {
        HStack(spacing: 16)
        {
            ZStack
            {
                Circle()
                    .fill(color.opacity(0.15))
                    .frame(width: 44, height: 44)
                
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(color)
            }
            
            VStack(alignment: .leading, spacing: 4)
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
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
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
    let memoryLadder: Int
    let ticTacToe: Int
}

// MARK: - Achievement Detail View

struct AchievementDetailView: SwiftUI.View
{
    let achievement: AchievementInfo
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some SwiftUI.View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColors.background
                .ignoresSafeArea()
            
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            VStack(spacing: 0)
            {
                Spacer()
                
                // achievement card with improved design
                VStack(spacing: 24)
                {
                    ZStack
                    {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        AppColors.accentColor.opacity(0.2),
                                        AppColors.accentColor.opacity(0.1)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                Circle()
                                    .stroke(
                                        AppColors.accentColor.opacity(0.3),
                                        lineWidth: 2
                                    )
                            )
                            .frame(width: 160, height: 160)
                        
                        Image(systemName: achievement.icon)
                            .font(.system(size: 64, weight: .semibold))
                            .foregroundStyle(AppColors.accentColor)
                    }
                    
                    VStack(alignment: .center, spacing: 12)
                    {
                        Text(achievement.title)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(AppColors.primaryText)
                            .multilineTextAlignment(.center)
                        
                        Text(achievement.description)
                            .font(.title3)
                            .foregroundStyle(AppColors.textOpacity70)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    
                    if achievement.points > 0
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "star.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.yellow)
                            
                            Text("\(achievement.points) points")
                                .font(.headline)
                                .fontWeight(.semibold)
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(AppColors.accentColor.opacity(0.15))
                                .overlay(
                                    Capsule()
                                        .stroke(AppColors.accentColor.opacity(0.3), lineWidth: 1)
                                )
                        )
                    }
                }
                .padding(40)
                .frame(maxWidth: 480)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 28), isUniform: true)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 28), isUniform: true)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                        .shadow(
                            color: AppColors.textShadowColor,
                            radius: 32,
                            x: 0,
                            y: 20
                        )
                )
                
                Spacer()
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
            .padding(.top, 24)
            .padding(.trailing, 24)
        }
        .frame(width: 640, height: 640)
    }
}

// MARK: - Due Cards Detail View

struct DueCardsDetailView: SwiftUI.View
{
    let sets: [DueCardSetInfo]
    let onSelectSet: (String) -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some SwiftUI.View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColors.background
                .ignoresSafeArea()
            
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ScrollView(showsIndicators: false)
            {
                VStack(alignment: .leading, spacing: 24)
                {
                    // Header with improved typography
                    VStack(alignment: .leading, spacing: 8)
                    {
                        Text("Cards Due Today")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundStyle(AppColors.primaryText)
                        
                        Text("\(sets.map { $0.dueCount }.reduce(0, +)) cards across \(sets.count) set\(sets.count == 1 ? "" : "s")")
                            .font(.title3)
                            .foregroundStyle(AppColors.textOpacity70)
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 32)
                    .padding(.trailing, 60) // extra trailing padding to avoid close button overlap
                    
                    // Sets list
                    if sets.isEmpty
                    {
                        VStack(spacing: 20)
                        {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 64, weight: .light))
                                .foregroundStyle(AppColors.accentColor.opacity(0.6))
                            
                            VStack(spacing: 8)
                            {
                                Text("All caught up!")
                                    .font(.title2)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(AppColors.primaryText)
                                
                                Text("No cards due today")
                                    .font(.body)
                                    .foregroundStyle(AppColors.textOpacity70)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 64)
                    }
                    else
                    {
                        VStack(alignment: .leading, spacing: 16)
                        {
                            Text("Sets with Due Cards")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 32)
                            
                            VStack(spacing: 10)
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
                                                    .font(.headline)
                                                    .fontWeight(.semibold)
                                                    .foregroundStyle(AppColors.primaryText)
                                                
                                                Text("\(setInfo.dueCount) card\(setInfo.dueCount == 1 ? "" : "s") due")
                                                    .font(.subheadline)
                                                    .foregroundStyle(AppColors.textOpacity70)
                                            }
                                            
                                            Spacer()
                                            
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(AppColors.textOpacity60)
                                        }
                                        .padding(20)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(
                                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                                .fill(.ultraThinMaterial)
                                                .overlay(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                                        .stroke(AppColors.borderColor, lineWidth: 1)
                                                )
                                        )
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal, 32)
                                }
                            }
                        }
                        .padding(.vertical, 8)
                        .padding(.bottom, 32)
                    }
                }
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
            .padding(.top, 24)
            .padding(.trailing, 24)
        }
        .frame(width: 640, height: 640)
    }
}

// MARK: - Due Card Set Info

struct DueCardSetInfo: Identifiable
{
    let id: Int
    let name: String
    let dueCount: Int
}

