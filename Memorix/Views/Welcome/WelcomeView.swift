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
    @State private var animationPhase: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme

    // renders the welcome view with animated branding and navigation
    var body: some View
    {
        ZStack
        {
            AppColors.background
                .ignoresSafeArea()

            VStack(spacing: 0)
            {
                Spacer()
                
                // Central icon with floating elements
                ZStack
                {
                    // Floating app icons around the central icon
                    ForEach(0..<6, id: \.self) { index in
                        floatingIcon(at: index)
                    }
                    
                    // Central app icon
                    Image("AppIconImage")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 180, height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 32))
                        .shadow(color: .black.opacity(0.15), radius: 30, x: 0, y: 15)
                        .scaleEffect(1.0 + 0.02 * sin(Double(animationPhase)))
                }
                .frame(height: 300)
                .padding(.bottom, 60)

                // App title
                Text("Memorix")
                    .font(.system(size: 64, weight: .bold, design: .default))
                    .foregroundStyle(AppColors.primaryText)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 40)

                // Sign in button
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
                .padding(.bottom, 20)

                // Description text
                Text("The best place for all your flashcards, notes, and study progress")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 60)
                
                Spacer()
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
                Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()
            ) { _ in
                animationPhase += 0.015
            }
        }
    }
    
    // Creates floating icons around the central app icon
    @ViewBuilder
    private func floatingIcon(at index: Int) -> some View
    {
        let angle = Double(index) * (2 * .pi / 6)
        let radius: CGFloat = 140
        let x = cos(angle + Double(animationPhase) * 0.3) * radius
        let y = sin(angle + Double(animationPhase) * 0.3) * radius
        
        Image(systemName: iconNames[index])
            .font(.system(size: 28, weight: .medium))
            .foregroundStyle(AppColors.accentColorMedium)
            .frame(width: 60, height: 60)
            .background(
                Circle()
                    .fill(AppColors.cardBackgroundLight)
                    .shadow(color: .black.opacity(0.1), radius: 12, x: 0, y: 6)
            )
            .offset(x: x, y: y)
            .scaleEffect(1.0 + 0.1 * sin(Double(animationPhase * 2 + CGFloat(index))))
            .opacity(0.8 + 0.2 * sin(Double(animationPhase + CGFloat(index) * 0.5)))
    }
    
    private let iconNames = [
        "brain.head.profile",
        "book.fill",
        "graduationcap.fill",
        "chart.line.uptrend.xyaxis",
        "timer",
        "star.fill"
    ]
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
