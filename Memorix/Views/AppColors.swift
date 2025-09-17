import SwiftUI

/// Centralized color palette for the app.
/// Add new shared colors here and reference them throughout the project.
public enum AppColors {
    /// Primary app background (near-black / dark gray)
    public static let background = Color(
        red: 28.0 / 255.0,
        green: 28.0 / 255.0,
        blue: 30.0 / 255.0
    )

    /// Primary foreground for text/icons on dark backgrounds
    public static let foreground = Color.white

    /// Dark text color for light surfaces
    public static let darkText = Color(
        red: 28.0 / 255.0,
        green: 28.0 / 255.0,
        blue: 30.0 / 255.0
    )
}
