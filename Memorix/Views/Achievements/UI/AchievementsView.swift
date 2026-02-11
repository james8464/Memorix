import Foundation
import SwiftUI
import SQLite

struct AchievementsView: SwiftUI.View { //OBJECTIVE AC-5.2
    @StateObject private var vm: AchievementsViewModel = AchievementsViewModel()

    private var totalAchievements: Int { vm.earned.count + vm.locked.count }
    private var totalPoints: Int { vm.earned.reduce(0) { $0 + $1.points } }

    private var progressPercentage: Double {
        guard totalAchievements > 0 else { return 0 }
        return Double(vm.earned.count) / Double(totalAchievements) * 100
    }

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Achievements")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Spacer()
                Picker("Filter", selection: $vm.filter) {
                    ForEach(AchievementsViewModel.Filter.allCases, id: \.self) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
            }
            .padding(.horizontal)
            .padding(.top, 24)

            if totalAchievements > 0 {
                summarySection.padding(.horizontal)
            }

            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 16)], spacing: 16) {
                    if vm.filter == .all || vm.filter == .earned {
                        ForEach(vm.earned, id: \.key) { row in
                            AchievementCard(row: row, isLocked: false)
                        }
                    }
                    if vm.filter == .all || vm.filter == .locked {
                        ForEach(vm.locked, id: \.key) { row in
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
        .onAppear { vm.load() }
    }

    private var summarySection: some SwiftUI.View {
        HStack(spacing: 16) {
            summaryCard(title: "Earned", value: "\(vm.earned.count)/\(totalAchievements)", subtitle: "\(Int(progressPercentage))%")
            summaryCard(title: "Total Points", value: "\(totalPoints)", subtitle: "points")
        }
    }

    private func summaryCard(title: String, value: String, subtitle: String) -> some SwiftUI.View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppColours.textOpacity70)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(value)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColours.primaryText)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppColours.textOpacity70)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .shadow(color: AppColours.textShadowColor, radius: 16, x: 0, y: 8)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
    }
}

private struct AchievementCard: SwiftUI.View {
    let row: AchievementRow
    let isLocked: Bool

    @State private var hoveringCard: Bool = false

    var body: some SwiftUI.View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(isLocked ? AnyShapeStyle(Material.ultraThinMaterial) : AnyShapeStyle(AppColours.accentColor.opacity(0.12)))
                    .overlay(
                        Circle()
                            .stroke(isLocked ? AppColours.borderColor : AppColours.accentColor.opacity(0.4), lineWidth: isLocked ? 1 : 2)
                    )
                    .frame(width: 140, height: 140)
                Image(systemName: row.icon)
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundColor(isLocked ? AppColours.textOpacity50 : AppColours.accentColor)
            }

            VStack(alignment: .center, spacing: 6) {
                Text(row.title)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColours.primaryText)
                    .multilineTextAlignment(.center)
                Text(row.description)
                    .font(.subheadline)
                    .foregroundStyle(AppColours.textOpacity70)
                    .multilineTextAlignment(.center)
            }

            if row.points > 0 {
                Text("\(row.points) pts")
                    .font(.footnote)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(AppColours.accentColor.opacity(0.12)))
                    .overlay(Capsule().stroke(AppColours.borderColor, lineWidth: 1))
            }
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
        .saturation(isLocked ? 0.0 : 1.0)
        .opacity(isLocked ? 0.55 : 1.0)
        .frame(minHeight: 280)
        .contentShape(Rectangle())
        .scaleEffect(hoveringCard ? 1.02 : 1.0)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: hoveringCard)
        .onHover { hoveringCard = $0 }
    }
}
