import SwiftUI

struct WelcomeView: View { //OBJECTIVE UA-1.1
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel = WelcomeViewModel()
    @State private var animationPhase: CGFloat = 0

    var body: some View {
        ZStack {
            AppColours.background.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                ZStack {
                    ForEach(0..<6, id: \.self) { index in floatingIcon(at: index) }
                    Image("AppIconImage")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 180, height: 180)
                        .clipShape(ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true))
                        .shadow(color: .black.opacity(0.15), radius: 30, x: 0, y: 15)
                        .scaleEffect(1.0 + 0.02 * sin(Double(animationPhase)))
                }
                .frame(height: 300)
                .padding(.bottom, 60)
                Text("Memorix")
                    .font(.system(size: 64, weight: .bold, design: .default))
                    .foregroundStyle(AppColours.primaryText)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 40)
                Button { viewModel.goToLogin() } label: {
                    Text("Sign in")
                        .fontWeight(.semibold)
                        .foregroundStyle(AppColours.actionText)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 12)
                        .background(AppColours.accentColor)
                        .cornerRadius(100)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 20)
                Text("The best place for all your flashcards, notes, and study progress")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(AppColours.textOpacity70)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 60)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: viewModel.shouldNavigateToLogin) { _, shouldNav in
                if shouldNav {
                    currentScreen = .login
                }
            }
            .onReceive(Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()) { _ in animationPhase += 0.015 }
        }
    }

    @ViewBuilder
    private func floatingIcon(at index: Int) -> some View {
        let _angle = Double(index) * (2 * .pi / 6)
        let _radius: CGFloat = 140
        let _x = cos(_angle + Double(animationPhase) * 0.3) * _radius
        let _y = sin(_angle + Double(animationPhase) * 0.3) * _radius

        Image(systemName: iconNames[index])
            .font(.system(size: 28, weight: .medium))
            .foregroundStyle(AppColours.accentColorMedium)
            .frame(width: 60, height: 60)
            .background(
                Circle()
                    .fill(AppColours.cardBackgroundLight)
                    .shadow(color: .black.opacity(0.1), radius: 12, x: 0, y: 6)
            )
            .offset(x: _x, y: _y)
            .scaleEffect(1.0 + 0.1 * sin(Double(animationPhase * 2 + CGFloat(index))))
            .opacity(0.8 + 0.2 * sin(Double(animationPhase + CGFloat(index) * 0.5)))
    }

    private let iconNames = ["brain.head.profile", "book.fill", "graduationcap.fill", "chart.line.uptrend.xyaxis", "timer", "star.fill"]
}
