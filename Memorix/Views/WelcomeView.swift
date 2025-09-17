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

    var body: some View {
        ZStack {
            // Background
            appBackground
                .ignoresSafeArea()

            VStack(spacing: 40) { // spacing controls gap between title and button
                // Title
                Text("Memorix")
                    .font(.system(size: 140, weight: .medium, design: .default))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5) // scales down on smaller screens

                // Sign in button
                Button {
                    currentScreen = .login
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
