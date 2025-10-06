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
}
