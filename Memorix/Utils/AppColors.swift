import SwiftUI
import AppKit

public enum AppColors
{
    // MARK: - Theme Detection
    
    // Figure out if we're in light or dark mode - handles user preference and system fallback
    private static var isLightMode: Bool
    {
        let userTheme = UserSettingsManager.shared.settings.theme
        
        switch userTheme
        {
        case .light:
            return true
            
        case .dark:
            return false
            
        case .system:
            // Try the simple way first - check system appearance
            guard let currentAppearance = NSApp?.effectiveAppearance else
            {
                // Fallback if we can't get appearance (shouldn't happen but better safe than sorry)
                return true
            }
            
            let supportedAppearances =
            [
                NSAppearance.Name.aqua,
                NSAppearance.Name.darkAqua
            ]
            
            if let bestMatch = currentAppearance.bestMatch(from: supportedAppearances)
            {
                let isAqua = (bestMatch == .aqua)
                return isAqua
            }
            
            // Manual check as backup
            let appearanceName = currentAppearance.name.rawValue
            let lightName = NSAppearance.Name.aqua.rawValue
            let darkName = NSAppearance.Name.darkAqua.rawValue
            
            if appearanceName == lightName
            {
                return true
            }
            
            if appearanceName == darkName
            {
                return false
            }
            
            // Last resort - check if name contains "Dark"
            let containsDark = appearanceName.contains("Dark")
            return !containsDark
        }
    }
    
    // MARK: - Dark Theme Colors
    
    // All the colors we use in dark mode - mostly white with varying transparency
    private struct DarkColors
    {
        // Base colors
        static let background = Color(
            red: 28.0 / 255.0,
            green: 28.0 / 255.0,
            blue: 30.0 / 255.0
        )
        static let foreground = Color.white
        static let darkText = Color(
            red: 28.0 / 255.0,
            green: 28.0 / 255.0,
            blue: 30.0 / 255.0
        )
        
        // Overlay and background variations
        static let overlayBg = Color.black.opacity(0.95)
        static let lightBg = Color.white.opacity(0.06)
        static let subtleBg = Color.white.opacity(0.04)
        
        // Border colors - subtle white tints
        static let border = Color.white.opacity(0.10)
        static let strongBorder = Color.white.opacity(0.12)
        
        // Text colors with different opacity levels
        static let primaryText = Color.white
        static let secondaryText = Color.white.opacity(0.85)
        static let tertiaryText = Color.white.opacity(0.8)
        static let subtleText = Color.white.opacity(0.2)
        
        // Input field colors
        static let inputBg = Color.white.opacity(0.08)
        static let inputBorder = Color.primary.opacity(0.1)
        
        // Card backgrounds - different levels of transparency
        static let cardBg = Color.white.opacity(0.04)
        static let cardLight = Color.white.opacity(0.06)
        static let cardMedium = Color.white.opacity(0.08)
        static let cardStrong = Color.white.opacity(0.12)
        
        // Selection and highlight colors
        static let selectionBg = Color.white.opacity(0.12)
        static let selectionBorder = Color.white.opacity(0.20)
        static let highlightBg = Color.white.opacity(0.15)
        
        // Divider colors
        static let divider = Color.white.opacity(0.08)
        static let strongDivider = Color.white.opacity(0.15)
        static let subtleDivider = Color.white.opacity(0.5)
        
        // Shadow colors
        static let textShadow = Color.black.opacity(0.25)
        static let shadow = Color.black.opacity(0.2)
        
        // Import/export colors
        static let importBg = Color.black
        static let importBorder = Color.white.opacity(0.18)
        
        // Game-specific colors
        static let ticTacToeBoardBg = Color.white.opacity(0.05)
        static let ticTacToeCellHover = Color.white.opacity(0.1)
        static let ticTacToeGrid = Color.white.opacity(0.3)
        static let selectedAnswerBg = Color.white.opacity(0.08)
        static let defaultAnswerBg = Color.white.opacity(0.06)
        static let scoreButtonBorder = Color.white.opacity(0.15)
    }
    
    // Light theme colors - follows Apple's design guidelines but with our own twist
    private struct LightColors
    {
        // Base background colors - using Apple's systemGray6 as starting point
        static let background = Color(
            red: 249.0 / 255.0,
            green: 249.0 / 255.0,
            blue: 249.0 / 255.0
        )
        
        static let foreground = Color(
            red: 28.0 / 255.0,
            green: 28.0 / 255.0,
            blue: 30.0 / 255.0
        )
        
        static let darkText = Color(
            red: 28.0 / 255.0,
            green: 28.0 / 255.0,
            blue: 30.0 / 255.0
        )
        
        // Overlay colors
        static let overlayBg = Color.white.opacity(0.98)
        
        // Background variations - subtle gray tints work better than pure white
        static let lightBg = Color(
            red: 242.0 / 255.0,
            green: 242.0 / 255.0,
            blue: 247.0 / 255.0
        ) // Apple's systemGray5
        
        static let subtleBg = Color(
            red: 247.0 / 255.0,
            green: 247.0 / 255.0,
            blue: 250.0 / 255.0
        )
        
        // Border colors - need to be darker for visibility on light backgrounds
        static let grayBase = Color(
            red: 60.0 / 255.0,
            green: 60.0 / 255.0,
            blue: 67.0 / 255.0
        ) // systemGray4 base
        
        static let border = grayBase.opacity(0.29)
        static let strongBorder = grayBase.opacity(0.36)
        
        // Text colors - dark text on light backgrounds
        static let primaryText = Color(
            red: 28.0 / 255.0,
            green: 28.0 / 255.0,
            blue: 30.0 / 255.0
        )
        
        static let secondaryText = Color(
            red: 60.0 / 255.0,
            green: 60.0 / 255.0,
            blue: 67.0 / 255.0
        ) // systemGray
        
        static let tertiaryText = Color(
            red: 99.0 / 255.0,
            green: 99.0 / 255.0,
            blue: 102.0 / 255.0
        ) // systemGray2
        
        static let subtleText = Color(
            red: 142.0 / 255.0,
            green: 142.0 / 255.0,
            blue: 147.0 / 255.0
        ).opacity(0.6) // systemGray3
        
        // Input field colors - clean white with subtle borders
        static let inputBg = Color.white
        static let inputBorder = grayBase.opacity(0.29)
        
        // Card backgrounds - white with subtle elevation
        static let cardBg = Color.white
        static let cardLight = Color.white
        static let cardMedium = Color(
            red: 247.0 / 255.0,
            green: 247.0 / 255.0,
            blue: 250.0 / 255.0
        )
        static let cardStrong = Color(
            red: 242.0 / 255.0,
            green: 242.0 / 255.0,
            blue: 247.0 / 255.0
        )
        
        // Selection colors - subtle blue tint (Apple's system blue)
        static let systemBlue = Color(
            red: 0.0,
            green: 122.0 / 255.0,
            blue: 1.0
        )
        
        static let selectionBg = systemBlue.opacity(0.1)
        static let selectionBorder = systemBlue.opacity(0.3)
        static let highlightBg = systemBlue.opacity(0.15)
        
        // Divider colors - subtle gray lines
        static let divider = grayBase.opacity(0.29)
        static let strongDivider = grayBase.opacity(0.36)
        static let subtleDivider = Color(
            red: 142.0 / 255.0,
            green: 142.0 / 255.0,
            blue: 147.0 / 255.0
        ).opacity(0.5)
        
        // Shadow colors - very subtle on light mode
        static let textShadow = Color.black.opacity(0.1)
        static let shadow = Color.black.opacity(0.1)
        
        // Import/export colors
        static let importBg = Color.white
        static let importBorder = grayBase.opacity(0.36)
        
        // Game-specific colors
        static let ticTacToeBoardBg = Color(
            red: 242.0 / 255.0,
            green: 242.0 / 255.0,
            blue: 247.0 / 255.0
        )
        static let ticTacToeCellHover = systemBlue.opacity(0.1)
        static let ticTacToeGrid = grayBase.opacity(0.3)
        static let selectedAnswerBg = systemBlue.opacity(0.1)
        static let defaultAnswerBg = Color(
            red: 242.0 / 255.0,
            green: 242.0 / 255.0,
            blue: 247.0 / 255.0
        )
        static let scoreButtonBorder = grayBase.opacity(0.29)
    }
    
    // MARK: - Game Colors
    
    // Block colors for the Blocks game - nice vibrant colors that work in both themes
    public static let blockColors: [Color] =
    [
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
    
    // Fallback color if something goes wrong
    public static let defaultBlockColor = Color.blue
    
    // MARK: - Main Background Colors
    
    public static var background: Color
    {
        if isLightMode
        {
            return LightColors.background
        }
        else
        {
            return DarkColors.background
        }
    }

    public static var foreground: Color
    {
        if isLightMode
        {
            return LightColors.foreground
        }
        else
        {
            return DarkColors.foreground
        }
    }

    public static var darkText: Color
    {
        if isLightMode
        {
            return LightColors.darkText
        }
        else
        {
            return DarkColors.darkText
        }
    }
    
    // Legacy aliases - keeping these around for old code that might still use them
    public static var appBackground: Color
    {
        return background
    }
    
    public static var appForeground: Color
    {
        return foreground
    }
    
    public static var welcomeDarkText: Color
    {
        return darkText
    }
    
    // MARK: - Text Colors
    
    public static var primaryText: Color
    {
        if isLightMode
        {
            return LightColors.primaryText
        }
        else
        {
            return DarkColors.primaryText
        }
    }

    public static var secondaryText: Color
    {
        if isLightMode
        {
            return LightColors.secondaryText
        }
        else
        {
            return DarkColors.secondaryText
        }
    }

    public static var tertiaryText: Color
    {
        if isLightMode
        {
            return LightColors.tertiaryText
        }
        else
        {
            return DarkColors.tertiaryText
        }
    }
    
    // Really faded text for subtle elements
    public static var subtleText: Color
    {
        if isLightMode
        {
            return LightColors.subtleText
        }
        else
        {
            return DarkColors.subtleText
        }
    }
    
    // MARK: - UI Elements
    
    // Semi-transparent overlay for modals and sheets
    public static var overlayBackground: Color
    {
        if isLightMode
        {
            return LightColors.overlayBg
        }
        else
        {
            return DarkColors.overlayBg
        }
    }
    
    // Light background for panels and sections
    public static var lightBackground: Color
    {
        if isLightMode
        {
            return LightColors.lightBg
        }
        else
        {
            return DarkColors.lightBg
        }
    }
    
    // Very subtle background for minor elements
    public static var subtleBackground: Color
    {
        if isLightMode
        {
            return LightColors.subtleBg
        }
        else
        {
            return DarkColors.subtleBg
        }
    }
    
    // Standard border color
    public static var borderColor: Color
    {
        if isLightMode
        {
            return LightColors.border
        }
        else
        {
            return DarkColors.border
        }
    }
    
    // Stronger border for emphasis
    public static var strongBorderColor: Color
    {
        if isLightMode
        {
            return LightColors.strongBorder
        }
        else
        {
            return DarkColors.strongBorder
        }
    }
    
    // Input field background
    public static var inputBackground: Color
    {
        if isLightMode
        {
            return LightColors.inputBg
        }
        else
        {
            return DarkColors.inputBg
        }
    }
    
    // Input field border
    public static var inputBorder: Color
    {
        if isLightMode
        {
            return LightColors.inputBorder
        }
        else
        {
            return DarkColors.inputBorder
        }
    }
    
    // Drop shadow color
    public static var shadowColor: Color
    {
        if isLightMode
        {
            return LightColors.shadow
        }
        else
        {
            return DarkColors.shadow
        }
    }
    
    // Text shadow color
    public static var textShadowColor: Color
    {
        if isLightMode
        {
            return LightColors.textShadow
        }
        else
        {
            return DarkColors.textShadow
        }
    }
    
    // MARK: - Feedback Colors
    
    // Right answers get green
    public static let successColor = Color.green
    
    // Wrong answers get red
    public static let errorColor = Color.red
    
    // Warnings get orange
    public static let warningColor = Color.orange
    
    // Success background - subtle green tint
    public static var successBackground: Color
    {
        let opacity = isLightMode ? 0.15 : 0.2
        return Color.green.opacity(opacity)
    }
    
    // Error background - subtle red tint
    public static var errorBackground: Color
    {
        let opacity = isLightMode ? 0.15 : 0.2
        return Color.red.opacity(opacity)
    }
    
    // Success border - slightly more visible
    public static var successBorder: Color
    {
        let opacity = isLightMode ? 0.25 : 0.3
        return Color.green.opacity(opacity)
    }
    
    // Error border - slightly more visible
    public static var errorBorder: Color
    {
        let opacity = isLightMode ? 0.25 : 0.3
        return Color.red.opacity(opacity)
    }
    
    // Default button background
    public static var buttonBackground: Color
    {
        let opacity = isLightMode ? 0.2 : 0.3
        return Color.blue.opacity(opacity)
    }
    
    // MARK: - Flashcard Review Colors
    
    // Score button colors for different difficulty levels
    public static var perfectScoreColor: Color
    {
        let opacity = isLightMode ? 0.2 : 0.3
        return Color.green.opacity(opacity)
    }
    
    public static var goodScoreColor: Color
    {
        let opacity = isLightMode ? 0.2 : 0.3
        return Color.blue.opacity(opacity)
    }
    
    public static var hardScoreColor: Color
    {
        let opacity = isLightMode ? 0.2 : 0.3
        return Color.orange.opacity(opacity)
    }
    
    public static var blackoutScoreColor: Color
    {
        let opacity = isLightMode ? 0.2 : 0.3
        return Color.red.opacity(opacity)
    }
    
    // Border for score buttons
    public static var scoreButtonBorder: Color
    {
        if isLightMode
        {
            return LightColors.scoreButtonBorder
        }
        else
        {
            return DarkColors.scoreButtonBorder
        }
    }
    
    // How faded disabled buttons should be
    public static let disabledButtonOpacity = 0.6
    
    // MARK: - Quiz Colors
    
    // Correct answer gets highlighted in green
    public static var correctAnswerBackground: Color
    {
        let opacity = isLightMode ? 0.25 : 0.35
        return Color.green.opacity(opacity)
    }
    
    // Wrong answer gets highlighted in red
    public static var incorrectAnswerBackground: Color
    {
        let opacity = isLightMode ? 0.25 : 0.35
        return Color.red.opacity(opacity)
    }
    
    // Currently selected answer background
    public static var selectedAnswerBackground: Color
    {
        if isLightMode
        {
            return LightColors.selectedAnswerBg
        }
        else
        {
            return DarkColors.selectedAnswerBg
        }
    }
    
    // Default answer option background
    public static var defaultAnswerBackground: Color
    {
        if isLightMode
        {
            return LightColors.defaultAnswerBg
        }
        else
        {
            return DarkColors.defaultAnswerBg
        }
    }
    
    // MARK: - Accent Colors
    
    // System accent color - follows user's preference
    public static let accentColor = Color.accentColor
    
    public static var accentColorLight: Color
    {
        let opacity = isLightMode ? 0.15 : 0.18
        return Color.accentColor.opacity(opacity)
    }
    
    public static var accentColorMedium: Color
    {
        let opacity = isLightMode ? 0.25 : 0.35
        return Color.accentColor.opacity(opacity)
    }
    
    public static var accentColorSemi: Color
    {
        let opacity = isLightMode ? 0.4 : 0.5
        return Color.accentColor.opacity(opacity)
    }
    
    // MARK: - Divider Colors
    
    public static var dividerColor: Color
    {
        if isLightMode
        {
            return LightColors.divider
        }
        else
        {
            return DarkColors.divider
        }
    }
    
    public static var strongDividerColor: Color
    {
        if isLightMode
        {
            return LightColors.strongDivider
        }
        else
        {
            return DarkColors.strongDivider
        }
    }
    
    public static var subtleDividerColor: Color
    {
        if isLightMode
        {
            return LightColors.subtleDivider
        }
        else
        {
            return DarkColors.subtleDivider
        }
    }
    
    // MARK: - Card Colors
    
    public static var cardBackground: Color
    {
        if isLightMode
        {
            return LightColors.cardBg
        }
        else
        {
            return DarkColors.cardBg
        }
    }
    
    public static var cardBackgroundLight: Color
    {
        if isLightMode
        {
            return LightColors.cardLight
        }
        else
        {
            return DarkColors.cardLight
        }
    }
    
    public static var cardBackgroundMedium: Color
    {
        if isLightMode
        {
            return LightColors.cardMedium
        }
        else
        {
            return DarkColors.cardMedium
        }
    }
    
    public static var cardBackgroundStrong: Color
    {
        if isLightMode
        {
            return LightColors.cardStrong
        }
        else
        {
            return DarkColors.cardStrong
        }
    }
    
    // MARK: - Selection Colors
    
    public static var selectionBackground: Color
    {
        if isLightMode
        {
            return LightColors.selectionBg
        }
        else
        {
            return DarkColors.selectionBg
        }
    }
    
    public static var selectionBorder: Color
    {
        if isLightMode
        {
            return LightColors.selectionBorder
        }
        else
        {
            return DarkColors.selectionBorder
        }
    }
    
    public static var highlightBackground: Color
    {
        if isLightMode
        {
            return LightColors.highlightBg
        }
        else
        {
            return DarkColors.highlightBg
        }
    }
    
    // MARK: - Text Opacity Variations
    
    // Different levels of text transparency for various UI elements
    public static var textOpacity90: Color
    {
        if isLightMode
        {
            return LightColors.primaryText.opacity(0.9)
        }
        else
        {
            return DarkColors.primaryText.opacity(0.9)
        }
    }
    
    public static var textOpacity85: Color
    {
        if isLightMode
        {
            return LightColors.secondaryText
        }
        else
        {
            return DarkColors.secondaryText
        }
    }
    
    public static var textOpacity80: Color
    {
        if isLightMode
        {
            return LightColors.tertiaryText
        }
        else
        {
            return DarkColors.tertiaryText
        }
    }
    
    public static var textOpacity75: Color
    {
        if isLightMode
        {
            return LightColors.primaryText.opacity(0.75)
        }
        else
        {
            return DarkColors.primaryText.opacity(0.75)
        }
    }
    
    public static var textOpacity70: Color
    {
        if isLightMode
        {
            return LightColors.secondaryText.opacity(0.82)
        }
        else
        {
            return DarkColors.secondaryText.opacity(0.82)
        }
    }
    
    public static var textOpacity60: Color
    {
        if isLightMode
        {
            return LightColors.tertiaryText.opacity(0.75)
        }
        else
        {
            return DarkColors.tertiaryText.opacity(0.75)
        }
    }
    
    public static var textOpacity50: Color
    {
        if isLightMode
        {
            return LightColors.subtleText
        }
        else
        {
            return DarkColors.subtleText
        }
    }
    
    // MARK: - Status Colors
    
    // Status indicators - these work in both themes
    public static let statusGreen = Color.green.opacity(0.7)
    public static let statusRed = Color.red.opacity(0.7)
    public static let statusYellow = Color.yellow
    public static let statusOrange = Color.orange
    
    // MARK: - Game Mode Colors
    
    // Tint colors for different game modes
    public static let gameModeBlue = Color.blue
    public static let gameModePurple = Color.purple
    
    // MARK: - Import/Export Colors
    
    public static var importBorder: Color
    {
        if isLightMode
        {
            return LightColors.importBorder
        }
        else
        {
            return DarkColors.importBorder
        }
    }
    
    public static var importBackground: Color
    {
        if isLightMode
        {
            return LightColors.importBg
        }
        else
        {
            return DarkColors.importBg
        }
    }
    
    // MARK: - Utility Colors
    
    // Transparent color for when you need nothing
    public static let clear = Color.clear
    
    // MARK: - Tic Tac Toe Colors
    
    // X player gets red (classic choice)
    public static let ticTacToeXColor = Color.red
    
    // O player gets blue (classic choice)
    public static let ticTacToeOColor = Color.blue
    
    // Winning line highlight - bright yellow stands out
    public static let ticTacToeWinLineColor = Color.yellow
    
    // Grid line color
    public static var ticTacToeGridColor: Color
    {
        if isLightMode
        {
            return LightColors.ticTacToeGrid
        }
        else
        {
            return DarkColors.ticTacToeGrid
        }
    }
    
    // Game board background
    public static var ticTacToeBoardBackground: Color
    {
        if isLightMode
        {
            return LightColors.ticTacToeBoardBg
        }
        else
        {
            return DarkColors.ticTacToeBoardBg
        }
    }
    
    // Cell hover state when user hovers over empty cell
    public static var ticTacToeCellHover: Color
    {
        if isLightMode
        {
            return LightColors.ticTacToeCellHover
        }
        else
        {
            return DarkColors.ticTacToeCellHover
        }
    }
    
    // Player indicator backgrounds
    public static var ticTacToePlayerXIndicator: Color
    {
        let opacity = isLightMode ? 0.15 : 0.2
        return Color.red.opacity(opacity)
    }
    
    public static var ticTacToePlayerOIndicator: Color
    {
        let opacity = isLightMode ? 0.15 : 0.2
        return Color.blue.opacity(opacity)
    }
    
    // MARK: - Color Name Mapping
    
    // Convert color names from strings to actual colors - useful for parsing user input
    public static func colorFromName(_ name: String) -> Color
    {
        // Clean up the input first
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        switch cleanName
        {
        case "yellow":
            return .yellow
            
        case "green":
            return .green
            
        case "pink":
            return .pink
            
        case "blue":
            return .blue
            
        case "red":
            return .red
            
        case "orange":
            return .orange
            
        default:
            // If we don't recognize the color, just use blue as a safe fallback
            return .blue
        }
    }
}
