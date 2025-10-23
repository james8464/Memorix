import SwiftUI

public enum AppColors
{
    /// Primary app background (near-black / dark grey)
    public static let background = Color(
        red: 28.0 / 255.0,
        green: 28.0 / 255.0,
        blue: 30.0 / 255.0
    )

    /// Primary foreground for text/icons on dark backgrounds
    public static let foreground = Color.white

    /// Dark text colour for light surfaces
    public static let darkText = Color(
        red: 28.0 / 255.0,
        green: 28.0 / 255.0,
        blue: 30.0 / 255.0
    )

    // Welcome screen specific aliases (kept for backwards compatibility while consolidating colours)
    public static let appBackground = Color(
        red: 28.0 / 255.0,
        green: 28.0 / 255.0,
        blue: 30.0 / 255.0
    )

    public static let appForeground = Color.white

    public static let welcomeDarkText = Color(
        red: 28.0 / 255.0,
        green: 28.0 / 255.0,
        blue: 30.0 / 255.0
    )
    
    // MARK: - Blocks Game Colors
    
    /// Colors for block pieces in the Blocks game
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
    
    // MARK: - UI Component Colors
    
    /// Semi-transparent black background for overlays
    public static let overlayBackground = Color.black.opacity(0.95)
    
    /// Light background for UI elements
    public static let lightBackground = Color.white.opacity(0.06)
    
    /// Very light background for subtle elements
    public static let subtleBackground = Color.white.opacity(0.04)
    
    /// Border color for UI elements
    public static let borderColor = Color.white.opacity(0.10)
    
    /// Stronger border color for emphasis
    public static let strongBorderColor = Color.white.opacity(0.12)
    
    /// Primary text color on dark backgrounds
    public static let primaryText = Color.white
    
    /// Secondary text color (slightly transparent)
    public static let secondaryText = Color.white.opacity(0.85)
    
    /// Tertiary text color (more transparent)
    public static let tertiaryText = Color.white.opacity(0.8)
    
    /// Very transparent text color
    public static let subtleText = Color.white.opacity(0.2)
    
    /// Input field background
    public static let inputBackground = Color.white.opacity(0.08)
    
    /// Input field border
    public static let inputBorder = Color.primary.opacity(0.1)
    
    // MARK: - Feedback Colors
    
    /// Success/Correct answer color
    public static let successColor = Color.green
    
    /// Error/Wrong answer color
    public static let errorColor = Color.red
    
    /// Success background (transparent)
    public static let successBackground = Color.green.opacity(0.2)
    
    /// Error background (transparent)
    public static let errorBackground = Color.red.opacity(0.2)
    
    /// Success border (more transparent)
    public static let successBorder = Color.green.opacity(0.3)
    
    /// Error border (more transparent)
    public static let errorBorder = Color.red.opacity(0.3)
    
    /// Warning/Attention color (amber)
    public static let warningColor = Color.orange
    
    /// Default button background
    public static let buttonBackground = Color.blue.opacity(0.3)
    
    /// Shadow color for overlays
    public static let shadowColor = Color.black.opacity(0.2)
    
    // MARK: - Flashcard Review Colors
    
    /// Score button colors for different difficulty levels
    public static let perfectScoreColor = Color.green.opacity(0.3)
    public static let goodScoreColor = Color.blue.opacity(0.3)
    public static let hardScoreColor = Color.orange.opacity(0.3)
    public static let blackoutScoreColor = Color.red.opacity(0.3)
    
    /// Score button border color
    public static let scoreButtonBorder = Color.white.opacity(0.15)
    
    /// Disabled button opacity
    public static let disabledButtonOpacity = 0.6
    
    /// Text shadow color
    public static let textShadowColor = Color.black.opacity(0.25)
    
    // MARK: - Quiz Game Colors
    
    /// Correct answer background color
    public static let correctAnswerBackground = Color.green.opacity(0.35)
    
    /// Incorrect answer background color
    public static let incorrectAnswerBackground = Color.red.opacity(0.35)
    
    /// Selected answer background color
    public static let selectedAnswerBackground = Color.white.opacity(0.08)
    
    /// Default answer background color
    public static let defaultAnswerBackground = Color.white.opacity(0.06)
    
    // MARK: - View-Specific Colors
    
    /// Accent color with opacity variations
    public static let accentColor = Color.accentColor
    public static let accentColorLight = Color.accentColor.opacity(0.18)
    public static let accentColorMedium = Color.accentColor.opacity(0.35)
    public static let accentColorSemi = Color.accentColor.opacity(0.5)
    
    /// Divider colors
    public static let dividerColor = Color.white.opacity(0.08)
    public static let strongDividerColor = Color.white.opacity(0.15)
    public static let subtleDividerColor = Color.white.opacity(0.5)
    
    /// Card and container colors
    public static let cardBackground = Color.white.opacity(0.04)
    public static let cardBackgroundLight = Color.white.opacity(0.06)
    public static let cardBackgroundMedium = Color.white.opacity(0.08)
    public static let cardBackgroundStrong = Color.white.opacity(0.12)
    
    /// Selection and highlight colors
    public static let selectionBackground = Color.white.opacity(0.12)
    public static let selectionBorder = Color.white.opacity(0.20)
    public static let highlightBackground = Color.white.opacity(0.15)
    
    /// Text opacity variations
    public static let textOpacity90 = Color.white.opacity(0.9)
    public static let textOpacity85 = Color.white.opacity(0.85)
    public static let textOpacity80 = Color.white.opacity(0.8)
    public static let textOpacity75 = Color.white.opacity(0.75)
    public static let textOpacity70 = Color.white.opacity(0.7)
    public static let textOpacity60 = Color.white.opacity(0.6)
    public static let textOpacity50 = Color.white.opacity(0.5)
    
    /// Status colors
    public static let statusGreen = Color.green.opacity(0.7)
    public static let statusRed = Color.red.opacity(0.7)
    public static let statusYellow = Color.yellow
    public static let statusOrange = Color.orange
    
    /// Game mode tint colors
    public static let gameModeBlue = Color.blue
    public static let gameModePurple = Color.purple
    
    /// Import/export colors
    public static let importBorder = Color.white.opacity(0.18)
    public static let importBackground = Color.black
    
    /// Clear color
    public static let clear = Color.clear
    
    // MARK: - Tic Tac Toe Game Colors
    
    /// X player color (typically red)
    public static let ticTacToeXColor = Color.red
    
    /// O player color (typically blue)
    public static let ticTacToeOColor = Color.blue
    
    /// Grid line color
    public static let ticTacToeGridColor = Color.white.opacity(0.3)
    
    /// Winning line highlight color
    public static let ticTacToeWinLineColor = Color.yellow
    
    /// Game board background
    public static let ticTacToeBoardBackground = Color.white.opacity(0.05)
    
    /// Cell hover/press state color
    public static let ticTacToeCellHover = Color.white.opacity(0.1)
    
    /// Player indicator colors
    public static let ticTacToePlayerXIndicator = Color.red.opacity(0.2)
    public static let ticTacToePlayerOIndicator = Color.blue.opacity(0.2)
    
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

