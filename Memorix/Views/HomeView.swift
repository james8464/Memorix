import SwiftUI

struct HomeView: View {
    var body: some View {
        HStack(spacing: 16) {
            // Sidebar
            VStack(alignment: .leading, spacing: 12) {
                // Placeholder header/icon
                HStack(spacing: 10) {
                    Image(systemName: "square.grid.2x2")
                        .imageScale(.large)
                        .foregroundStyle(Color.white.opacity(0.9))
                    Text("Overview")
                        .font(.headline)
                        .foregroundStyle(Color.white)
                }
                .padding(.bottom, 8)
                Divider().overlay(Color.white.opacity(0.15))

                // Placeholder nav items
                VStack(alignment: .leading, spacing: 8) {
                    Label("All Decks", systemImage: "tray.full")
                        .foregroundStyle(Color.white.opacity(0.9))
                    Label("Due Today", systemImage: "calendar")
                        .foregroundStyle(Color.white.opacity(0.9))
                    Label("New Cards", systemImage: "sparkles")
                        .foregroundStyle(Color.white.opacity(0.9))
                    Label("Stats", systemImage: "chart.bar")
                        .foregroundStyle(Color.white.opacity(0.9))
                }
                .font(.subheadline)

                Spacer()
            }
            .padding(16)
            .frame(maxHeight: .infinity, alignment: .top)
            .frame(width: 170, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
                    .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
            )
            .padding(.top, 40)
            .padding(.bottom, 10)
            .padding(.leading, 10)

            // Main content placeholder for dashboard
            VStack(alignment: .leading, spacing: 16) {
                Text("Dashboard")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color.white)
                Text("Your study hub will appear here.")
                    .foregroundStyle(Color.white.opacity(0.8))
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 12)
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .ignoresSafeArea()
    }
}

#Preview {
    HomeView()
}
