// humanised

import SwiftUI
import AppKit

public enum AppColors
{
    private static var isLightMode: Bool
    {
            guard let _currentAppearance = NSApp?.effectiveAppearance else
            {
                return true
            }
            
            let _supportedAppearances =
            [
                NSAppearance.Name.aqua,
                NSAppearance.Name.darkAqua
            ]
            
            if let _bestMatch = _currentAppearance.bestMatch(from: _supportedAppearances)
            {
                let _isAqua = (_bestMatch == .aqua)
                return _isAqua
            }
            
            let _appearanceName = _currentAppearance.name.rawValue
            let _lightName = NSAppearance.Name.aqua.rawValue
            let _darkName = NSAppearance.Name.darkAqua.rawValue
            
            if _appearanceName == _lightName
            {
                return true
            }
            
            if _appearanceName == _darkName
            {
                return false
            }
            
            let _containsDark = _appearanceName.contains("Dark")
            return !_containsDark
    }
    
    private struct DarkColors
    {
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
        
        static let overlayBg = Color.black.opacity(0.95)
        static let lightBg = Color.white.opacity(0.06)
        static let subtleBg = Color.white.opacity(0.04)
        
        static let border = Color.white.opacity(0.10)
        static let strongBorder = Color.white.opacity(0.12)
        
        static let primaryText = Color.white
        static let secondaryText = Color.white.opacity(0.85)
        static let tertiaryText = Color.white.opacity(0.8)
        static let subtleText = Color.white.opacity(0.2)
        
        static let inputBg = Color.white.opacity(0.08)
        static let inputBorder = Color.primary.opacity(0.1)
        
        static let cardBg = Color.white.opacity(0.04)
        static let cardLight = Color.white.opacity(0.06)
        static let cardMedium = Color.white.opacity(0.08)
        static let cardStrong = Color.white.opacity(0.12)
        
        static let selectionBg = Color.white.opacity(0.12)
        static let selectionBorder = Color.white.opacity(0.20)
        static let highlightBg = Color.white.opacity(0.15)
        
        static let divider = Color.white.opacity(0.08)
        static let strongDivider = Color.white.opacity(0.15)
        static let subtleDivider = Color.white.opacity(0.5)
        
        static let textShadow = Color.black.opacity(0.25)
        static let shadow = Color.black.opacity(0.2)
        
        static let importBg = Color.black
        static let importBorder = Color.white.opacity(0.18)
        
        static let tttBoardBg = Color.white.opacity(0.05)
        static let tttCellHover = Color.white.opacity(0.1)
        static let tttGrid = Color.white.opacity(0.3)
        static let selectedBg = Color.white.opacity(0.08)
        static let defaultBg = Color.white.opacity(0.06)
        static let scoreBorder = Color.white.opacity(0.15)
    }
    
    private struct LightColors
    {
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
        
        static let overlayBg = Color.white.opacity(0.98)
        
        static let lightBg = Color(
            red: 242.0 / 255.0,
            green: 242.0 / 255.0,
            blue: 247.0 / 255.0
        )
        
        static let subtleBg = Color(
            red: 247.0 / 255.0,
            green: 247.0 / 255.0,
            blue: 250.0 / 255.0
        )
        
        static let grayBase = Color(
            red: 60.0 / 255.0,
            green: 60.0 / 255.0,
            blue: 67.0 / 255.0
        )
        
        static let border = grayBase.opacity(0.29)
        static let strongBorder = grayBase.opacity(0.36)
        
        static let primaryText = Color(
            red: 28.0 / 255.0,
            green: 28.0 / 255.0,
            blue: 30.0 / 255.0
        )
        
        static let secondaryText = Color(
            red: 60.0 / 255.0,
            green: 60.0 / 255.0,
            blue: 67.0 / 255.0
        )
        
        static let tertiaryText = Color(
            red: 99.0 / 255.0,
            green: 99.0 / 255.0,
            blue: 102.0 / 255.0
        )
        
        static let subtleText = Color(
            red: 142.0 / 255.0,
            green: 142.0 / 255.0,
            blue: 147.0 / 255.0
        ).opacity(0.6)
        
        static let inputBg = Color.white
        static let inputBorder = grayBase.opacity(0.29)
        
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
        
        static let systemBlue = Color(
            red: 0.0,
            green: 122.0 / 255.0,
            blue: 1.0
        )
        
        static let selectionBg = systemBlue.opacity(0.1)
        static let selectionBorder = systemBlue.opacity(0.3)
        static let highlightBg = systemBlue.opacity(0.15)
        
        static let divider = grayBase.opacity(0.29)
        static let strongDivider = grayBase.opacity(0.36)
        static let subtleDivider = Color(
            red: 142.0 / 255.0,
            green: 142.0 / 255.0,
            blue: 147.0 / 255.0
        ).opacity(0.5)
        
        static let textShadow = Color.black.opacity(0.1)
        static let shadow = Color.black.opacity(0.1)
        
        static let importBg = Color.white
        static let importBorder = grayBase.opacity(0.36)
        
        static let tttBoardBg = Color(
            red: 242.0 / 255.0,
            green: 242.0 / 255.0,
            blue: 247.0 / 255.0
        )
        static let tttCellHover = systemBlue.opacity(0.1)
        static let tttGrid = grayBase.opacity(0.3)
        static let selectedBg = systemBlue.opacity(0.1)
        static let defaultBg = Color(
            red: 242.0 / 255.0,
            green: 242.0 / 255.0,
            blue: 247.0 / 255.0
        )
        static let scoreBorder = grayBase.opacity(0.29)
    }
    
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
    
    public static let defaultBlockColor = Color.blue
    
    public static var background: Color
    {
        // use system window background colour that adapts automatically
        return Color(NSColor.windowBackgroundColor)
    }

    public static var foreground: Color
    {
        isLightMode ? LightColors.foreground : DarkColors.foreground
    }

    public static var darkText: Color
    {
        isLightMode ? LightColors.darkText : DarkColors.darkText
    }
    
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
    
    // use system semantic colours that automatically adapt (Apple HIG compliance)
    public static var primaryText: Color
    {
        // use system label colour which automatically adapts to appearance
        return Color(NSColor.labelColor)
    }

    public static var secondaryText: Color
    {
        // use system secondary label colour
        return Color(NSColor.secondaryLabelColor)
    }

    public static var tertiaryText: Color
    {
        // use system tertiary label colour
        return Color(NSColor.tertiaryLabelColor)
    }
    
    public static var subtleText: Color
    {
        isLightMode ? LightColors.subtleText : DarkColors.subtleText
    }
    
    public static var overlayBackground: Color
    {
        isLightMode ? LightColors.overlayBg : DarkColors.overlayBg
    }
    
    // popup background that uses light color in light mode and material in dark mode (matching Apple's design)
    public static var popupBackground: AnyShapeStyle
    {
        if isLightMode
        {
            return AnyShapeStyle(LightColors.overlayBg)
        }
        else
        {
            return AnyShapeStyle(.ultraThinMaterial)
        }
    }
    
    public static var lightBackground: Color
    {
        isLightMode ? LightColors.lightBg : DarkColors.lightBg
    }
    
    public static var subtleBackground: Color
    {
        isLightMode ? LightColors.subtleBg : DarkColors.subtleBg
    }
    
    public static var borderColor: Color
    {
        // use system separator colour which adapts automatically
        return Color(NSColor.separatorColor)
    }
    
    public static var strongBorderColor: Color
    {
        isLightMode ? LightColors.strongBorder : DarkColors.strongBorder
    }
    
    public static var inputBackground: Color
    {
        // use system control background colour
        return Color(NSColor.controlBackgroundColor)
    }
    
    public static var inputBorder: Color
    {
        // use system separator colour for input borders
        return Color(NSColor.separatorColor)
    }
    
    public static var shadowColor: Color
    {
        isLightMode ? LightColors.shadow : DarkColors.shadow
    }
    
    public static var textShadowColor: Color
    {
        isLightMode ? LightColors.textShadow : DarkColors.textShadow
    }
    
    public static let successColor = Color.green
    public static let errorColor = Color.red
    public static let warningColor = Color.orange
    
    public static var successBackground: Color
    {
        let _opacity = isLightMode ? 0.15 : 0.2
        return Color.green.opacity(_opacity)
    }
    
    public static var errorBackground: Color
    {
        let _opacity = isLightMode ? 0.15 : 0.2
        return Color.red.opacity(_opacity)
    }
    
    public static var successBorder: Color
    {
        let _opacity = isLightMode ? 0.25 : 0.3
        return Color.green.opacity(_opacity)
    }
    
    public static var errorBorder: Color
    {
        let _opacity = isLightMode ? 0.25 : 0.3
        return Color.red.opacity(_opacity)
    }
    
    public static var buttonBackground: Color
    {
        let _opacity = isLightMode ? 0.2 : 0.3
        return Color.blue.opacity(_opacity)
    }
    
    public static var perfectScoreColor: Color
    {
        let _opacity = isLightMode ? 0.2 : 0.3
        return Color.green.opacity(_opacity)
    }
    
    public static var goodScoreColor: Color
    {
        let _opacity = isLightMode ? 0.2 : 0.3
        return Color.blue.opacity(_opacity)
    }
    
    public static var hardScoreColor: Color
    {
        let _opacity = isLightMode ? 0.2 : 0.3
        return Color.orange.opacity(_opacity)
    }
    
    public static var blackoutScoreColor: Color
    {
        let _opacity = isLightMode ? 0.2 : 0.3
        return Color.red.opacity(_opacity)
    }
    
    public static var scoreBorder: Color
    {
        if isLightMode
        {
            return LightColors.scoreBorder
        }
        else
        {
            return DarkColors.scoreBorder
        }
    }
    
    public static let disabledButtonOpacity = 0.6
    
    public static var correctAnswerBackground: Color
    {
        let _opacity = isLightMode ? 0.25 : 0.35
        return Color.green.opacity(_opacity)
    }
    
    public static var incorrectAnswerBackground: Color
    {
        let _opacity = isLightMode ? 0.25 : 0.35
        return Color.red.opacity(_opacity)
    }
    
    public static var selectedAnswerBackground: Color
    {
        if isLightMode
        {
            return LightColors.selectedBg
        }
        else
        {
            return DarkColors.selectedBg
        }
    }
    
    public static var defaultAnswerBackground: Color
    {
        if isLightMode
        {
            return LightColors.defaultBg
        }
        else
        {
            return DarkColors.defaultBg
        }
    }
    
    public static let accentColor = Color.accentColor
    
    public static var accentColorLight: Color
    {
        let _opacity = isLightMode ? 0.15 : 0.18
        return Color.accentColor.opacity(_opacity)
    }
    
    public static var accentColorMedium: Color
    {
        let _opacity = isLightMode ? 0.25 : 0.35
        return Color.accentColor.opacity(_opacity)
    }
    
    public static var accentColorSemi: Color
    {
        let _opacity = isLightMode ? 0.4 : 0.5
        return Color.accentColor.opacity(_opacity)
    }
    
    public static var dividerColor: Color
    {
        isLightMode ? LightColors.divider : DarkColors.divider
    }
    
    public static var strongDividerColor: Color
    {
        isLightMode ? LightColors.strongDivider : DarkColors.strongDivider
    }
    
    public static var subtleDividerColor: Color
    {
        isLightMode ? LightColors.subtleDivider : DarkColors.subtleDivider
    }
    
    public static var cardBackground: Color
    {
        // use system control background with slight transparency for desktop tinting support
        if isLightMode
        {
            return Color(NSColor.controlBackgroundColor)
        }
        else
        {
            // in dark mode, use a slightly elevated background for cards
            return Color(NSColor.controlBackgroundColor).opacity(0.5)
        }
    }
    
    public static var cardBackgroundLight: Color
    {
        isLightMode ? LightColors.cardLight : DarkColors.cardLight
    }
    
    public static var cardBackgroundMedium: Color
    {
        isLightMode ? LightColors.cardMedium : DarkColors.cardMedium
    }
    
    public static var cardBackgroundStrong: Color
    {
        isLightMode ? LightColors.cardStrong : DarkColors.cardStrong
    }
    
    public static var selectionBackground: Color
    {
        isLightMode ? LightColors.selectionBg : DarkColors.selectionBg
    }
    
    public static var selectionBorder: Color
    {
        isLightMode ? LightColors.selectionBorder : DarkColors.selectionBorder
    }
    
    public static var highlightBackground: Color
    {
        isLightMode ? LightColors.highlightBg : DarkColors.highlightBg
    }
    
    public static var textOpacity90: Color
    {
        isLightMode ? LightColors.primaryText.opacity(0.9) : DarkColors.primaryText.opacity(0.9)
    }
    
    public static var textOpacity85: Color
    {
        isLightMode ? LightColors.secondaryText : DarkColors.secondaryText
    }
    
    public static var textOpacity80: Color
    {
        isLightMode ? LightColors.tertiaryText : DarkColors.tertiaryText
    }
    
    public static var textOpacity75: Color
    {
        isLightMode ? LightColors.primaryText.opacity(0.75) : DarkColors.primaryText.opacity(0.75)
    }
    
    public static var textOpacity70: Color
    {
        isLightMode ? LightColors.secondaryText.opacity(0.82) : DarkColors.secondaryText.opacity(0.82)
    }
    
    public static var textOpacity60: Color
    {
        isLightMode ? LightColors.tertiaryText.opacity(0.75) : DarkColors.tertiaryText.opacity(0.75)
    }
    
    public static var textOpacity50: Color
    {
        isLightMode ? LightColors.subtleText : DarkColors.subtleText
    }
    
    public static let statusGreen = Color.green.opacity(0.7)
    public static let statusRed = Color.red.opacity(0.7)
    public static let statusYellow = Color.yellow
    public static let statusOrange = Color.orange
    
    public static let gameModeBlue = Color.blue
    public static let gameModePurple = Color.purple
    
    public static var importBorder: Color
    {
        isLightMode ? LightColors.importBorder : DarkColors.importBorder
    }
    
    public static var importBackground: Color
    {
        isLightMode ? LightColors.importBg : DarkColors.importBg
    }
    
    public static let clear = Color.clear
    
    public static let tttXColor = Color.red
    public static let tttOColor = Color.blue
    public static let tttWinLineColor = Color.yellow
    
    public static var ticTacToeGridColor: Color
    {
        isLightMode ? LightColors.tttGrid : DarkColors.tttGrid
    }
    
    public static var ticTacToeBoardBackground: Color
    {
        isLightMode ? LightColors.tttBoardBg : DarkColors.tttBoardBg
    }
    
    public static var ticTacToeCellHover: Color
    {
        isLightMode ? LightColors.tttCellHover : DarkColors.tttCellHover
    }
    
    public static var tttPlayerX: Color
    {
        let _opacity = isLightMode ? 0.15 : 0.2
        return Color.red.opacity(_opacity)
    }
    
    public static var tttPlayerO: Color
    {
        let _opacity = isLightMode ? 0.15 : 0.2
        return Color.blue.opacity(_opacity)
    }
    
    public static func colorFromName(_ name: String) -> Color
    {
        let _cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        switch _cleanName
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
            return .blue
        }
    }
}
