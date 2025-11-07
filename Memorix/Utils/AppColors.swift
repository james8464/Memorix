import SwiftUI
import AppKit

public enum AppColors
{
    // MARK: - Theme Resolution
    
    /// Determines if we should use light mode colors
    /// - If theme is "Light" → true
    /// - If theme is "Dark" → false
    /// - If theme is "System" → check macOS appearance
    private static var isLightMode: Bool {
        let settings = UserSettingsManager.shared.settings.theme
        switch settings {
        case .light:
            return true
        case .dark:
            return false
        case .system:
            // Check macOS system appearance
            // First try bestMatch which is the most reliable
            let appearance = NSApp.effectiveAppearance
            if let bestMatch = appearance.bestMatch(from: [.aqua, .darkAqua]) {
                return bestMatch == .aqua
            }
            // Fallback: check appearance name string
            let appearanceName = appearance.name.rawValue
            // NSAppearance.Name.aqua.rawValue is "NSAppearanceNameAqua"
            // NSAppearance.Name.darkAqua.rawValue is "NSAppearanceNameDarkAqua"
            if appearanceName == NSAppearance.Name.aqua.rawValue {
                return true
            }
            if appearanceName == NSAppearance.Name.darkAqua.rawValue {
                return false
            }
            // Additional fallback: check if it contains "Dark"
            return !appearanceName.contains("Dark")
        }
    }
    
    // MARK: - Color Theme Definitions
    
    /// Dark mode color definitions
    private struct DarkModeColors {
        static let background = Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
        static let foreground = Color.white
        static let darkText = Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
        static let overlayBackground = Color.black.opacity(0.95)
        static let lightBackground = Color.white.opacity(0.06)
        static let subtleBackground = Color.white.opacity(0.04)
        static let borderColor = Color.white.opacity(0.10)
        static let strongBorderColor = Color.white.opacity(0.12)
        static let primaryText = Color.white
        static let secondaryText = Color.white.opacity(0.85)
        static let tertiaryText = Color.white.opacity(0.8)
        static let subtleText = Color.white.opacity(0.2)
        static let inputBackground = Color.white.opacity(0.08)
        static let inputBorder = Color.primary.opacity(0.1)
        static let cardBackground = Color.white.opacity(0.04)
        static let cardBackgroundLight = Color.white.opacity(0.06)
        static let cardBackgroundMedium = Color.white.opacity(0.08)
        static let cardBackgroundStrong = Color.white.opacity(0.12)
        static let selectionBackground = Color.white.opacity(0.12)
        static let selectionBorder = Color.white.opacity(0.20)
        static let highlightBackground = Color.white.opacity(0.15)
        static let dividerColor = Color.white.opacity(0.08)
        static let strongDividerColor = Color.white.opacity(0.15)
        static let subtleDividerColor = Color.white.opacity(0.5)
        static let textShadowColor = Color.black.opacity(0.25)
        static let shadowColor = Color.black.opacity(0.2)
        static let importBackground = Color.black
        static let ticTacToeBoardBackground = Color.white.opacity(0.05)
        static let ticTacToeCellHover = Color.white.opacity(0.1)
        static let ticTacToeGridColor = Color.white.opacity(0.3)
        static let selectedAnswerBackground = Color.white.opacity(0.08)
        static let defaultAnswerBackground = Color.white.opacity(0.06)
        static let scoreButtonBorder = Color.white.opacity(0.15)
        static let importBorder = Color.white.opacity(0.18)
    }
    
    /// Light mode color definitions following Apple HIG
    private struct LightModeColors {
        // Background colors - Apple HIG recommends systemGray6 (249, 249, 249) for light backgrounds
        static let background = Color(red: 249.0 / 255.0, green: 249.0 / 255.0, blue: 249.0 / 255.0)
        static let foreground = Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
        static let darkText = Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
        static let overlayBackground = Color.white.opacity(0.98)
        // Light backgrounds use subtle gray tints
        static let lightBackground = Color(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 247.0 / 255.0) // systemGray5
        static let subtleBackground = Color(red: 247.0 / 255.0, green: 247.0 / 255.0, blue: 250.0 / 255.0)
        // Borders use darker grays for visibility on light backgrounds
        static let borderColor = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0).opacity(0.29) // systemGray4
        static let strongBorderColor = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0).opacity(0.36)
        // Text colors - dark text on light backgrounds
        static let primaryText = Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
        static let secondaryText = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0) // systemGray
        static let tertiaryText = Color(red: 99.0 / 255.0, green: 99.0 / 255.0, blue: 102.0 / 255.0) // systemGray2
        static let subtleText = Color(red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0).opacity(0.6) // systemGray3
        // Input fields - white with subtle borders
        static let inputBackground = Color.white
        static let inputBorder = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0).opacity(0.29)
        // Card backgrounds - white with subtle elevation
        static let cardBackground = Color.white
        static let cardBackgroundLight = Color.white
        static let cardBackgroundMedium = Color(red: 247.0 / 255.0, green: 247.0 / 255.0, blue: 250.0 / 255.0)
        static let cardBackgroundStrong = Color(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 247.0 / 255.0)
        // Selection colors - subtle blue tint
        static let selectionBackground = Color(red: 0.0, green: 122.0 / 255.0, blue: 1.0).opacity(0.1)
        static let selectionBorder = Color(red: 0.0, green: 122.0 / 255.0, blue: 1.0).opacity(0.3)
        static let highlightBackground = Color(red: 0.0, green: 122.0 / 255.0, blue: 1.0).opacity(0.15)
        // Dividers - subtle gray lines
        static let dividerColor = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0).opacity(0.29)
        static let strongDividerColor = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0).opacity(0.36)
        static let subtleDividerColor = Color(red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0).opacity(0.5)
        // Shadows - subtle on light mode
        static let textShadowColor = Color.black.opacity(0.1)
        static let shadowColor = Color.black.opacity(0.1)
        static let importBackground = Color.white
        static let ticTacToeBoardBackground = Color(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 247.0 / 255.0)
        static let ticTacToeCellHover = Color(red: 0.0, green: 122.0 / 255.0, blue: 1.0).opacity(0.1)
        static let ticTacToeGridColor = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0).opacity(0.3)
        static let selectedAnswerBackground = Color(red: 0.0, green: 122.0 / 255.0, blue: 1.0).opacity(0.1)
        static let defaultAnswerBackground = Color(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 247.0 / 255.0)
        static let scoreButtonBorder = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0).opacity(0.29)
        static let importBorder = Color(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0).opacity(0.36)
    }
    
    // MARK: - Blocks Game Colors
    
    /// Colors for block pieces in the Blocks game (theme-independent)
    public static let blockColors: [Color] = [
        .blue,
        .green,
        .orange,
        .purple,
        .red,
        .pink,
        .cyan,
        .mint,
        .indigo,
        .teal
    ]
    
    /// Default block color fallback
    public static let defaultBlockColor = Color.blue
    
    // MARK: - Background Colors
    
    /// Primary app background
    public static var background: Color {
        isLightMode ? LightModeColors.background : DarkModeColors.background
    }
    
    /// Primary foreground for text/icons
    public static var foreground: Color {
        isLightMode ? LightModeColors.foreground : DarkModeColors.foreground
    }
    
    /// Dark text colour for light surfaces
    public static var darkText: Color {
        isLightMode ? LightModeColors.darkText : DarkModeColors.darkText
    }
    
    // Welcome screen specific aliases (kept for backwards compatibility)
    public static var appBackground: Color {
        background
    }
    
    public static var appForeground: Color {
        foreground
    }
    
    public static var welcomeDarkText: Color {
        darkText
    }
    
    // MARK: - Text Colors
    
    /// Primary text color
    public static var primaryText: Color {
        isLightMode ? LightModeColors.primaryText : DarkModeColors.primaryText
    }
    
    /// Secondary text color
    public static var secondaryText: Color {
        isLightMode ? LightModeColors.secondaryText : DarkModeColors.secondaryText
    }
    
    /// Tertiary text color
    public static var tertiaryText: Color {
        isLightMode ? LightModeColors.tertiaryText : DarkModeColors.tertiaryText
    }
    
    /// Very transparent text color
    public static var subtleText: Color {
        isLightMode ? LightModeColors.subtleText : DarkModeColors.subtleText
    }
    
    // MARK: - UI Component Colors
    
    /// Semi-transparent background for overlays
    public static var overlayBackground: Color {
        isLightMode ? LightModeColors.overlayBackground : DarkModeColors.overlayBackground
    }
    
    /// Light background for UI elements
    public static var lightBackground: Color {
        isLightMode ? LightModeColors.lightBackground : DarkModeColors.lightBackground
    }
    
    /// Very light background for subtle elements
    public static var subtleBackground: Color {
        isLightMode ? LightModeColors.subtleBackground : DarkModeColors.subtleBackground
    }
    
    /// Border color for UI elements
    public static var borderColor: Color {
        isLightMode ? LightModeColors.borderColor : DarkModeColors.borderColor
    }
    
    /// Stronger border color for emphasis
    public static var strongBorderColor: Color {
        isLightMode ? LightModeColors.strongBorderColor : DarkModeColors.strongBorderColor
    }
    
    /// Input field background
    public static var inputBackground: Color {
        isLightMode ? LightModeColors.inputBackground : DarkModeColors.inputBackground
    }
    
    /// Input field border
    public static var inputBorder: Color {
        isLightMode ? LightModeColors.inputBorder : DarkModeColors.inputBorder
    }
    
    /// Shadow color for overlays
    public static var shadowColor: Color {
        isLightMode ? LightModeColors.shadowColor : DarkModeColors.shadowColor
    }
    
    /// Text shadow color
    public static var textShadowColor: Color {
        isLightMode ? LightModeColors.textShadowColor : DarkModeColors.textShadowColor
    }
    
    // MARK: - Feedback Colors
    
    /// Success/Correct answer color (theme-independent)
    public static let successColor = Color.green
    
    /// Error/Wrong answer color (theme-independent)
    public static let errorColor = Color.red
    
    /// Success background (transparent)
    public static var successBackground: Color {
        Color.green.opacity(isLightMode ? 0.15 : 0.2)
    }
    
    /// Error background (transparent)
    public static var errorBackground: Color {
        Color.red.opacity(isLightMode ? 0.15 : 0.2)
    }
    
    /// Success border (more transparent)
    public static var successBorder: Color {
        Color.green.opacity(isLightMode ? 0.25 : 0.3)
    }
    
    /// Error border (more transparent)
    public static var errorBorder: Color {
        Color.red.opacity(isLightMode ? 0.25 : 0.3)
    }
    
    /// Warning/Attention color (amber) (theme-independent)
    public static let warningColor = Color.orange
    
    /// Default button background
    public static var buttonBackground: Color {
        Color.blue.opacity(isLightMode ? 0.2 : 0.3)
    }
    
    // MARK: - Flashcard Review Colors
    
    /// Score button colors for different difficulty levels
    public static var perfectScoreColor: Color {
        Color.green.opacity(isLightMode ? 0.2 : 0.3)
    }
    
    public static var goodScoreColor: Color {
        Color.blue.opacity(isLightMode ? 0.2 : 0.3)
    }
    
    public static var hardScoreColor: Color {
        Color.orange.opacity(isLightMode ? 0.2 : 0.3)
    }
    
    public static var blackoutScoreColor: Color {
        Color.red.opacity(isLightMode ? 0.2 : 0.3)
    }
    
    /// Score button border color
    public static var scoreButtonBorder: Color {
        isLightMode ? LightModeColors.scoreButtonBorder : DarkModeColors.scoreButtonBorder
    }
    
    /// Disabled button opacity
    public static let disabledButtonOpacity = 0.6
    
    // MARK: - Quiz Game Colors
    
    /// Correct answer background color
    public static var correctAnswerBackground: Color {
        Color.green.opacity(isLightMode ? 0.25 : 0.35)
    }
    
    /// Incorrect answer background color
    public static var incorrectAnswerBackground: Color {
        Color.red.opacity(isLightMode ? 0.25 : 0.35)
    }
    
    /// Selected answer background color
    public static var selectedAnswerBackground: Color {
        isLightMode ? LightModeColors.selectedAnswerBackground : DarkModeColors.selectedAnswerBackground
    }
    
    /// Default answer background color
    public static var defaultAnswerBackground: Color {
        isLightMode ? LightModeColors.defaultAnswerBackground : DarkModeColors.defaultAnswerBackground
    }
    
    // MARK: - View-Specific Colors
    
    /// Accent color with opacity variations (theme-independent, uses system accent)
    public static let accentColor = Color.accentColor
    
    public static var accentColorLight: Color {
        Color.accentColor.opacity(isLightMode ? 0.15 : 0.18)
    }
    
    public static var accentColorMedium: Color {
        Color.accentColor.opacity(isLightMode ? 0.25 : 0.35)
    }
    
    public static var accentColorSemi: Color {
        Color.accentColor.opacity(isLightMode ? 0.4 : 0.5)
    }
    
    /// Divider colors
    public static var dividerColor: Color {
        isLightMode ? LightModeColors.dividerColor : DarkModeColors.dividerColor
    }
    
    public static var strongDividerColor: Color {
        isLightMode ? LightModeColors.strongDividerColor : DarkModeColors.strongDividerColor
    }
    
    public static var subtleDividerColor: Color {
        isLightMode ? LightModeColors.subtleDividerColor : DarkModeColors.subtleDividerColor
    }
    
    /// Card and container colors
    public static var cardBackground: Color {
        isLightMode ? LightModeColors.cardBackground : DarkModeColors.cardBackground
    }
    
    public static var cardBackgroundLight: Color {
        isLightMode ? LightModeColors.cardBackgroundLight : DarkModeColors.cardBackgroundLight
    }
    
    public static var cardBackgroundMedium: Color {
        isLightMode ? LightModeColors.cardBackgroundMedium : DarkModeColors.cardBackgroundMedium
    }
    
    public static var cardBackgroundStrong: Color {
        isLightMode ? LightModeColors.cardBackgroundStrong : DarkModeColors.cardBackgroundStrong
    }
    
    /// Selection and highlight colors
    public static var selectionBackground: Color {
        isLightMode ? LightModeColors.selectionBackground : DarkModeColors.selectionBackground
    }
    
    public static var selectionBorder: Color {
        isLightMode ? LightModeColors.selectionBorder : DarkModeColors.selectionBorder
    }
    
    public static var highlightBackground: Color {
        isLightMode ? LightModeColors.highlightBackground : DarkModeColors.highlightBackground
    }
    
    /// Text opacity variations (theme-aware)
    public static var textOpacity90: Color {
        isLightMode ? LightModeColors.primaryText.opacity(0.9) : DarkModeColors.primaryText.opacity(0.9)
    }
    
    public static var textOpacity85: Color {
        isLightMode ? LightModeColors.secondaryText : DarkModeColors.secondaryText
    }
    
    public static var textOpacity80: Color {
        isLightMode ? LightModeColors.tertiaryText : DarkModeColors.tertiaryText
    }
    
    public static var textOpacity75: Color {
        isLightMode ? LightModeColors.primaryText.opacity(0.75) : DarkModeColors.primaryText.opacity(0.75)
    }
    
    public static var textOpacity70: Color {
        isLightMode ? LightModeColors.secondaryText.opacity(0.82) : DarkModeColors.secondaryText.opacity(0.82)
    }
    
    public static var textOpacity60: Color {
        isLightMode ? LightModeColors.tertiaryText.opacity(0.75) : DarkModeColors.tertiaryText.opacity(0.75)
    }
    
    public static var textOpacity50: Color {
        isLightMode ? LightModeColors.subtleText : DarkModeColors.subtleText
    }
    
    /// Status colors (theme-independent)
    public static let statusGreen = Color.green.opacity(0.7)
    public static let statusRed = Color.red.opacity(0.7)
    public static let statusYellow = Color.yellow
    public static let statusOrange = Color.orange
    
    /// Game mode tint colors (theme-independent)
    public static let gameModeBlue = Color.blue
    public static let gameModePurple = Color.purple
    
    /// Import/export colors
    public static var importBorder: Color {
        isLightMode ? LightModeColors.importBorder : DarkModeColors.importBorder
    }
    
    public static var importBackground: Color {
        isLightMode ? LightModeColors.importBackground : DarkModeColors.importBackground
    }
    
    /// Clear color (theme-independent)
    public static let clear = Color.clear
    
    // MARK: - Tic Tac Toe Game Colors
    
    /// X player color (typically red) (theme-independent)
    public static let ticTacToeXColor = Color.red
    
    /// O player color (typically blue) (theme-independent)
    public static let ticTacToeOColor = Color.blue
    
    /// Grid line color
    public static var ticTacToeGridColor: Color {
        isLightMode ? LightModeColors.ticTacToeGridColor : DarkModeColors.ticTacToeGridColor
    }
    
    /// Winning line highlight color (theme-independent)
    public static let ticTacToeWinLineColor = Color.yellow
    
    /// Game board background
    public static var ticTacToeBoardBackground: Color {
        isLightMode ? LightModeColors.ticTacToeBoardBackground : DarkModeColors.ticTacToeBoardBackground
    }
    
    /// Cell hover/press state color
    public static var ticTacToeCellHover: Color {
        isLightMode ? LightModeColors.ticTacToeCellHover : DarkModeColors.ticTacToeCellHover
    }
    
    /// Player indicator colors
    public static var ticTacToePlayerXIndicator: Color {
        Color.red.opacity(isLightMode ? 0.15 : 0.2)
    }
    
    public static var ticTacToePlayerOIndicator: Color {
        Color.blue.opacity(isLightMode ? 0.15 : 0.2)
    }
    
    // MARK: - Color Name Mapping
    
    /// Map color names to SwiftUI colors
    public static func colorFromName(_ name: String) -> Color {
        switch name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "yellow": return .yellow
        case "green": return .green
        case "pink": return .pink
        case "blue": return .blue
        case "red": return .red
        case "orange": return .orange
        default: return .blue
        }
    }
}
