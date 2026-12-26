#if canImport(SwiftUI)
import SwiftUI

/// Gnorium's colors for its iOS and macOS apps: the web's extreme polarity
/// (`ExtremeColors`) and named colors (`NamedColors`), read from the same
/// rules so the apps and the site never drift. Each in its four appearances:
/// light and dark, and their increased contrast.
public enum AppleConstants {
    /// A color in its four appearances.
    public struct SchemeColor: Sendable {
        public let light: Color
        public let dark: Color
        public let increasedContrastLight: Color
        public let increasedContrastDark: Color

        init(_ name: NamedColors.Name) {
            func color(_ scheme: NamedColors.Scheme) -> Color {
                // Display P3, as on the web (user, 2026-10-14: P3 only).
                let (r, g, b) = NamedColors.displayP3(NamedColors.color(name, scheme))
                return Color(.displayP3, red: r, green: g, blue: b, opacity: 1)
            }
            light = color(.light)
            dark = color(.dark)
            increasedContrastLight = color(.lightMoreContrast)
            increasedContrastDark = color(.darkMoreContrast)
        }

        init(_ resolve: (NamedColors.Scheme) -> ExtremeColors.RGB) {
            func color(_ scheme: NamedColors.Scheme) -> Color {
                let rgb = resolve(scheme)
                return Color(.displayP3, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)
            }
            light = color(.light)
            dark = color(.dark)
            increasedContrastLight = color(.lightMoreContrast)
            increasedContrastDark = color(.darkMoreContrast)
        }

        public subscript(_ scheme: NamedColors.Scheme) -> Color {
            switch scheme {
            case .light: return light
            case .dark: return dark
            case .lightMoreContrast: return increasedContrastLight
            case .darkMoreContrast: return increasedContrastDark
            }
        }
    }

    // Extreme / Canvas Colors (shared appearance rule with Web via ExtremeColors)
    public static let extreme = SchemeColor { ExtremeColors.extreme(scheme: $0) }
    public static let extremeInverted = SchemeColor { ExtremeColors.extremeInverted(scheme: $0) }

    public static let red = SchemeColor(.red)
    public static let orange = SchemeColor(.orange)
    public static let yellow = SchemeColor(.yellow)
    public static let lime = SchemeColor(.lime)
    public static let green = SchemeColor(.green)
    public static let mint = SchemeColor(.mint)
    public static let cyan = SchemeColor(.cyan)
    public static let blue = SchemeColor(.blue)
    public static let indigo = SchemeColor(.indigo)
    public static let violet = SchemeColor(.violet)
    public static let magenta = SchemeColor(.magenta)
    public static let pink = SchemeColor(.pink)
    public static let gray = SchemeColor(.gray)
}
#endif
