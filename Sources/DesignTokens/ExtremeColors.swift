import EmbeddedSwiftUtilities
import WebTypes

/// Single canonical appearance rule for Gnorium's extreme/canvas polarity
/// colors (`extreme` and `extremeInverted`), shared by Apple (`AppleConstants`)
/// and Web (`WebFunctions`) so neither platform can drift across appearances.
///
/// Polarity rule:
/// - Light & Light (increased contrast): `extreme` = black `(0, 0, 0)`,
///   `extremeInverted` = white `(1, 1, 1)`
/// - Dark & Dark (increased contrast): `extreme` = white `(1, 1, 1)`,
///   `extremeInverted` = black `(0, 0, 0)`
public enum ExtremeColors {
  public struct RGB: Sendable, Equatable {
    public let r: Double
    public let g: Double
    public let b: Double

    public init(r: Double, g: Double, b: Double) {
      self.r = r
      self.g = g
      self.b = b
    }

    public static let black = RGB(r: 0, g: 0, b: 0)
    public static let white = RGB(r: 1, g: 1, b: 1)

    /// CSS color matching this RGB endpoint. Pure black and white emit the
    /// canonical CSS keywords (`black` and `white`).
    public var cssColor: CSS.Color {
      if r == 0 && g == 0 && b == 0 {
        return .black
      }
      if r == 1 && g == 1 && b == 1 {
        return .white
      }
      return rgb(Self.channelByte(r), Self.channelByte(g), Self.channelByte(b))
    }

    private static func channelByte(_ channel: Double) -> Int {
      if channel <= 0 { return 0 }
      if channel >= 1 { return 255 }
      return Int(channel * 255.0 + 0.5)
    }
  }

  /// Cross-platform appearance polarity (available in all targets, including
  /// Embedded Swift / WASI where `NamedColors` is not compiled).
  public enum Appearance: Sendable, Equatable {
    case light
    case lightMoreContrast
    case dark
    case darkMoreContrast

    public static let all: [Appearance] = [
      .light,
      .lightMoreContrast,
      .dark,
      .darkMoreContrast,
    ]

    public var isDark: Bool {
      switch self {
      case .dark, .darkMoreContrast: return true
      case .light, .lightMoreContrast: return false
      }
    }
  }

  public static func extreme(appearance: Appearance) -> RGB {
    appearance.isDark ? .white : .black
  }

  public static func extremeInverted(appearance: Appearance) -> RGB {
    appearance.isDark ? .black : .white
  }

  public static func extremeCSS(appearance: Appearance) -> CSS.Color {
    extreme(appearance: appearance).cssColor
  }

  public static func extremeInvertedCSS(appearance: Appearance) -> CSS.Color {
    extremeInverted(appearance: appearance).cssColor
  }

  #if SERVER || canImport(SwiftUI)
    public static func appearance(for scheme: NamedColors.Scheme) -> Appearance {
      switch scheme {
      case .light: return .light
      case .lightMoreContrast: return .lightMoreContrast
      case .dark: return .dark
      case .darkMoreContrast: return .darkMoreContrast
      }
    }

    public static func extreme(scheme: NamedColors.Scheme) -> RGB {
      extreme(appearance: appearance(for: scheme))
    }

    public static func extremeInverted(scheme: NamedColors.Scheme) -> RGB {
      extremeInverted(appearance: appearance(for: scheme))
    }

    public static func extremeCSS(scheme: NamedColors.Scheme) -> CSS.Color {
      extreme(scheme: scheme).cssColor
    }

    public static func extremeInvertedCSS(scheme: NamedColors.Scheme) -> CSS.Color {
      extremeInverted(scheme: scheme).cssColor
    }
  #endif
}
