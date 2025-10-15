import SwiftUI

// view model for welcome screen navigation
final class WelcomeViewModel: ObservableObject
{
    @Published var shouldNavigateToLogin: Bool = false

    // triggers navigation to the login screen
    func goToLogin()
    {
        shouldNavigateToLogin = true
    }
}

// main welcome screen view
struct WelcomeView: View
{
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel = WelcomeViewModel()
    @State private var glowPhase: CGFloat = 0

    // renders the welcome view with animated branding and navigation
    var body: some View
    {
        ZStack
        {
            AppColors.background
                .ignoresSafeArea()

            VStack(spacing: 40)
            {
                ZStack
                {
                    Circle()
                        .fill(
                            RadialGradient(
                                gradient: Gradient(
                                    colors: [
                                        AppColors.accentColorMedium,
                                        AppColors.clear
                                    ]
                                ),
                                center: .center,
                                startRadius: 4,
                                endRadius: 120
                            )
                        )
                        .frame(width: 180, height: 180)
                        .scaleEffect(1.0 + 0.02 * sin(glowPhase))
                        .offset(
                            x: 4 * cos(glowPhase * 0.8),
                            y: 4 * sin(glowPhase * 0.6)
                        )
                        .blur(radius: 18)
                        .opacity(0.9)

                    Ellipse()
                        .fill(AppColors.accentColorLight)
                        .frame(width: 220, height: 60)
                        .blur(radius: 22)
                        .offset(y: 78)
                        .scaleEffect(
                            x: 1.0 + 0.03 * sin(glowPhase * 0.7),
                            y: 1.0 + 0.02 * cos(glowPhase * 0.9)
                        )
                        .offset(x: 6 * sin(glowPhase * 0.5))
                        .opacity(0.8)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .padding(.top, 16)

                Text("Memorix")
                    .font(
                        .system(
                            size: 120,
                            weight: .bold,
                            design: .default
                        )
                    )
                    .foregroundStyle(AppColors.primaryText)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)

                Button
                {
                    viewModel.goToLogin()
                }
                label:
                {
                    Text("Sign in")
                        .fontWeight(.semibold)
                        .foregroundStyle(AppColors.welcomeDarkText)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 12)
                        .background(AppColors.foreground)
                        .cornerRadius(100)
                }
                .buttonStyle(.plain)

                Text(
                    "Your personal space for all your flashcards and study progress"
                )
                .font(.system(size: 16))
                .foregroundStyle(AppColors.textOpacity70)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: viewModel.shouldNavigateToLogin)
            { _, _shouldNav in
                if _shouldNav
                {
                    currentScreen = .login
                }
            }
            .onReceive(
                Timer
                    .publish(
                        every: 1.0 / 30.0,
                        on: .main,
                        in: .common
                    )
                    .autoconnect()
            )
            { _ in
                glowPhase += 0.04
            }
        }
    }
}

#Preview
{
    StatefulPreviewWrapper(AppScreen.welcome)
    { _binding in
        WelcomeView(currentScreen: _binding)
    }
}

// helper for previewing views with bindings
struct StatefulPreviewWrapper<Value, Content: View>: View
{
    @State private var value: Value
    private let content: (Binding<Value>) -> Content

    init(
        _ initialValue: Value,
        @ViewBuilder content: @escaping (Binding<Value>) -> Content
    )
    {
        _value = State(initialValue: initialValue)
        self.content = content
    }

    // renders the content closure with a binding to the state value
    var body: some View
    {
        content($value)
    }
}
