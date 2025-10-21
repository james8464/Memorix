import Foundation
import SwiftUI
import AppKit

struct AchievementsView: View {
    var body: some View {
        VStack {
            Text("Achievements")
                .font(.title)
                .foregroundStyle(AppColors.primaryText)
                .padding()
        }
        .background(AppColors.background)
    }
}

// MARK: - Preview

