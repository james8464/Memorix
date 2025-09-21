import SwiftUI

fileprivate let appBackground = Color(
    red: 28.0 / 255.0,
    green: 28.0 / 255.0,
    blue: 30.0 / 255.0
)
fileprivate let appForeground = Color.white
fileprivate let darkText = Color(
    red: 28.0 / 255.0,
    green: 28.0 / 255.0,
    blue: 30.0 / 255.0
)

struct WelcomeView: View {
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel = WelcomeViewModel()

    var body: some View {
        ZStack {
            // Background
            appBackground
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
                        .blur(radius: 18)
                        .opacity(0.9)

                    // Outer ambient glow ellipse for depth
                    Ellipse()
                        .fill(Color.accentColor.opacity(0.18))
                        .frame(width: 220, height: 60)
                        .blur(radius: 22)
                        .offset(y: 78)
                        .opacity(0.8)

                    // App icon from the asset catalog
                    Image("AppIcon")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 140, height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: Color.black.opacity(0.35), radius: 30, x: 0, y: 18)
                        .accessibilityHidden(true)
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
                        .foregroundStyle(darkText)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 12)
                        .background(appForeground)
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
