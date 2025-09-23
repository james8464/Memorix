import SwiftUI

final class WelcomeViewModel: ObservableObject {
    @Published var shouldNavigateToLogin: Bool = false

    func goToLogin() {
        shouldNavigateToLogin = true
    }
}

struct WelcomeView: View {
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel = WelcomeViewModel()
    @State private var glowPhase: CGFloat = 0

    var body: some View {
        ZStack {
            // Background
            AppColors.background
                .ignoresSafeArea()

            VStack(spacing: 40) { // spacing controls gap between title and button
                // App icon with subtle glow (HIG-friendly)
                ZStack {
                    // Soft radial glow behind the icon
                    Circle()
                        .fill(
                            RadialGradient(
                                gradient: Gradient(colors: [Color.accentColor.opacity(0.35), Color.clear]),
                                center: .center,
                                startRadius: 4,
                                endRadius: 120
                            )
                        )
                        .frame(width: 180, height: 180)
                        .scaleEffect(1.0 + 0.02 * sin(glowPhase))
                        .offset(x: 4 * cos(glowPhase * 0.8), y: 4 * sin(glowPhase * 0.6))
                        .blur(radius: 18)
                        .opacity(0.9)

                    // Outer ambient glow ellipse for depth
                    Ellipse()
                        .fill(Color.accentColor.opacity(0.18))
                        .frame(width: 220, height: 60)
                        .blur(radius: 22)
                        .offset(y: 78)
                        .scaleEffect(x: 1.0 + 0.03 * sin(glowPhase * 0.7), y: 1.0 + 0.02 * cos(glowPhase * 0.9))
                        .offset(x: 6 * sin(glowPhase * 0.5))
                        .opacity(0.8)

                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .padding(.top, 16)

                // Title
                Text("Memorix")
                    .font(.system(size: 120, weight: .bold, design: .default))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5) // scales down on smaller screens
                    .accessibilityAddTraits(.isHeader)

                // Sign in button
                Button {
                    viewModel.goToLogin()
                } label: {
                    Text("Sign in")
                        .fontWeight(.semibold)
                        .foregroundStyle(AppColors.welcomeDarkText)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 12)
                        .background(AppColors.foreground)
                        .cornerRadius(100)
                }
                .buttonStyle(.plain)

                // Optional tagline
                Text("Your personal space for all your flashcards and study progress.")
                    .font(.system(size: 16))
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: viewModel.shouldNavigateToLogin) { _, shouldNav in
                if shouldNav {
                    currentScreen = .login
                }
            }
            .onReceive(Timer.publish(every: 1.0/30.0, on: .main, in: .common).autoconnect()) { _ in
                glowPhase += 0.04
            }
        }
    }
}

#Preview {
    StatefulPreviewWrapper(AppScreen.welcome) { binding in
        WelcomeView(currentScreen: binding)
    }
}

// Simple helper to preview bindings
struct StatefulPreviewWrapper<Value, Content: View>: View {
    @State private var value: Value
    private let content: (Binding<Value>) -> Content

    init(_ initialValue: Value, @ViewBuilder content: @escaping (Binding<Value>) -> Content) {
        _value = State(initialValue: initialValue)
        self.content = content
    }

    var body: some View { content($value) }
}
