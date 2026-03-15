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

private struct CalendarSegmentInfo: Hashable
{
    let startIndex: Int
    let endIndex: Int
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
    let hasDoneToday: Bool
    let totalPlayTimeSeconds: Int
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some SwiftUI.View
    {
        let _streakColour: SwiftUI.Color = streak > 0 && hasDoneToday ? .orange : AppColours.textOpacity60

        ZStack(alignment: .topTrailing)
        {
            AppColours.background
                .ignoresSafeArea()
            
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ScrollView(showsIndicators: false)
            {
                VStack(alignment: .leading, spacing: 32)
                {
                    // streak summary
                    HStack(spacing: 48)
                    {
                        VStack(alignment: .leading, spacing: 8)
                        {
                            Text("\(streak)")
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(_streakColour)
                            
                            Text(streak == 1 ? "Day Streak" : "Days Streak")
                                .font(.title3)
                                .fontWeight(.medium)
                                .foregroundStyle(AppColours.textOpacity70)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        
                        VStack(alignment: .trailing, spacing: 8)
                        {
                            Text(formatPlayTime(totalPlayTimeSeconds))
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(AppColours.accentColor)
                                .minimumScaleFactor(0.55)
                                .lineLimit(1)
                            
                            Text("Total Time Played")
                                .font(.title3)
                                .fontWeight(.medium)
                                .foregroundStyle(AppColours.textOpacity70)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 32)

                    // keeps space clear for the close button
                    .padding(.trailing, 60)
                    
                    // activity calendar
                    VStack(alignment: .leading, spacing: 16)
                    {
                        Text("Activity Calendar")
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundStyle(AppColours.primaryText)
                        
                        CalendarView(activeDays: activeDays)
                    }
                    .padding(.horizontal, 32)
                    .padding(.bottom, 32)
                }
            }
            
            // close button
            Button(action: { dismiss() })
            {
                Image(systemName: "xmark")
                    .foregroundStyle(AppColours.textOpacity85)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(AppColours.cardBackgroundLight)
                            .glassEffect(.regular, in: .circle)
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColours.borderColor, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .padding(.top, 24)
            .padding(.trailing, 24)
        }
        .frame(width: 720, height: 640)
    }

    private func formatPlayTime(_ totalSeconds: Int) -> String
    {
        let _hours = totalSeconds / 3600
        let _minutes = (totalSeconds % 3600) / 60

        if _hours > 0
        {
            if _minutes > 0
            {
                return "\(_hours)h \(_minutes)m"
            }

            return "\(_hours)h"
        }

        return "\(_minutes)m"
    }
}

// calendar view

private struct CalendarView: SwiftUI.View
{
    let activeDays: Set<String>

    @State private var monthDate: Date
    @State private var glowLevel = 0.0
    @State private var chargeLevel = 0.0

    private let _cellWidth: CGFloat = 42
    private let _cellHeight: CGFloat = 40

    init(activeDays: Set<String>)
    {
        self.activeDays = activeDays

        let _calendar = Calendar.current
        let _now = Date()
        let _components = _calendar.dateComponents([.year, .month], from: _now)
        let _startOfMonth = _calendar.date(from: _components) ?? _now

        _monthDate = State(initialValue: _startOfMonth)
    }

    private var dateFormatter: DateFormatter
    {
        let _formatter = DateFormatter()
        _formatter.dateFormat = "yyyy-MM-dd"
        return _formatter
    }

    var body: some SwiftUI.View
    {
        let _weeks = getWeeksForMonth()

        return VStack(alignment: .leading, spacing: 14)
        {
            HStack
            {
                monthButton(symbol: "chevron.left", isEnabled: canMoveBackward())
                {
                    moveMonth(by: -1)
                }

                Spacer()

                Text(formatMonthHeader(monthDate))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)

                Spacer()

                monthButton(symbol: "chevron.right", isEnabled: canMoveForward())
                {
                    moveMonth(by: 1)
                }
            }

            HStack(spacing: 0)
            {
                let _dayHeaders = ["S", "M", "T", "W", "T", "F", "S"]

                ForEach(Array(_dayHeaders.enumerated()), id: \.offset)
                { _, _day in
                    Text(_day)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppColours.textOpacity80)
                        .frame(width: _cellWidth, height: 18)
                }
            }
            .frame(maxWidth: .infinity)

            VStack(spacing: 8)
            {
                ForEach(Array(_weeks.enumerated()), id: \.offset)
                { _, _week in
                    CalendarWeekView(days: _week, cellWidth: _cellWidth, cellHeight: _cellHeight, glowLevel: glowLevel, chargeLevel: chargeLevel)
                }
            }
        }
        .padding(18)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
        )
        .onAppear
        {
            glowLevel = 0.0
            chargeLevel = 0.0

            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true))
            {
                glowLevel = 1.0
            }

            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true))
            {
                chargeLevel = 1.0
            }
        }
    }

    private func monthButton(symbol: String, isEnabled: Bool, action: @escaping () -> Void) -> some SwiftUI.View
    {
        return Button(action: action)
        {
            Image(systemName: symbol)
                .foregroundStyle(isEnabled ? AppColours.primaryText : AppColours.textOpacity60)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 30, height: 30)
                .background(
                    Circle()
                        .fill(AppColours.cardBackgroundLight)
                        .glassEffect(.regular, in: .circle)
                )
                .overlay(
                    Circle()
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1.0 : 0.35)
        .disabled(!isEnabled)
    }

    private func canMoveBackward() -> Bool
    {
        if let _firstMonth = getFirstMonthDate()
        {
            return monthDate > _firstMonth
        }

        return false
    }

    private func canMoveForward() -> Bool
    {
        let _calendar = Calendar.current
        let _now = Date()
        let _components = _calendar.dateComponents([.year, .month], from: _now)
        let _currentMonth = _calendar.date(from: _components) ?? _now

        return monthDate < _currentMonth
    }

    private func moveMonth(by value: Int)
    {
        if value < 0 && !canMoveBackward()
        {
            return
        }

        if value > 0 && !canMoveForward()
        {
            return
        }

        if let _newMonth = Calendar.current.date(byAdding: .month, value: value, to: monthDate)
        {
            withAnimation(.easeInOut(duration: 0.2))
            {
                monthDate = _newMonth
            }
        }
    }

    private func getWeeksForMonth() -> [[CalendarDayInfo]]
    {
        var _days: [CalendarDayInfo] = []

        let _calendar = Calendar.current
        let _components = _calendar.dateComponents([.year, .month], from: monthDate)

        guard let _year = _components.year, let _month = _components.month
        else
        {
            return []
        }

        let _firstDayComponents = DateComponents(year: _year, month: _month, day: 1)

        guard let _firstDay = _calendar.date(from: _firstDayComponents)
        else
        {
            return []
        }

        let _firstWeekday = _calendar.component(.weekday, from: _firstDay)
        let _startOffset = _firstWeekday - 1

        for _ in 0..<_startOffset
        {
            _days.append(CalendarDayInfo(day: 0, isActive: false, isToday: false))
        }

        guard let _range = _calendar.range(of: .day, in: .month, for: monthDate)
        else
        {
            return []
        }

        let _today = _calendar.startOfDay(for: Date())

        for _day in _range
        {
            let _dayComponents = DateComponents(year: _year, month: _month, day: _day)
            let _dayDate = _calendar.date(from: _dayComponents) ?? monthDate
            let _dayKey = dateFormatter.string(from: _dayDate)
            let _isActive = activeDays.contains(_dayKey)
            let _isToday = _calendar.isDate(_dayDate, inSameDayAs: _today)

            _days.append(CalendarDayInfo(day: _day, isActive: _isActive, isToday: _isToday))
        }

        while _days.count % 7 != 0
        {
            _days.append(CalendarDayInfo(day: 0, isActive: false, isToday: false))
        }

        var _weeks: [[CalendarDayInfo]] = []
        var _index = 0

        while _index < _days.count
        {
            let _week = Array(_days[_index..<(_index + 7)])
            _weeks.append(_week)
            _index += 7
        }

        return _weeks
    }

    private func getFirstMonthDate() -> Date?
    {
        let _calendar = Calendar.current
        var _firstMonth: Date? = nil

        for _dayKey in activeDays
        {
            if let _date = dateFormatter.date(from: _dayKey)
            {
                let _components = _calendar.dateComponents([.year, .month], from: _date)
                let _monthDate = _calendar.date(from: _components) ?? _date

                if let _currentFirstMonth = _firstMonth
                {
                    if _monthDate < _currentFirstMonth
                    {
                        _firstMonth = _monthDate
                    }
                }
                else
                {
                    _firstMonth = _monthDate
                }
            }
        }

        return _firstMonth
    }

    private func formatMonthHeader(_ date: Date) -> String
    {
        let _formatter = DateFormatter()
        _formatter.dateFormat = "MMMM yyyy"
        return _formatter.string(from: date)
    }
}

private struct CalendarWeekView: SwiftUI.View
{
    let days: [CalendarDayInfo]
    let cellWidth: CGFloat
    let cellHeight: CGFloat
    let glowLevel: Double
    let chargeLevel: Double

    var body: some SwiftUI.View
    {
        let _segments = getSegments()

        return ZStack
        {
            ForEach(0..<_segments.count, id: \.self)
            { _segmentIndex in
                let _segment = _segments[_segmentIndex]
                let _width = CGFloat(_segment.endIndex - _segment.startIndex + 1) * cellWidth
                let _xPosition = (CGFloat(_segment.startIndex) * cellWidth) + (_width / 2)
                let _segmentWidth = _width - 4
                let _shineWidth = min(max(26, _segmentWidth * 0.42), _segmentWidth - 6)
                let _travel = max(0, _segmentWidth - _shineWidth)
                let _chargeOffset = (-_travel / 2) + (CGFloat(chargeLevel) * _travel)

                segmentView(segmentWidth: _segmentWidth, shineWidth: _shineWidth, chargeOffset: _chargeOffset)
                    .position(x: _xPosition, y: cellHeight / 2)
            }

            HStack(spacing: 0)
            {
                ForEach(Array(days.enumerated()), id: \.offset)
                { _, _dayInfo in
                    CalendarDayView(dayInfo: _dayInfo, cellWidth: cellWidth, cellHeight: cellHeight)
                }
            }
        }
        .frame(width: cellWidth * 7, height: cellHeight)
        .frame(maxWidth: .infinity)
    }

    private func getSegments() -> [CalendarSegmentInfo]
    {
        var _segments: [CalendarSegmentInfo] = []
        var _segmentStart: Int? = nil
        var _index = 0

        while _index < days.count
        {
            let _dayInfo = days[_index]

            if _dayInfo.day > 0 && _dayInfo.isActive
            {
                if _segmentStart == nil
                {
                    _segmentStart = _index
                }
            }
            else if let _startIndex = _segmentStart
            {
                _segments.append(CalendarSegmentInfo(startIndex: _startIndex, endIndex: _index - 1))
                _segmentStart = nil
            }

            _index += 1
        }

        if let _startIndex = _segmentStart
        {
            _segments.append(CalendarSegmentInfo(startIndex: _startIndex, endIndex: days.count - 1))
        }

        return _segments
    }

    private func segmentView(segmentWidth: CGFloat, shineWidth: CGFloat, chargeOffset: CGFloat) -> some SwiftUI.View
    {
        let _fillOpacity = 0.13 + (glowLevel * 0.05)
        let _shadowOpacity = 0.06 + (glowLevel * 0.12)
        let _shadowRadius = 9 + (glowLevel * 5)
        let _shineOpacity = 0.16 + (glowLevel * 0.06)
        let _shineColours:
        [
            SwiftUI.Color
        ] =
        [
            AppColours.accentColor.opacity(0.02),
            AppColours.accentColor.opacity(_shineOpacity),
            AppColours.accentColor.opacity(0.02)
        ]
        let _shineGradient = LinearGradient(colors: _shineColours, startPoint: .leading, endPoint: .trailing)

        return ZStack
        {
            Capsule()
                .fill(AppColours.accentColor.opacity(_fillOpacity))
                .frame(width: segmentWidth, height: 30)
                .shadow(color: AppColours.accentColor.opacity(_shadowOpacity), radius: _shadowRadius, x: 0, y: 0)

            Capsule()
                .fill(_shineGradient)
                .frame(width: shineWidth, height: 20)
                .blur(radius: 4)
                .offset(x: chargeOffset)
        }
    }
}

private struct CalendarDayView: SwiftUI.View
{
    let dayInfo: CalendarDayInfo
    let cellWidth: CGFloat
    let cellHeight: CGFloat

    @State private var isHovered = false

    var body: some SwiftUI.View
    {
        return ZStack
        {
            if dayInfo.day > 0
            {
                if dayInfo.isToday
                {
                    Circle()
                        .fill(AppColours.cardBackgroundLight.opacity(dayInfo.isActive ? 0.18 : 0.08))
                        .overlay(
                            Circle()
                                .stroke(AppColours.accentColor.opacity(dayInfo.isActive ? 0.95 : 0.55), lineWidth: dayInfo.isActive ? 2.0 : 1.5)
                        )
                        .frame(width: 30, height: 30)
                }

                Text("\(dayInfo.day)")
                    .font(.system(size: 14, weight: dayInfo.isToday ? .semibold : (dayInfo.isActive ? .medium : .regular)))
                    .foregroundStyle(dayInfo.isActive ? AppColours.primaryText : AppColours.textOpacity80)
            }
        }
        .frame(width: cellWidth, height: cellHeight)
        .scaleEffect(isHovered && dayInfo.day > 0 ? 1.04 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isHovered)
        .onHover
        { _hovering in
            isHovered = _hovering
        }
    }
}


// MARK: - Questions Detail View

struct QuestionsDetailView: SwiftUI.View
{
    let totalQuestions: Int
    
    @State private var breakdown: QuestionBreakdown?
    @Environment(\.dismiss) private var dismiss
    
    var body: some SwiftUI.View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColours.background
                .ignoresSafeArea()
            
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ScrollView(showsIndicators: false)
            {
                VStack(alignment: .leading, spacing: 32)
                {
                    // header stats
                    HStack
                    {
                        VStack(alignment: .leading, spacing: 8)
                        {
                            Text(formatNumber(totalQuestions))
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(AppColours.primaryText)
                            
                            Text("Total Questions")
                                .font(.title3)
                                .fontWeight(.medium)
                                .foregroundStyle(AppColours.textOpacity70)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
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
                                .foregroundStyle(AppColours.primaryText)
                            
                            VStack(spacing: 12)
                            {
                                breakdownRow(title: "Flashcard Review", count: _breakdown.flashcardReview, icon: "square.on.square", color: SwiftUI.Color.blue)
                                
                                breakdownRow(title: "Quiz", count: _breakdown.quiz, icon: "questionmark.circle", color: .green)
                                
                                breakdownRow(title: "Blocks", count: _breakdown.blocks, icon: "square.grid.3x3", color: .purple)
                                
                                breakdownRow(title: "Memory Ladder", count: _breakdown.memoryLadder, icon: "brain.head.profile", color: .orange)
                                
                                breakdownRow(title: "Tic Tac Toe", count: _breakdown.ticTacToe, icon: "gamecontroller", color: .pink)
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
                    .foregroundStyle(AppColours.textOpacity85)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(AppColours.cardBackgroundLight)
                            .glassEffect(.regular, in: .circle)
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColours.borderColor, lineWidth: 1)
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
                _ = try DatabaseManager.checkIfDatabaseExists()
                
                guard let _database = try? Connection(DatabaseManager.databaseURL.path) else { return }
                _ = try? _database.run("PRAGMA foreign_keys = ON;")
                
                let _sqlSelectUserId =
                    """
                    SELECT id
                    FROM users
                    WHERE username=?
                    LIMIT 1;
                    """

                let _sqlSumFlashcardReview =
                    """
                    SELECT SUM(cards_reviewed)
                    FROM flashcard_review_sessions
                    WHERE user_id=? AND ended_at IS NOT NULL;
                    """

                let _sqlSumQuizQuestions =
                    """
                    SELECT SUM(questions_total)
                    FROM quiz_sessions
                    WHERE user_id=? AND ended_at IS NOT NULL;
                    """

                let _sqlSumBlocksQuestions =
                    """
                    SELECT SUM(questions_total)
                    FROM blocks_sessions
                    WHERE user_id=? AND ended_at IS NOT NULL;
                    """

                let _sqlSelectLadderSessionIds =
                    """
                    SELECT id
                    FROM ladder_sessions
                    WHERE user_id=? AND ended_at IS NOT NULL;
                    """

                let _sqlSelectLadderRoundIds =
                    """
                    SELECT id
                    FROM ladder_rounds
                    WHERE session_id=?;
                    """

                let _sqlCountLadderRoundItems =
                    """
                    SELECT COUNT(*)
                    FROM ladder_round_items
                    WHERE round_id=?;
                    """

                let _sqlSelectTTTSessionIds =
                    """
                    SELECT id
                    FROM ttt_sessions
                    WHERE user_id=? AND ended_at IS NOT NULL;
                    """

                let _sqlSumTTTRemediation =
                    """
                    SELECT SUM(remediation_count)
                    FROM ttt_games
                    WHERE session_id=?;
                    """

                // get user id
                var _userId: Int64 = 0
                if let _row = (try? _database.prepare(_sqlSelectUserId, [_username]))?.makeIterator().next()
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
                if let _row = (try? _database.prepare(_sqlSumFlashcardReview, [_userId]))?.makeIterator().next(), let _sum = _row[0] as? Int64
                {
                    _fr = Int(_sum)
                }
                else if let _row = (try? _database.prepare(_sqlSumFlashcardReview, [_userId]))?.makeIterator().next(), let _sum = _row[0] as? Int
                {
                    _fr = _sum
                }
                
                // quiz
                if let _row = (try? _database.prepare(_sqlSumQuizQuestions, [_userId]))?.makeIterator().next(), let _sum = _row[0] as? Int64
                {
                    _quiz = Int(_sum)
                }
                else if let _row = (try? _database.prepare(_sqlSumQuizQuestions, [_userId]))?.makeIterator().next(), let _sum = _row[0] as? Int
                {
                    _quiz = _sum
                }
                
                // blocks
                if let _row = (try? _database.prepare(_sqlSumBlocksQuestions, [_userId]))?.makeIterator().next(), let _sum = _row[0] as? Int64
                {
                    _blocks = Int(_sum)
                }
                else if let _row = (try? _database.prepare(_sqlSumBlocksQuestions, [_userId]))?.makeIterator().next(), let _sum = _row[0] as? Int
                {
                    _blocks = _sum
                }
                
                // memory ladder - get session IDs first, then count items
                var _mlSessionIds: [Int64] = []
                if let _statement = try? _database.prepare(_sqlSelectLadderSessionIds, [_userId])
                {
                    for _row in _statement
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
                    if let _statement = try? _database.prepare(_sqlSelectLadderRoundIds, [_sessionId])
                    {
                        for _row in _statement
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
                    if let _row = (try? _database.prepare(_sqlCountLadderRoundItems, [_roundId]))?.makeIterator().next(), let _count = _row[0] as? Int64
                    {
                        _memoryLadder += Int(_count)
                    }
                    else if let _row = (try? _database.prepare(_sqlCountLadderRoundItems, [_roundId]))?.makeIterator().next(), let _count = _row[0] as? Int
                    {
                        _memoryLadder += _count
                    }
                }
                
                // tic tac toe - get session IDs first, then sum remediation_count
                var _tttSessionIds: [Int64] = []
                if let _statement = try? _database.prepare(_sqlSelectTTTSessionIds, [_userId])
                {
                    for _row in _statement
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
                    if let _row = (try? _database.prepare(_sqlSumTTTRemediation, [_sessionId]))?.makeIterator().next(), let _sum = _row[0] as? Int64
                    {
                        _ticTacToe += Int(_sum)
                    }
                    else if let _row = (try? _database.prepare(_sqlSumTTTRemediation, [_sessionId]))?.makeIterator().next(), let _sum = _row[0] as? Int
                    {
                        _ticTacToe += _sum
                    }
                }
                
                let _breakdown = QuestionBreakdown(flashcardReview: _fr, quiz: _quiz, blocks: _blocks, memoryLadder: _memoryLadder, ticTacToe: _ticTacToe)
                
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
                    .foregroundStyle(AppColours.primaryText)
                
                Text("\(formatNumber(count)) questions")
                    .font(.subheadline)
                    .foregroundStyle(AppColours.textOpacity70)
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
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
        )
    }
    
    private func formatNumber(_ number: Int) -> String
    {
        if number >= 1000000 {return String(format: "%.1fM", Double(number) / 1000000.0)}
        else if number >= 1000
        {
            return String(format: "%.1fK", Double(number) / 1000.0)
        }
        else
        {
            return "\(number)"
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
            AppColours.background
                .ignoresSafeArea()
            
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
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
                            .fill(LinearGradient( colors: [ AppColours.accentColor.opacity(0.2), AppColours.accentColor.opacity(0.1) ], startPoint: .topLeading, endPoint: .bottomTrailing)
                            )
                            .overlay(Circle() .stroke( AppColours.accentColor.opacity(0.3), lineWidth: 2)
                            )
                            .frame(width: 160, height: 160)
                        
                        Image(systemName: achievement.icon)
                            .font(.system(size: 64, weight: .semibold))
                            .foregroundStyle(AppColours.accentColor)
                    }
                    
                    VStack(alignment: .center, spacing: 12)
                    {
                        Text(achievement.title)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(AppColours.primaryText)
                            .multilineTextAlignment(.center)
                        
                        Text(achievement.description)
                            .font(.title3)
                            .foregroundStyle(AppColours.textOpacity70)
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
                                .fill(AppColours.accentColor.opacity(0.15))
                                .overlay(
                                    Capsule()
                                        .stroke(AppColours.accentColor.opacity(0.3), lineWidth: 1)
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
                                .stroke(AppColours.borderColor, lineWidth: 1)
                        )
                        .shadow(color: AppColours.textShadowColor, radius: 32, x: 0, y: 20)
                )
                
                Spacer()
            }
            
            // Close button in top trailing corner
            Button(action: { dismiss() })
            {
                Image(systemName: "xmark")
                    .foregroundStyle(AppColours.textOpacity85)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(AppColours.cardBackgroundLight)
                            .glassEffect(.regular, in: .circle)
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColours.borderColor, lineWidth: 1)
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
            AppColours.background
                .ignoresSafeArea()
            
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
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
                            .foregroundStyle(AppColours.primaryText)
                        
                        Text("\(sets.map { $0.dueCount }.reduce(0, +)) cards across \(sets.count) set\(sets.count == 1 ? "" : "s")")
                            .font(.title3)
                            .foregroundStyle(AppColours.textOpacity70)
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
                                .foregroundStyle(AppColours.accentColor.opacity(0.6))
                            
                            VStack(spacing: 8)
                            {
                                Text("All caught up!")
                                    .font(.title2)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(AppColours.primaryText)
                                
                                Text("No cards due today")
                                    .font(.body)
                                    .foregroundStyle(AppColours.textOpacity70)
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
                                .foregroundStyle(AppColours.primaryText)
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
                                                    .foregroundStyle(AppColours.primaryText)
                                                
                                                Text("\(setInfo.dueCount) card\(setInfo.dueCount == 1 ? "" : "s") due")
                                                    .font(.subheadline)
                                                    .foregroundStyle(AppColours.textOpacity70)
                                            }
                                            
                                            Spacer()
                                            
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(AppColours.textOpacity60)
                                        }
                                        .padding(20)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(
                                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                                .fill(.ultraThinMaterial)
                                                .overlay(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                                        .stroke(AppColours.borderColor, lineWidth: 1)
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
                    .foregroundStyle(AppColours.textOpacity85)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(AppColours.cardBackgroundLight)
                            .glassEffect(.regular, in: .circle)
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColours.borderColor, lineWidth: 1)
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
