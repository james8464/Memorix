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
        VStack(spacing: 20) {
            // Subtitle
            Text("Progressive study with increasing difficulty")
                .font(.title3)
                .foregroundColor(AppColors.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.top, 60) // Extra padding to account for close button
            
            // Ladder Visualization
            ladderVisualization(hoveredNodeId: $hoveredNodeId)
            
            Spacer()
        }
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
        .frame(height: 500)
        .padding(.horizontal, 40)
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
            let stepY = height / CGFloat(levelCount - 1)
            
            // Calculate all node positions first to ensure proper constraints
            var nodePositions: [CGPoint] = []
            
            for i in 0..<levelCount {
                let baseX = startX + CGFloat(i) * stepX
                let baseY = height - CGFloat(i) * stepY
                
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
        .stroke(AppColors.accentColor, lineWidth: 3)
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
                Circle()
                    .fill(isUnlocked ? (isHovered ? AppColors.accentColor.opacity(0.8) : AppColors.accentColor) : AppColors.secondaryText.opacity(0.3))
                    .frame(width: isHovered ? 55 : 50, height: isHovered ? 55 : 50)
                    .overlay(
                        Circle()
                            .stroke(isCurrent ? AppColors.primaryText : (isHovered ? AppColors.accentColor : AppColors.borderColor), lineWidth: isCurrent ? 3 : (isHovered ? 2 : 1))
                    )
                    .shadow(color: AppColors.shadowColor.opacity(isHovered ? 0.5 : 0.3), radius: isHovered ? 8 : 4, x: 0, y: isHovered ? 4 : 2)
                
                if isUnlocked {
                    Text("\(level.id)")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .scaleEffect(isHovered ? 1.1 : 1.0)
                } else {
                    Image(systemName: "lock.fill")
                        .foregroundColor(AppColors.secondaryText)
                        .scaleEffect(isHovered ? 1.1 : 1.0)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
        .onHover { hovering in
            // Update hover state without animation to avoid layout conflicts
            hoveredNodeId.wrappedValue = hovering ? level.id : nil
        }
        .position(x: position.x, y: position.y)
        .disabled(!isUnlocked)
    }
    
    // MARK: - Level Detail Sheet
    
    func levelDetailSheet(for level: LadderLevel) -> some View {
        VStack(spacing: 0) {
            // Header section
            VStack(spacing: 16) {
                // Icon and title
                VStack(spacing: 8) {
                    Image(systemName: "ladder")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundStyle(AppColors.tertiaryText)
                    
                    Text(level.name)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Text("Level \(level.id)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppColors.tertiaryText)
                }
            }
            .padding(.top, 24)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
            
            // Content section
            VStack(spacing: 20) {
                // Difficulty indicator with visual representation
                VStack(spacing: 12) {
                    HStack {
                        Text("Difficulty")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.tertiaryText)
                        Spacer()
                        Text("\(Int(level.difficulty * 100))%")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                    }
                    
                    // Visual difficulty bar
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(AppColors.inputBackground)
                                .frame(height: 12)
                            
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(AppColors.accentColor)
                                .frame(width: geometry.size.width * level.difficulty, height: 12)
                        }
                    }
                    .frame(height: 12)
                }
                
                // Time and cards info
                VStack(spacing: 16) {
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
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            
            // Action buttons
            VStack(spacing: 12) {
                // Primary action button
                Button(action: {
                    currentLevel = level.id
                    showLevelDetailSheet = false
                    startGame()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Start at this Level")
                            .font(.body.weight(.semibold))
                    }
                    .foregroundStyle(AppColors.primaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AppColors.accentColor)
                    )
                }
                .buttonStyle(.plain)
                
                // Secondary action button
                Button("Cancel") {
                    showLevelDetailSheet = false
                }
                .font(.body.weight(.medium))
                .foregroundStyle(AppColors.secondaryText)
                .frame(height: 44)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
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
        HStack(spacing: 12) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColors.tertiaryText)
                    .frame(width: 20, alignment: .center)
            }
            
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppColors.tertiaryText)
            
            Spacer()
            
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
        }
    }
    
    // MARK: - Main Game View
    
    var gameView: some View {
        HStack(spacing: 20) {
            // Center: Card display
            cardView
            
            // Right: Metrics and controls
            metricsView
        }
        .padding()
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
    
    var cardView: some View {
        VStack(spacing: 20) {
            if let currentCard = currentBatch.indices.contains(currentCardIndex) ? currentBatch[currentCardIndex] : nil {
                // Card content
                VStack(spacing: 15) {
                    Text(showingFront ? currentCard.flashcard.term : currentCard.flashcard.definition)
                        .font(.title2)
                        .fontWeight(.medium)
                        .foregroundColor(AppColors.primaryText)
                        .multilineTextAlignment(.center)
                        .padding()
                        .frame(minHeight: 200)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(AppColors.cardBackground)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                    
                    // Flip button
                    Button(showingFront ? "Show Answer" : "Show Question") {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            showingFront.toggle()
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                
                // Answer buttons (only show when showing answer)
                if !showingFront {
                    HStack(spacing: 20) {
                        Button("Incorrect") {
                            submitAnswer(isCorrect: false)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        
                        Button("Correct") {
                            submitAnswer(isCorrect: true)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }
            } else {
                Text("Loading...")
                    .font(.title)
                    .foregroundColor(AppColors.secondaryText)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(AppColors.cardBackground)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    var metricsView: some View {
        VStack(spacing: 15) {
            // Timer
            VStack {
                Text("Time Remaining")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
                
                Text("\(Int(timeRemaining))s")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(timeRemaining <= 5 ? AppColors.errorColor : AppColors.accentColor)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppColors.cardBackground)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            
            // Round Score
            VStack {
                Text("Round Score")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
                
                Text("\(Int(roundScore * 100))%")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(AppColors.accentColor)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppColors.cardBackground)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            
            // Progress
            VStack {
                Text("Progress")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
                
                ProgressView(value: Double(currentCardIndex), total: Double(currentBatch.count))
                    .progressViewStyle(LinearProgressViewStyle(tint: AppColors.accentColor))
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppColors.cardBackground)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
        }
    }
    
    // MARK: - Button Styles
    
    struct PrimaryButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .foregroundColor(.white)
                .padding()
                .background(AppColors.accentColor)
                .cornerRadius(8)
                .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
        }
    }
    
    struct SecondaryButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .foregroundColor(AppColors.primaryText)
                .padding()
                .background(AppColors.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .cornerRadius(8)
                .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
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
        let stepY = height / CGFloat(levelCount - 1)
        
        let baseX = startX + CGFloat(index) * stepX
        let baseY = height - CGFloat(index) * stepY
        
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
            let prevBaseY = height - CGFloat(prevIndex) * stepY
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
