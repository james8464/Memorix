//
//  MemoryLadderViews.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import Foundation
import SwiftUI

// MARK: - Memory Ladder UI Components

extension MemoryLadder {
    
    // MARK: - Game Start View
    
    var gameStartView: some View {
        VStack(spacing: 0) {
            // Header for ladder view (goes back to AllDecksView)
            HStack(spacing: 12) {
                Button(action: {
                    onBack?() ?? dismiss()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                
                Text(set.name)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 8)
            
            // Ladder Visualization
            ladderVisualization(hoveredNodeId: $hoveredNodeId)
            
            Spacer()
        }
        .background(Color.clear)
    }
    
    // MARK: - Ladder Visualization
    
    func ladderVisualization(hoveredNodeId: Binding<Int?>) -> some View {
        GeometryReader { geometry in
            ZStack {
                // Background path
                ladderPath(in: geometry)
                
                // Level nodes
                ForEach(LadderLevel.levels) { level in
                    ladderNode(for: level, in: geometry, hoveredNodeId: hoveredNodeId)
                }
            }
        }
        .frame(maxHeight: .infinity)
        .padding(.horizontal, 32)
        .padding(.vertical, 48)
    }
    
    func ladderPath(in geometry: GeometryProxy) -> some View {
        let width = geometry.size.width
        let height = geometry.size.height
        let levelCount = LadderLevel.levels.count
        
        return Path { path in
            // Create a winding path from bottom-left to top-right
            let startX = width * 0.1
            let endX = width * 0.9
            let stepX = (endX - startX) / CGFloat(levelCount - 1)
            
            // Define absolute positions: start near bottom, end near top
            let bottomMargin: CGFloat = 30  // margin from bottom
            let topMargin: CGFloat = 30     // margin from top
            let startY = height - bottomMargin  // first node position
            let endY = topMargin                // last node position
            let stepY = (startY - endY) / CGFloat(levelCount - 1)
            
            // Calculate all node positions first to ensure proper constraints
            var nodePositions: [CGPoint] = []
            
            for i in 0..<levelCount {
                let baseX = startX + CGFloat(i) * stepX
                // Position nodes evenly from bottom to top
                let baseY = startY - CGFloat(i) * stepY
                
                // Add some winding to the path
                let offsetX = sin(CGFloat(i) * 0.8) * 30
                let adjustedX = baseX + offsetX
                
                // Add random offset if available
                let finalX = adjustedX + (levelOffsets.count > i ? levelOffsets[i].width : 0)
                let finalY = baseY + (levelOffsets.count > i ? levelOffsets[i].height : 0)
                
                nodePositions.append(CGPoint(x: finalX, y: finalY))
            }
            
            // Ensure no node is lower than a previous node and maintain minimum vertical spacing
            for i in 1..<nodePositions.count {
                let minY = nodePositions[i-1].y - 40 // Minimum 40pt vertical spacing
                if nodePositions[i].y > minY {
                    nodePositions[i].y = minY
                }
            }
            
            // Draw the path connecting the nodes
            path.move(to: nodePositions[0])
            for i in 1..<nodePositions.count {
                path.addLine(to: nodePositions[i])
            }
        }
        .stroke(AppColors.accentColor, lineWidth: 2)
        .shadow(color: AppColors.accentColor.opacity(0.2), radius: 4, x: 0, y: 2)
    }
    
    func ladderNode(for level: LadderLevel, in geometry: GeometryProxy, hoveredNodeId: Binding<Int?>) -> some View {
        let index = LadderLevel.levels.firstIndex { $0.id == level.id } ?? 0
        let position = calculateNodePosition(for: index, in: geometry)
        
        let isUnlocked = level.id <= currentLevel
        let isCurrent = level.id == currentLevel
        let isHovered = hoveredNodeId.wrappedValue == level.id
        
        return Button(action: {
            if isUnlocked {
                showLevelDetails(level)
            }
        }) {
            ZStack {
                // Background circle with Apple-style design
                Circle()
                    .fill(isUnlocked ? 
                        (isCurrent ? AppColors.accentColor : 
                         (isHovered ? AppColors.accentColor.opacity(0.9) : AppColors.accentColor.opacity(0.7))) : 
                        Color.secondary.opacity(0.2))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .stroke(isCurrent ? Color.white : 
                                   (isHovered ? AppColors.accentColor : Color.secondary.opacity(0.3)), 
                                   lineWidth: isCurrent ? 2 : 1)
                    )
                    .shadow(color: isCurrent ? AppColors.accentColor.opacity(0.3) : 
                            (isHovered ? AppColors.accentColor.opacity(0.2) : Color.black.opacity(0.1)), 
                            radius: isCurrent ? 8 : (isHovered ? 6 : 2), 
                            x: 0, y: isCurrent ? 4 : (isHovered ? 3 : 1))
                
                // Content
                if isUnlocked {
                    Text("\(level.id)")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(isCurrent ? .white : AppColors.primaryText)
                } else {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.2)) {
                hoveredNodeId.wrappedValue = hovering ? level.id : nil
            }
        }
        .scaleEffect(isHovered ? 1.05 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: isHovered)
        .position(x: position.x, y: position.y)
        .disabled(!isUnlocked)
        .accessibilityLabel(isUnlocked ? "Level \(level.id)" : "Level \(level.id) - Locked")
        .accessibilityHint(isUnlocked ? "Tap to view level details" : "Complete previous levels to unlock")
    }
    
    // MARK: - Level Detail Sheet
    
    func levelDetailSheet(for level: LadderLevel) -> some View {
        VStack(spacing: 0) {
            // Header section with Apple-style design
            VStack(spacing: 12) {
                // Icon and title
                VStack(spacing: 6) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(AppColors.accentColor)
                    
                    Text(level.name)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)
                    
                    Text("Level \(level.id)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 20)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            
            // Content section with Apple-style spacing
            VStack(spacing: 16) {
                // Difficulty indicator with Apple-style progress bar
                VStack(spacing: 8) {
                    HStack {
                        Text("Difficulty")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(level.difficulty * 100))%")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                    
                    // Apple-style progress bar
                    ProgressView(value: level.difficulty)
                        .progressViewStyle(LinearProgressViewStyle(tint: AppColors.accentColor))
                        .scaleEffect(x: 1, y: 1.5, anchor: .center)
                }
                
                // Time and cards info with Apple-style list
                VStack(spacing: 12) {
                    detailRow(title: "Time per card", value: "\(Int(level.timeLimit))s", icon: "clock")
                    detailRow(title: "Cards per round", value: "\(level.batchSize)", icon: "rectangle.stack")
                    
                    if level.id > 1 {
                        detailRow(title: "Previous level", value: LadderLevel.levels.first { $0.id == level.id - 1 }?.name ?? "Unknown", icon: "arrow.down")
                    }
                    
                    if level.id < LadderLevel.levels.count {
                        detailRow(title: "Next level", value: LadderLevel.levels.first { $0.id == level.id + 1 }?.name ?? "Unknown", icon: "arrow.up")
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            
            // Action buttons with Apple-style design
            VStack(spacing: 8) {
                // Primary action button
                Button(action: {
                    currentLevel = level.id
                    showLevelDetailSheet = false
                    startGame()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Start Level")
                            .font(.body.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(AppColors.accentColor)
                    )
                }
                .buttonStyle(.plain)
                
                // Secondary action button
                Button("Cancel") {
                    showLevelDetailSheet = false
                }
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(height: 36)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(AppColors.strongBorderColor, lineWidth: 1)
        )
        .frame(maxWidth: 420)
        .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
    }
    
    func detailRow(title: String, value: String, icon: String? = nil) -> some View {
        HStack(spacing: 10) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 16, alignment: .center)
            }
            
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .padding(.vertical, 2)
    }
    
    // MARK: - Main Game View (Matches FlashcardReview Design)
    
    var gameView: some View {
        ZStack {
            AppColors.background
                .ignoresSafeArea()
            VStack(spacing: 18) {
                topBar
                Spacer(minLength: 8)
                cardArea
                controls
                progressButtons
                Spacer(minLength: 8)
            }
            .padding(20)
        }
    }
    
    var ladderView: some View {
        VStack(spacing: 8) {
            Text("Memory Ladder")
                .font(.headline)
                .foregroundColor(AppColors.primaryText)
            
            ForEach(LadderLevel.levels.reversed()) { level in
                ladderLevelView(level: level)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(AppColors.cardBackground)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    func ladderLevelView(level: LadderLevel) -> some View {
        HStack {
            Text(level.name)
                .font(.caption)
                .foregroundColor(level.id == currentLevel ? AppColors.accentColor : AppColors.secondaryText)
            
            Spacer()
            
            if level.id == currentLevel {
                Image(systemName: "arrow.right.circle.fill")
                    .foregroundColor(AppColors.accentColor)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(level.id == currentLevel ? AppColors.accentColor.opacity(0.2) : Color.clear)
        )
    }
    
    // MARK: - Top Bar (Matches FlashcardReview Design)
    
    private var topBar: some View {
        HStack(spacing: 12) {
            Button(action: { 
                // Allow exit if: game not started, game ended, or round successfully persisted
                guard !gameStarted || gameEnded || hasPersistedThisRound else 
                {
                    return
                }
                endSession()
                // Go back to ladder view (not AllDecksView)
                gameStarted = false
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(
                        (!gameStarted || gameEnded || hasPersistedThisRound) ? 
                        AppColors.primaryText : 
                        AppColors.primaryText.opacity(0.3)
                    )
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .disabled(!(!gameStarted || gameEnded || hasPersistedThisRound))
            
            Text(set.name)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
            
            Spacer()
            
            // Progress, Score, and Time indicators
            HStack(spacing: 16) {
                // Time remaining
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Int(timeRemaining))s")
                        .monospacedDigit()
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(timeRemaining <= 5 ? .red : AppColors.accentColor)
                    Text("Time")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                // Score
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Int(roundScore * 100))%")
                        .monospacedDigit()
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppColors.accentColor)
                    Text("Score")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                // Progress
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(currentCardIndex + 1) / \(orderedBatch.count)")
                        .monospacedDigit()
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppColors.secondaryText)
                    Text("Progress")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                // Level
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(currentLevel)")
                        .monospacedDigit()
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppColors.accentColor)
                    Text("Level")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 10))
                )
            }
        }
    }
    
    // MARK: - Card Area (Question Only - No Flip)
    
    private var cardArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular.interactive(),
                    in: .rect(cornerRadius: 22)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
            Group {
                if let currentCard = orderedBatch.indices.contains(currentCardIndex) ? orderedBatch[currentCardIndex] : nil {
                    Text(parseSavedMarkup(currentCard.flashcard.term))
                        .lineLimit(6)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 40)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "rectangle.stack")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppColors.secondaryText)
                        Text("No cards in this set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppColors.tertiaryText)
                    }
                }
            }
        }
        .frame(maxWidth: 820)
        .frame(height: 420)
        .shadow(
            color: AppColors.textShadowColor,
            radius: 20,
            x: 0,
            y: 12
        )
    }
    
    // MARK: - Answer Options (Quiz-style Multiple Choice)
    
    private var controls: some View {
        answerOptionsView()
    }
    
    @ViewBuilder func answerOptionsView() -> some View {
        let columns = [
            GridItem(.flexible(minimum: 140), spacing: 14),
            GridItem(.flexible(minimum: 140), spacing: 14)
        ]
        
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(answerOptions.indices, id: \.self) { optionIndex in
                let optionText = answerOptions[optionIndex]
                
                Button(action: {
                    selectAnswerOption(index: optionIndex)
                }) {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(optionBackgroundColor(index: optionIndex))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
                            )
                        HStack(alignment: .top, spacing: 8) {
                            Text(parseSavedMarkupForOptions(optionText))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .opacity(optionOpacity(index: optionIndex))
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityLabel("Option \(optionIndex + 1): \(optionText)")
                .accessibilityAddTraits(selectedAnswerIndex == optionIndex ? .isSelected : [])
                .disabled(selectedAnswerIndex != nil)
            }
        }
        .frame(maxWidth: 820)
    }
    
    func optionBackgroundColor(index: Int) -> Color {
        if let selectedIndex = selectedAnswerIndex {
            if selectedIndex == index {
                if isAnswerCorrect == true {
                    return AppColors.correctAnswerBackground
                } else {
                    return AppColors.incorrectAnswerBackground
                }
            } else {
                if isAnswerCorrect == false,
                   let currentCard = currentCard {
                    let isCorrectOption = answerOptions.indices.contains(index) && 
                                        answerOptions[index] == currentCard.flashcard.definition
                    if isCorrectOption {
                        return AppColors.correctAnswerBackground
                    }
                }
                return AppColors.defaultAnswerBackground
            }
        }
        return AppColors.selectedAnswerBackground
    }
    
    func optionOpacity(index: Int) -> Double {
        if let selectedIndex = selectedAnswerIndex {
            if selectedIndex == index {
                return 1.0
            } else {
                return 0.55
            }
        }
        return 1.0
    }
    
    // MARK: - Progress Buttons (Empty for MemoryLadder)
    
    private var progressButtons: some View {
        EmptyView()
    }
    
    // MARK: - Markup parsing (for rendering)
    // parses saved lightweight markup into an attributed string for display
    private func parseSavedMarkup(_ s: String) -> AttributedString
    {
        return MarkupParser.parseSavedMarkup(
            s,
            defaultFontSize: 28,
            defaultFontWeight: .regular,
            defaultTextColor: AppColors.primaryText
        )
    }
    
    // MARK: - Markup parsing for answer options (smaller text)
    // parses saved lightweight markup into an attributed string for answer options
    private func parseSavedMarkupForOptions(_ s: String) -> AttributedString
    {
        return MarkupParser.parseSavedMarkup(
            s,
            defaultFontSize: 16,
            defaultFontWeight: .regular,
            defaultTextColor: AppColors.primaryText
        )
    }
    
    
    // MARK: - Button Styles (Apple Design)
    
    struct PrimaryButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .foregroundStyle(.white)
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(AppColors.accentColor)
                )
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }
    
    struct SecondaryButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .foregroundStyle(.primary)
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.secondary.opacity(0.1))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                        )
                )
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }
    
    // MARK: - Helper Functions
    
    /// Calculates node position to avoid complex calculations during layout
    private func calculateNodePosition(for index: Int, in geometry: GeometryProxy) -> CGPoint {
        let width = geometry.size.width
        let height = geometry.size.height
        let levelCount = LadderLevel.levels.count
        
        // Use the same positioning logic as the path
        let startX = width * 0.1
        let endX = width * 0.9
        let stepX = (endX - startX) / CGFloat(levelCount - 1)
        
        // Define absolute positions: start near bottom, end near top
        let bottomMargin: CGFloat = 30  // margin from bottom
        let topMargin: CGFloat = 30     // margin from top
        let startY = height - bottomMargin  // first node position
        let endY = topMargin                // last node position
        let stepY = (startY - endY) / CGFloat(levelCount - 1)
        
        let baseX = startX + CGFloat(index) * stepX
        // Position nodes evenly from bottom to top
        let baseY = startY - CGFloat(index) * stepY
        
        // Add some winding to the path
        let offsetX = sin(CGFloat(index) * 0.8) * 30
        let adjustedX = baseX + offsetX
        
        // Add random offset if available
        let finalX = adjustedX + (levelOffsets.count > index ? levelOffsets[index].width : 0)
        var finalY = baseY + (levelOffsets.count > index ? levelOffsets[index].height : 0)
        
        // Apply the same constraints as the path - ensure no node is lower than previous
        if index > 0 {
            // Calculate the previous node's position to ensure this one is higher
            let prevIndex = index - 1
            let prevBaseX = startX + CGFloat(prevIndex) * stepX
            let prevBaseY = startY - CGFloat(prevIndex) * stepY
            let prevOffsetX = sin(CGFloat(prevIndex) * 0.8) * 30
            let prevAdjustedX = prevBaseX + prevOffsetX
            let _ = prevAdjustedX + (levelOffsets.count > prevIndex ? levelOffsets[prevIndex].width : 0)
            let prevFinalY = prevBaseY + (levelOffsets.count > prevIndex ? levelOffsets[prevIndex].height : 0)
            
            let minY = prevFinalY - 40 // Minimum 40pt vertical spacing
            if finalY > minY {
                finalY = minY
            }
        }
        
        return CGPoint(x: finalX, y: finalY)
    }
    
}
