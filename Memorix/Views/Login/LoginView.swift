
import SwiftUI
import Foundation


// main login view
struct LoginView: SwiftUI.View
{
    @Binding var currentScreen: AppScreen
    @StateObject private var viewModel: LoginViewModel = LoginViewModel()
    @FocusState private var focusedField: Field?
    @State private var cardAppear: Bool = false
    @State private var isPressed: Bool = false
    @State private var isPasswordVisible: Bool = false

    private enum Field
    {
        case username
        case password
    }

    var body: some SwiftUI.View
    {
        VStack(spacing: 0)
        {
            Spacer(minLength: 32)
            VStack(spacing: 28)
            {
                VStack(spacing: 18)
                {
                    ZStack
                    {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .frame(width: 88, height: 88)
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                            .foregroundStyle(AppColors.textOpacity90)
                    }
                    .transition(
                        .scale
                        .combined(with: .opacity)
                    )
                    Text("Sign in")
                        .font(
                            .system(
                                size: 38,
                                weight: .bold,
                                design: .default
                            )
                        )
                        .foregroundStyle(AppColors.primaryText)
                }
                VStack(spacing: 14)
                {
                    TextField(
                        "Username",
                        text: $viewModel.username
                    )
                    .textFieldStyle(.plain)
                    .textContentType(.username)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .fill(AppColors.cardBackground)
                        .background(
                            .ultraThinMaterial.opacity(0.12)
                        )
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .stroke(
                            focusedField == .username
                                ? AppColors.accentColorSemi
                                : AppColors.borderColor,
                            lineWidth: focusedField == .username ? 2 : 1
                        )
                        .animation(
                            .easeInOut(duration: 0.2),
                            value: focusedField
                        )
                    )
                    .foregroundStyle(AppColors.primaryText)
                    .focused($focusedField, equals: .username)
                    .submitLabel(.next)
                    .onSubmit
                    {
                        focusedField = .password
                    }
                    Group
                    {
                        if isPasswordVisible
                        {
                            TextField(
                                "Password",
                                text: $viewModel.password
                            )
                            .textFieldStyle(.plain)
                            .textContentType(.password)
                            .autocorrectionDisabled(true)
                        }
                        else
                        {
                            SecureField(
                                "Password",
                                text: $viewModel.password
                            )
                            .textFieldStyle(.plain)
                            .textContentType(.password)
                            .autocorrectionDisabled(true)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.trailing, 44) // Add trailing padding for the icon
                    .padding(.vertical, 16)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .fill(AppColors.cardBackground)
                        .background(
                            .ultraThinMaterial.opacity(0.12)
                        )
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .stroke(
                            focusedField == .password
                                ? AppColors.accentColorSemi
                                : AppColors.borderColor,
                            lineWidth: focusedField == .password ? 2 : 1
                        )
                        .animation(
                            .easeInOut(duration: 0.2),
                            value: focusedField
                        )
                    )
                    .overlay(
                        // password toggle button
                        HStack
                        {
                            Spacer()
                            Button(action: {
                                isPasswordVisible.toggle()
                            })
                            {
                                Image(systemName: isPasswordVisible ? "eye.slash.fill" : "eye.fill")
                                    .font(.system(size: 16))
                                    .foregroundStyle(AppColors.textOpacity70)
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.plain)
                            .padding(.trailing, 16)
                        }
                    )
                    .foregroundStyle(AppColors.primaryText)
                    .focused($focusedField, equals: .password)
                    .submitLabel(.go)
                    .onSubmit
                    {
                        viewModel.signIn()
                    }
                    
                    // remember me checkbox and forgot password
                    HStack {
                        Button(action: {
                            viewModel.rememberMe.toggle()
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: viewModel.rememberMe ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(viewModel.rememberMe ? AppColors.accentColor : AppColors.textOpacity60)
                                    .font(.system(size: 16))
                                
                                Text("Remember Me")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(AppColors.textOpacity90)
                            }
                        }
                        .buttonStyle(.plain)
                        
                        Spacer()
                        
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2))
                            {
                                currentScreen = .forgotPassword
                            }
                        }) {
                            Text("Forgot Password?")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(AppColors.accentColor)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)
                }
                Button
                {
                    viewModel.signIn()
                }
                label:
                {
                        Text("Sign in")
                        .font(
                            .system(
                                size: 18,
                                weight: .semibold
                            )
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .glassEffect(
                            .regular.tint(Color.accentColor),
                            in: .rect(cornerRadius: 14)
                        )
                        .foregroundStyle(AppColors.primaryText)
                }
                .buttonStyle(.plain)
                .scaleEffect(isPressed ? 0.98 : 1.0)
                .animation(
                    .spring(
                        response: 0.25,
                        dampingFraction: 0.8
                    ),
                    value: isPressed
                )
                .pressEvents(
                    onPress: { isPressed = true },
                    onRelease: { isPressed = false }
                )
                Button
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        currentScreen = .createAccount
                    }
                }
                label:
                {
                    Text("Create account")
                        .font(
                            .system(
                                size: 16,
                                weight: .semibold
                            )
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                            .fill(AppColors.cardBackgroundLight)
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                            .stroke(
                                AppColors.borderColor,
                                lineWidth: 1
                            )
                        )
                        .foregroundStyle(AppColors.textOpacity90)
                }
                .buttonStyle(.plain)
            }
            .padding(28)
            .frame(maxWidth: 480)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .shadow(
                    color: Color.black.opacity(0.35),
                    radius: 30,
                    x: 0,
                    y: 18
                )
            )
            .padding(.horizontal, 28)
            .opacity(cardAppear ? 1 : 0)
            .offset(y: cardAppear ? 0 : 12)
            .animation(
                .easeOut(duration: 0.25),
                value: cardAppear
            )
            .onAppear
            {
                cardAppear = true
            }
            .onChange(of: viewModel.isLoggedIn)
            { _, loggedIn in
                if loggedIn
                {
                    focusedField = nil
                    // Disable animation to prevent NavigationSplitView swipe animation
                    withAnimation(nil)
                    {
                        currentScreen = .home
                    }
                }
            }
            Spacer(minLength: 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .ignoresSafeArea()
        .alert(
            "Unable to Log In",
            isPresented: $viewModel.showLoginError
        )
        {
            Button("OK", role: .cancel)
            {
            }
        }
        message:
        {
            Text(viewModel.loginErrorMessage)
        }
    }
}

// modifier for press events
fileprivate struct PressEvents: SwiftUI.ViewModifier
{
    let onPress: () -> Void
    let onRelease: () -> Void

    func body(content: Content) -> some SwiftUI.View
    {
        content
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in onPress() }
                    .onEnded { _ in onRelease() }
            )
    }
}

// extension to add press events
fileprivate extension SwiftUI.View
{
    func pressEvents(onPress: @escaping () -> Void, onRelease: @escaping () -> Void) -> some SwiftUI.View
    {
        self.modifier(PressEvents(onPress: onPress, onRelease: onRelease))
    }
}
