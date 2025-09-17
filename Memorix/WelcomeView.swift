import SwiftUI

fileprivate let appBackground = Color(red: 0.92, green: 0.68, blue: 0.39)
fileprivate let appForeground = Color(red: 0.99, green: 0.85, blue: 0.56)
fileprivate let darkText = Color(red: 0.25, green: 0.21, blue: 0.20)

struct WelcomeView: View {
    @State private var navigateToLogin = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Memorix")
                    .font(.largeTitle)
                    .bold()
                    .foregroundStyle(Color.white)
                
                Button {
                    navigateToLogin = true
                } label: {
                    Text("Sign in")
                        .fontWeight(.semibold)
                        .foregroundStyle(darkText)
                        .frame(maxWidth: 50, maxHeight: 1)
                        .padding()
                        .background(appForeground)
                        .cornerRadius(100)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
            .background(appBackground)
            .ignoresSafeArea()
            .navigationDestination(isPresented: $navigateToLogin) {
                LoginView()
            }
        }
    }
}

#Preview {
    WelcomeView()
}
