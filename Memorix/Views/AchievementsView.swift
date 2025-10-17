import SwiftUI

struct AchievementsView: View {
    @State private var achievements: [Achievement] = []
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                headerSection
                
                // Achievements Grid
                achievementsGrid
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(AppColors.background)
        .onAppear {
            loadAchievements()
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(AppColors.accentColor)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Achievements")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Text("Track your learning progress")
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textOpacity70)
                }
                
                Spacer()
            }
            
            // Progress Summary
            HStack(spacing: 20) {
                progressCard(
                    title: "Completed",
                    value: "\(achievements.filter { $0.isUnlocked }.count)",
                    total: "\(achievements.count)",
                    icon: "checkmark.circle.fill",
                    color: AppColors.accentColor
                )
                
                progressCard(
                    title: "In Progress",
                    value: "\(achievements.filter { !$0.isUnlocked && $0.progress > 0 }.count)",
                    total: "\(achievements.count)",
                    icon: "clock.fill",
                    color: AppColors.statusOrange
                )
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Achievements Grid
    
    private var achievementsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 16) {
            ForEach(achievements) { achievement in
                achievementCard(achievement: achievement)
            }
        }
    }
    
    // MARK: - Helper Views
    
    private func progressCard(title: String, value: String, total: String, icon: String, color: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(color)
            
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(AppColors.primaryText)
            
            Text(title)
                .font(.caption)
                .foregroundStyle(AppColors.textOpacity70)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppColors.cardBackgroundLight)
        )
    }
    
    private func achievementCard(achievement: Achievement) -> some View {
        VStack(spacing: 12) {
            // Achievement Icon
            ZStack {
                Circle()
                    .fill(achievement.isUnlocked ? AppColors.accentColor : AppColors.cardBackgroundLight)
                    .frame(width: 60, height: 60)
                
                Image(systemName: achievement.icon)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(achievement.isUnlocked ? .white : AppColors.textOpacity60)
            }
            
            // Achievement Details
            VStack(spacing: 4) {
                Text(achievement.title)
                    .font(.headline)
                    .foregroundStyle(AppColors.primaryText)
                    .multilineTextAlignment(.center)
                
                Text(achievement.description)
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            
            // Progress Bar (if not unlocked)
            if !achievement.isUnlocked && achievement.progress > 0 {
                VStack(spacing: 4) {
                    HStack {
                        Text("Progress")
                            .font(.caption2)
                            .foregroundStyle(AppColors.textOpacity60)
                        Spacer()
                        Text("\(Int(achievement.progress * 100))%")
                            .font(.caption2)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                    
                    ProgressView(value: achievement.progress)
                        .progressViewStyle(LinearProgressViewStyle(tint: AppColors.accentColor))
                }
            }
            
            // Status Badge
            if achievement.isUnlocked {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(AppColors.accentColor)
                    
                    Text("Unlocked")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppColors.accentColor)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(achievement.isUnlocked ? AppColors.accentColor : AppColors.borderColor, lineWidth: 1)
        )
        .scaleEffect(achievement.isUnlocked ? 1.0 : 0.95)
        .opacity(achievement.isUnlocked ? 1.0 : 0.8)
    }
    
    // MARK: - Data Loading
    
    private func loadAchievements() {
        // Sample achievements data - in a real app, this would come from a database or API
        achievements = [
            Achievement(
                id: "first_set",
                title: "First Steps",
                description: "Create your first flashcard set",
                icon: "plus.circle.fill",
                isUnlocked: true,
                progress: 1.0
            ),
            Achievement(
                id: "study_streak_7",
                title: "Week Warrior",
                description: "Study for 7 days in a row",
                icon: "flame.fill",
                isUnlocked: false,
                progress: 0.6
            ),
            Achievement(
                id: "quiz_master",
                title: "Quiz Master",
                description: "Complete 50 quiz sessions",
                icon: "questionmark.circle.fill",
                isUnlocked: false,
                progress: 0.3
            ),
            Achievement(
                id: "memory_champion",
                title: "Memory Champion",
                description: "Achieve 90% accuracy in Memory Maze",
                icon: "brain.head.profile",
                isUnlocked: false,
                progress: 0.0
            ),
            Achievement(
                id: "blocks_builder",
                title: "Blocks Builder",
                description: "Complete 25 Blocks game sessions",
                icon: "square.grid.3x3.fill",
                isUnlocked: false,
                progress: 0.1
            ),
            Achievement(
                id: "tic_tac_pro",
                title: "Tic-Tac Pro",
                description: "Win 10 TicTacToe games",
                icon: "grid",
                isUnlocked: false,
                progress: 0.0
            ),
            Achievement(
                id: "card_collector",
                title: "Card Collector",
                description: "Create 100 flashcards",
                icon: "rectangle.stack.fill",
                isUnlocked: false,
                progress: 0.2
            ),
            Achievement(
                id: "speed_demon",
                title: "Speed Demon",
                description: "Complete a quiz in under 30 seconds",
                icon: "bolt.fill",
                isUnlocked: false,
                progress: 0.0
            )
        ]
    }
}

// MARK: - Achievement Model

struct Achievement: Identifiable {
    let id: String
    let title: String
    let description: String
    let icon: String
    let isUnlocked: Bool
    let progress: Double // 0.0 to 1.0
}

// MARK: - Preview

#Preview {
    AchievementsView()
}
