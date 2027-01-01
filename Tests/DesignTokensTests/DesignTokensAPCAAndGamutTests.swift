import CSSBuilder
import CSSOMBuilder
import DesignTokens
import Foundation
import WebTypes
import XCTest

/// Regression and design-lock tests for `DesignTokens`:
/// - Hard design lock: exact stability of all 12 OKLCH hues, all 48 chromatic
///   scheme entries, gray scheme entries, all four neutral ramps, APCA Lc 60/75
///   targets, and exact `#0095EF` light link color.
/// - APCA solver brackets both signed contrast branches so dark gray
///   pages (e.g. `on: 32`) solve on the light-on-dark branch rather than
///   collapsing toward black, while preserving black/white scheme results and
///   saturating only when neither branch can meet the target.
/// - `srgbMaxChroma` routes directly through `NamedColors.maxChroma`,
///   returning exact `0` at endpoints (`L = 0, H = 30`, `L = 1`, out-of-range,
///   nonfinite) and keeping every linear sRGB channel strictly within `[0, 1]`.
/// - `ExtremeColors.RGB` normalizes nonfinite channels (`NaN`, `±∞`) to
///   `0.0` and clamps finite channels to `[0.0, 1.0]` before CSS serialization,
///   and `RGB(validatingR:g:b:)` rejects nonfinite inputs.
final class DesignTokensAPCAAndGamutTests: XCTestCase {

  // MARK: - Helpers

  private static func customProperties(in css: String) -> [String: String] {
    var result: [String: String] = [:]
    for line in css.split(whereSeparator: \.isNewline) {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      guard trimmed.hasPrefix("--"), trimmed.hasSuffix(";"), let colon = trimmed.firstIndex(of: ":") else {
        continue
      }
      let name = String(trimmed[..<colon])
      let value = trimmed[trimmed.index(after: colon)..<trimmed.index(before: trimmed.endIndex)]
      result[name] = value.trimmingCharacters(in: .whitespaces)
    }
    return result
  }

  /// Exact unrounded signed SAPC of an achromatic OKLCH color (`C = 0`) against
  /// an 8-bit gray background.
  private static func exactGraySAPC(_ color: NamedColors.OKLCH, on page: Int) -> Double {
    let clampedPage = min(255, max(0, page))
    let bg = Double(clampedPage) / 255.0
    let linear = min(1.0, max(0.0, NamedColors.linearSRGB(color).r))
    let encoded = linear <= 0.0031308 ? 12.92 * linear : 1.055 * pow(linear, 1.0 / 2.4) - 0.055
    let yTextRaw = pow(encoded, 2.4)
    let yBgRaw = pow(bg, 2.4)
    let yText = yTextRaw > 0.022 ? yTextRaw : yTextRaw + pow(0.022 - yTextRaw, 1.414)
    let yBg = yBgRaw > 0.022 ? yBgRaw : yBgRaw + pow(0.022 - yBgRaw, 1.414)
    if abs(yBg - yText) < 0.0005 { return 0.0 }
    return (
      yBg > yText
        ? (pow(yBg, 0.56) - pow(yText, 0.57)) * 1.14
        : (pow(yBg, 0.65) - pow(yText, 0.62)) * 1.14
    ) * 100.0
  }

  // MARK: - Hard Design Lock: 12 OKLCH Hues, 48 Chromatic Entries, APCA Lc 60/75, #0095EF, Neutral Ramps

  func testDesignLockTwelveOKLCHHuesAndAPCATargets() {
    XCTAssertEqual(NamedColors.Hue.allCases.count, 12)
    XCTAssertEqual(
      NamedColors.hueNames,
      ["red", "orange", "yellow", "lime", "green", "mint", "cyan", "blue", "indigo", "violet", "magenta", "pink"]
    )
    XCTAssertEqual(NamedColors.names, NamedColors.hueNames + ["gray"])
    XCTAssertEqual(NamedColors.redHue, 29.2338851923, accuracy: 1e-6)

    for (index, hue) in NamedColors.Hue.allCases.enumerated() {
      let expectedAngle = (NamedColors.redHue + 30.0 * Double(index)).truncatingRemainder(dividingBy: 360.0)
      XCTAssertEqual(NamedColors.hue(hue), expectedAngle, accuracy: 1e-12, "\(hue)")
      XCTAssertEqual(NamedColors.hue(named: hue.rawValue), NamedColors.hue(hue), "\(hue)")
    }

    XCTAssertEqual(NamedColors.namedLc, 60.0)
    XCTAssertEqual(NamedColors.namedLcMoreContrast, 75.0)
  }

  func testDesignLockAll48ChromaticSchemeEntriesAndGrayAndLightLinkHex() {
    struct ExpectedEntry {
      let hue: NamedColors.Hue
      let scheme: NamedColors.Scheme
      let p3CSS: String
      let clipHex: String
    }

    let expectedEntries: [ExpectedEntry] = [
      // Red
      .init(hue: .red, scheme: .light, p3CSS: "oklch(0.6684 0.2770 29.2339)", clipHex: "#FF0000"),
      .init(hue: .red, scheme: .lightMoreContrast, p3CSS: "oklch(0.5497 0.2518 29.2339)", clipHex: "#DF0000"),
      .init(hue: .red, scheme: .dark, p3CSS: "oklch(0.7765 0.1683 29.2339)", clipHex: "#FF8775"),
      .init(hue: .red, scheme: .darkMoreContrast, p3CSS: "oklch(0.8524 0.1039 29.2339)", clipHex: "#FFB5A7"),
      // Orange
      .init(hue: .orange, scheme: .light, p3CSS: "oklch(0.6575 0.1775 59.2339)", clipHex: "#DD7000"),
      .init(hue: .orange, scheme: .lightMoreContrast, p3CSS: "oklch(0.5473 0.1477 59.2339)", clipHex: "#AD5600"),
      .init(hue: .orange, scheme: .dark, p3CSS: "oklch(0.7722 0.2046 59.2339)", clipHex: "#FF8D00"),
      .init(hue: .orange, scheme: .darkMoreContrast, p3CSS: "oklch(0.8494 0.1275 59.2339)", clipHex: "#FFB975"),
      // Yellow
      .init(hue: .yellow, scheme: .light, p3CSS: "oklch(0.6477 0.1527 89.2339)", clipHex: "#B38800"),
      .init(hue: .yellow, scheme: .lightMoreContrast, p3CSS: "oklch(0.5396 0.1272 89.2339)", clipHex: "#8C6900"),
      .init(hue: .yellow, scheme: .dark, p3CSS: "oklch(0.7605 0.1793 89.2339)", clipHex: "#DEA900"),
      .init(hue: .yellow, scheme: .darkMoreContrast, p3CSS: "oklch(0.8426 0.1987 89.2339)", clipHex: "#FFC200"),
      // Lime
      .init(hue: .lime, scheme: .light, p3CSS: "oklch(0.6368 0.1747 119.2339)", clipHex: "#809800"),
      .init(hue: .lime, scheme: .lightMoreContrast, p3CSS: "oklch(0.5306 0.1456 119.2339)", clipHex: "#637600"),
      .init(hue: .lime, scheme: .dark, p3CSS: "oklch(0.7476 0.2052 119.2339)", clipHex: "#A0BD00"),
      .init(hue: .lime, scheme: .darkMoreContrast, p3CSS: "oklch(0.8284 0.2273 119.2339)", clipHex: "#B8D900"),
      // Green
      .init(hue: .green, scheme: .light, p3CSS: "oklch(0.6167 0.2417 149.2339)", clipHex: "#00A813"),
      .init(hue: .green, scheme: .lightMoreContrast, p3CSS: "oklch(0.5130 0.2010 149.2339)", clipHex: "#00830C"),
      .init(hue: .green, scheme: .dark, p3CSS: "oklch(0.7249 0.2841 149.2339)", clipHex: "#00D11A"),
      .init(hue: .green, scheme: .darkMoreContrast, p3CSS: "oklch(0.8037 0.3149 149.2339)", clipHex: "#00F020"),
      // Mint
      .init(hue: .mint, scheme: .light, p3CSS: "oklch(0.6235 0.1542 179.2339)", clipHex: "#00A489"),
      .init(hue: .mint, scheme: .lightMoreContrast, p3CSS: "oklch(0.5188 0.1283 179.2339)", clipHex: "#007F6A"),
      .init(hue: .mint, scheme: .dark, p3CSS: "oklch(0.7326 0.1812 179.2339)", clipHex: "#00CBAB"),
      .init(hue: .mint, scheme: .darkMoreContrast, p3CSS: "oklch(0.8121 0.2008 179.2339)", clipHex: "#00E9C5"),
      // Cyan
      .init(hue: .cyan, scheme: .light, p3CSS: "oklch(0.6288 0.1446 209.2339)", clipHex: "#009FB8"),
      .init(hue: .cyan, scheme: .lightMoreContrast, p3CSS: "oklch(0.5233 0.1204 209.2339)", clipHex: "#007B8F"),
      .init(hue: .cyan, scheme: .dark, p3CSS: "oklch(0.7389 0.1700 209.2339)", clipHex: "#00C5E4"),
      .init(hue: .cyan, scheme: .darkMoreContrast, p3CSS: "oklch(0.8206 0.1824 209.2339)", clipHex: "#00E2FF"),
      // Blue
      .init(hue: .blue, scheme: .light, p3CSS: "oklch(0.6374 0.1884 239.2339)", clipHex: "#0095EF"),
      .init(hue: .blue, scheme: .lightMoreContrast, p3CSS: "oklch(0.5302 0.1567 239.2339)", clipHex: "#0074BB"),
      .init(hue: .blue, scheme: .dark, p3CSS: "oklch(0.7528 0.1547 239.2339)", clipHex: "#34BAFF"),
      .init(hue: .blue, scheme: .darkMoreContrast, p3CSS: "oklch(0.8369 0.0994 239.2339)", clipHex: "#8BD3FF"),
      // Indigo
      .init(hue: .indigo, scheme: .light, p3CSS: "oklch(0.6555 0.1972 269.2339)", clipHex: "#6184FF"),
      .init(hue: .indigo, scheme: .lightMoreContrast, p3CSS: "oklch(0.5538 0.2635 269.2339)", clipHex: "#3C53FF"),
      .init(hue: .indigo, scheme: .dark, p3CSS: "oklch(0.7635 0.1307 269.2339)", clipHex: "#91AEFF"),
      .init(hue: .indigo, scheme: .darkMoreContrast, p3CSS: "oklch(0.8435 0.0842 269.2339)", clipHex: "#B5CAFF"),
      // Violet
      .init(hue: .violet, scheme: .light, p3CSS: "oklch(0.6689 0.2236 299.2339)", clipHex: "#AB6AFF"),
      .init(hue: .violet, scheme: .lightMoreContrast, p3CSS: "oklch(0.5660 0.3031 299.2339)", clipHex: "#9601FF"),
      .init(hue: .violet, scheme: .dark, p3CSS: "oklch(0.7728 0.1481 299.2339)", clipHex: "#C39EFF"),
      .init(hue: .violet, scheme: .darkMoreContrast, p3CSS: "oklch(0.8495 0.0955 299.2339)", clipHex: "#D6C0FF"),
      // Magenta
      .init(hue: .magenta, scheme: .light, p3CSS: "oklch(0.6761 0.3385 329.2339)", clipHex: "#FB00F8"),
      .init(hue: .magenta, scheme: .lightMoreContrast, p3CSS: "oklch(0.5595 0.2801 329.2339)", clipHex: "#C300C1"),
      .init(hue: .magenta, scheme: .dark, p3CSS: "oklch(0.7885 0.2498 329.2339)", clipHex: "#FF71FF"),
      .init(hue: .magenta, scheme: .darkMoreContrast, p3CSS: "oklch(0.8604 0.1603 329.2339)", clipHex: "#FFA9FF"),
      // Pink
      .init(hue: .pink, scheme: .light, p3CSS: "oklch(0.6693 0.3059 359.2339)", clipHex: "#FF0090"),
      .init(hue: .pink, scheme: .lightMoreContrast, p3CSS: "oklch(0.5537 0.2530 359.2339)", clipHex: "#D8006F"),
      .init(hue: .pink, scheme: .dark, p3CSS: "oklch(0.7811 0.1823 359.2339)", clipHex: "#FF7FB5"),
      .init(hue: .pink, scheme: .darkMoreContrast, p3CSS: "oklch(0.8554 0.1121 359.2339)", clipHex: "#FFB0CD"),
    ]

    XCTAssertEqual(expectedEntries.count, 48)

    for entry in expectedEntries {
      let color = NamedColors.color(entry.hue.name, entry.scheme)
      XCTAssertEqual(
        NamedColors.cssP3(hue: entry.hue, entry.scheme),
        entry.p3CSS,
        "\(entry.hue).\(entry.scheme) P3 CSS"
      )
      XCTAssertEqual(
        NamedColors.clipHex(entry.hue.name, entry.scheme),
        entry.clipHex,
        "\(entry.hue).\(entry.scheme) clip hex"
      )
      XCTAssertTrue(
        NamedColors.inDisplayP3(color, tolerance: 1e-12),
        "\(entry.hue).\(entry.scheme) must stay inside Display P3"
      )

      let page = entry.scheme.isDark ? 0 : 255
      let expectedTargetLc = entry.scheme.isMoreContrast ? NamedColors.namedLcMoreContrast : NamedColors.namedLc
      let signedLc = NamedColors.lcP3(color, on: page)
      if entry.scheme.isDark {
        XCTAssertLessThan(signedLc, 0, "\(entry.hue).\(entry.scheme) must have negative (light-on-dark) Lc")
      } else {
        XCTAssertGreaterThan(signedLc, 0, "\(entry.hue).\(entry.scheme) must have positive (dark-on-light) Lc")
      }
      XCTAssertEqual(
        abs(signedLc),
        expectedTargetLc,
        accuracy: 0.15,
        "\(entry.hue).\(entry.scheme) APCA P3 Lc"
      )
    }

    // Achromatic gray entries across all four schemes.
    XCTAssertEqual(NamedColors.clipHex(.gray, .light), "#8E8E8E")
    XCTAssertEqual(NamedColors.clipHex(.gray, .lightMoreContrast), "#6E6E6E")
    XCTAssertEqual(NamedColors.clipHex(.gray, .dark), "#B1B1B1")
    XCTAssertEqual(NamedColors.clipHex(.gray, .darkMoreContrast), "#CBCBCB")

    // Exact #0095EF light link color lock through emitted light CSS tokens.
    XCTAssertEqual(NamedColors.clipHex(.blue, .light), "#0095EF")
    let rendered = CSSBuilder.render {
      pseudoClass(.root) {
        SourceTokensLightModeLessContrastCSS()
        AppliedTokensCSS()
      }
    }
    let decls = Self.customProperties(in: rendered)
    XCTAssertEqual(decls["--color-link"], "var(--glyph-blue)")
    XCTAssertEqual(decls["--glyph-blue"], NamedColors.css(.blue, .light))
  }

  func testStandardLinkHoverAndActiveTokensUseOklabExtremeMix() {
    let rendered = CSSBuilder.render {
      pseudoClass(.root) {
        AppliedTokensCSS()
      }
    }
    let decls = Self.customProperties(in: rendered)

    let expectedStandardLinks:
      [(token: String, expectedValue: String, constant: CSS.Color, matchingNamedToken: String?)] = [
        ("--color-link", "var(--glyph-blue)", colorLink, "--color-blue"),
        (
          "--color-link-hover",
          "color-mix(in oklab, var(--glyph-blue) 80%, var(--extreme))",
          colorLinkHover,
          "--color-blue-hover"
        ),
        (
          "--color-link-active",
          "color-mix(in oklab, var(--glyph-blue) 65%, var(--extreme))",
          colorLinkActive,
          "--color-blue-active"
        ),
        ("--color-link-focus", "var(--glyph-blue)", colorLinkFocus, nil),
        ("--color-link-visited", "var(--glyph-orange)", colorLinkVisited, "--color-orange"),
        (
          "--color-link-visited-hover",
          "color-mix(in oklab, var(--glyph-orange) 80%, var(--extreme))",
          colorLinkVisitedHover,
          "--color-orange-hover"
        ),
        (
          "--color-link-visited-active",
          "color-mix(in oklab, var(--glyph-orange) 65%, var(--extreme))",
          colorLinkVisitedActive,
          "--color-orange-active"
        ),
        ("--color-link-red", "var(--glyph-red)", colorLinkRed, "--color-red"),
        (
          "--color-link-red-hover",
          "color-mix(in oklab, var(--glyph-red) 80%, var(--extreme))",
          colorLinkRedHover,
          "--color-red-hover"
        ),
        (
          "--color-link-red-active",
          "color-mix(in oklab, var(--glyph-red) 65%, var(--extreme))",
          colorLinkRedActive,
          "--color-red-active"
        ),
        ("--color-link-red-focus", "var(--glyph-blue)", colorLinkRedFocus, nil),
        ("--color-link-red-visited", "var(--glyph-pink)", colorLinkRedVisited, "--color-pink"),
        (
          "--color-link-red-visited-hover",
          "color-mix(in oklab, var(--glyph-pink) 80%, var(--extreme))",
          colorLinkRedVisitedHover,
          "--color-pink-hover"
        ),
        (
          "--color-link-red-visited-active",
          "color-mix(in oklab, var(--glyph-pink) 65%, var(--extreme))",
          colorLinkRedVisitedActive,
          "--color-pink-active"
        ),
      ]

    for spec in expectedStandardLinks {
      let actual = decls[spec.token]
      XCTAssertEqual(actual, spec.expectedValue, spec.token)
      XCTAssertEqual(spec.constant.value, "var(\(spec.token))", spec.token)
      XCTAssertFalse(
        actual?.contains("oklch(from") ?? true,
        "\(spec.token) must not use relative oklch(from ...) lightness shifts"
      )
      XCTAssertFalse(
        actual?.contains("--glyph-l-") ?? true,
        "\(spec.token) must not depend on --glyph-l-*-offset"
      )
      if let namedToken = spec.matchingNamedToken {
        XCTAssertEqual(actual, decls[namedToken], "\(spec.token) must match \(namedToken)")
      }
    }

    let expectedInvertedLinks: [(String, String)] = [
      ("--color-link-inverted-hover", "color-mix(in oklab, var(--glyph-inverted-blue) 80%, var(--extreme-inverted))"),
      ("--color-link-inverted-active", "color-mix(in oklab, var(--glyph-inverted-blue) 65%, var(--extreme-inverted))"),
      ("--color-link-inverted-visited-hover", "color-mix(in oklab, var(--glyph-inverted-orange) 80%, var(--extreme-inverted))"),
      ("--color-link-inverted-visited-active", "color-mix(in oklab, var(--glyph-inverted-orange) 65%, var(--extreme-inverted))"),
      ("--color-link-red-inverted-hover", "color-mix(in oklab, var(--glyph-inverted-red) 80%, var(--extreme-inverted))"),
      ("--color-link-red-inverted-active", "color-mix(in oklab, var(--glyph-inverted-red) 65%, var(--extreme-inverted))"),
      ("--color-link-red-inverted-visited-hover", "color-mix(in oklab, var(--glyph-inverted-pink) 80%, var(--extreme-inverted))"),
      ("--color-link-red-inverted-visited-active", "color-mix(in oklab, var(--glyph-inverted-pink) 65%, var(--extreme-inverted))"),
    ]
    for (token, expectedValue) in expectedInvertedLinks {
      XCTAssertEqual(decls[token], expectedValue, token)
    }
  }

  func testDesignLockAllFourNeutralRampsAndCurrentLineGray() {
    let expectedRamps: [NamedColors.Scheme: [NamedColors.Neutral: Int]] = [
      .light: [
        .fillSecondary: 248,
        .fillTertiary: 241,
        .fillGrayQuaternary: 234,
        .fillQuaternary: 227,
        .fillGrayTertiary: 220,
        .borderSecondary: 185,
        .border: 148,
        .glyphGrayQuaternary: 127,
        .glyphGrayTertiary: 105,
        .glyphGraySecondary: 104,
        .glyphGray: 21,
      ],
      .lightMoreContrast: [
        .fillSecondary: 248,
        .fillTertiary: 241,
        .fillGrayQuaternary: 234,
        .fillQuaternary: 227,
        .fillGrayTertiary: 220,
        .borderSecondary: 160,
        .border: 89,
        .glyphGrayQuaternary: 78,
        .glyphGrayTertiary: 66,
        .glyphGraySecondary: 65,
        .glyphGray: 15,
      ],
      .dark: [
        .fillSecondary: 39,
        .fillTertiary: 56,
        .fillGrayQuaternary: 68,
        .fillQuaternary: 80,
        .fillGrayTertiary: 91,
        .borderSecondary: 135,
        .border: 172,
        .glyphGrayQuaternary: 190,
        .glyphGrayTertiary: 207,
        .glyphGraySecondary: 208,
        .glyphGray: 251,
      ],
      .darkMoreContrast: [
        .fillSecondary: 39,
        .fillTertiary: 56,
        .fillGrayQuaternary: 68,
        .fillQuaternary: 80,
        .fillGrayTertiary: 91,
        .borderSecondary: 161,
        .border: 218,
        .glyphGrayQuaternary: 226,
        .glyphGrayTertiary: 233,
        .glyphGraySecondary: 234,
        .glyphGray: 251,
      ],
    ]

    for scheme in NamedColors.Scheme.allCases {
      let ramp = NamedColors.neutralRamp(scheme)
      XCTAssertEqual(ramp, expectedRamps[scheme], "Neutral ramp mismatch for \(scheme)")

      let expectedCurrentLine = scheme.isDark ? 10 : 248
      XCTAssertEqual(NamedColors.currentLineGray(scheme), expectedCurrentLine, "currentLineGray(\(scheme))")

      let binaryBorder = NamedColors.inputBinaryBorderGray(scheme)
      let page = scheme.isDark ? 0 : 255
      for surface in [page, ramp[.fillSecondary]!, ramp[.fillTertiary]!, ramp[.fillGrayQuaternary]!] {
        XCTAssertGreaterThanOrEqual(
          NamedColors.wcag(binaryBorder, surface),
          3.0,
          "\(scheme) binary border must meet 3:1 against surface \(surface)"
        )
      }
    }
  }

  // MARK: - APCA Dual-Branch Polarity Solving

  func testF85APCASolverSelectsLightOnDarkBranchForDarkGrayPages() {
    // Counterexample: gray at |SAPC| = 62.7 (Lc 60) on dark gray page 32.
    let grayOn32 = NamedColors.color(.gray, apca: 62.7, on: 32)
    XCTAssertGreaterThan(grayOn32.l, 0.5, "Must solve lighter than dark-gray background 32, not collapse toward black")
    let signedGraySAPC = Self.exactGraySAPC(grayOn32, on: 32)
    XCTAssertLessThan(signedGraySAPC, 0, "Dark gray background 32 must select light-on-dark polarity")
    XCTAssertEqual(abs(signedGraySAPC), 62.7, accuracy: 1e-4)
    XCTAssertEqual(abs(NamedColors.APCA.lc(sapc: signedGraySAPC)), 60.0, accuracy: 1e-4)

    // Near-black nonzero background (page = 1) previously collapsed to black (0 SAPC).
    let grayOn1 = NamedColors.color(.gray, apca: 62.7, on: 1)
    let signedOn1 = Self.exactGraySAPC(grayOn1, on: 1)
    XCTAssertLessThan(signedOn1, 0)
    XCTAssertEqual(abs(signedOn1), 62.7, accuracy: 1e-4)

    // All 12 chromatic hues must likewise solve on the light-on-dark branch on page 32.
    for hue in NamedColors.Hue.allCases {
      let solved = NamedColors.color(hue.name, apca: 62.7, on: 32)
      let signed = NamedColors.APCA.sapcP3(solved, background: 32.0 / 255.0)
      XCTAssertLessThan(signed, 0, "\(hue) on page 32 must select light-on-dark polarity")
      XCTAssertEqual(abs(signed), 62.7, accuracy: 0.2, "\(hue) on page 32 must meet |SAPC| ≈ 62.7")
      XCTAssertTrue(NamedColors.inDisplayP3(solved, tolerance: 1e-12), "\(hue) on page 32 must stay in Display P3")
    }

    // Light gray background (page = 220) solves on the dark-on-light branch.
    let grayOn220 = NamedColors.color(.gray, apca: 62.7, on: 220)
    let signedOn220 = Self.exactGraySAPC(grayOn220, on: 220)
    XCTAssertGreaterThan(signedOn220, 0)
    XCTAssertEqual(abs(signedOn220), 62.7, accuracy: 1e-4)

    let blueOn220 = NamedColors.color(.blue, apca: 62.7, on: 220)
    let signedBlueOn220 = NamedColors.APCA.sapcP3(blueOn220, background: 220.0 / 255.0)
    XCTAssertGreaterThan(signedBlueOn220, 0)
    XCTAssertEqual(abs(signedBlueOn220), 62.7, accuracy: 0.2)
  }

  func testF85APCASolverDualBranchDeterminismSaturationAndSchemePreservation() {
    // Both branches attainable on page 128 (darkMax ≈ 39.89, lightMax ≈ 75.10):
    // deterministically picks light-on-dark (higher headroom) and reaches target 30.
    let grayOn128 = NamedColors.color(.gray, apca: 30.0, on: 128)
    let sapcOn128 = Self.exactGraySAPC(grayOn128, on: 128)
    XCTAssertLessThan(sapcOn128, 0)
    XCTAssertEqual(abs(sapcOn128), 30.0, accuracy: 1e-4)
    XCTAssertEqual(grayOn128, NamedColors.color(.gray, apca: 30.0, on: 128))

    // Both branches attainable on page 200 (darkMax ≈ 76.98, lightMax ≈ 35.96):
    // deterministically picks dark-on-light (higher headroom) and reaches target 30.
    let grayOn200 = NamedColors.color(.gray, apca: 30.0, on: 200)
    let sapcOn200 = Self.exactGraySAPC(grayOn200, on: 200)
    XCTAssertGreaterThan(sapcOn200, 0)
    XCTAssertEqual(abs(sapcOn200), 30.0, accuracy: 1e-4)

    // Unattainable target on page 128 (target 90 > lightMax ≈ 75.10 > darkMax ≈ 39.89):
    // saturates to pure white (L = 1.0) rather than black.
    let satLightGray = NamedColors.color(.gray, apca: 90.0, on: 128)
    XCTAssertEqual(satLightGray.l, 1.0)
    XCTAssertEqual(abs(Self.exactGraySAPC(satLightGray, on: 128)), 75.10, accuracy: 0.05)

    let satLightBlue = NamedColors.color(.blue, apca: 90.0, on: 128)
    XCTAssertEqual(satLightBlue.l, 1.0)
    XCTAssertEqual(satLightBlue.c, 0.0)

    // Unattainable target on page 165 (target 90 > darkMax ≈ 58.25 > lightMax ≈ 56.19):
    // saturates to pure black (L = 0.0).
    let satDarkGray = NamedColors.color(.gray, apca: 90.0, on: 165)
    XCTAssertEqual(satDarkGray.l, 0.0)
    XCTAssertEqual(abs(Self.exactGraySAPC(satDarkGray, on: 165)), 58.25, accuracy: 0.05)

    let satDarkBlue = NamedColors.color(.blue, apca: 90.0, on: 165)
    XCTAssertEqual(satDarkBlue.l, 0.0)
    XCTAssertEqual(satDarkBlue.c, 0.0)

    // Direct calls on black (0) and white (255) match scheme tables exactly.
    for name in NamedColors.Name.allCases {
      XCTAssertEqual(NamedColors.color(name, apca: 62.7, on: 255), NamedColors.color(name, .light))
      XCTAssertEqual(NamedColors.color(name, apca: 77.7, on: 255), NamedColors.color(name, .lightMoreContrast))
      XCTAssertEqual(NamedColors.color(name, apca: 62.7, on: 0), NamedColors.color(name, .dark))
      XCTAssertEqual(NamedColors.color(name, apca: 77.7, on: 0), NamedColors.color(name, .darkMoreContrast))
    }

    // Out-of-range page clamping and nonfinite/negative targets stay finite and well-defined.
    XCTAssertEqual(NamedColors.color(.blue, apca: 62.7, on: -10), NamedColors.color(.blue, apca: 62.7, on: 0))
    XCTAssertEqual(NamedColors.color(.blue, apca: 62.7, on: 300), NamedColors.color(.blue, apca: 62.7, on: 255))
    for badTarget in [Double.nan, -10.0, Double.infinity, -Double.infinity] {
      let g = NamedColors.color(.gray, apca: badTarget, on: 32)
      let b = NamedColors.color(.blue, apca: badTarget, on: 32)
      XCTAssertTrue(g.l.isFinite && g.c.isFinite && g.h.isFinite)
      XCTAssertTrue(b.l.isFinite && b.c.isFinite && b.h.isFinite)
    }
  }

  // MARK: - sRGB Gamut Solver Unification, Endpoints & Strict Channel Bounds

  func testF86SRGBGamutSolversParityEndpointsAndChannelBounds() {
    // Counterexample: L = 0, H = 30 must return 0 chroma with zero negative RGB component.
    let endpointWeb = srgbMaxChroma(l: 0.0, h: 30.0)
    let endpointCanonical = NamedColors.maxChroma(l: 0.0, h: 30.0)
    XCTAssertEqual(endpointWeb, 0.0)
    XCTAssertEqual(endpointCanonical, 0.0)
    let endpointRGB = NamedColors.linearSRGB(.init(0.0, endpointWeb, 30.0))
    XCTAssertEqual(endpointRGB.r, 0.0)
    XCTAssertEqual(endpointRGB.g, 0.0)
    XCTAssertEqual(endpointRGB.b, 0.0)

    let hues: [Double] = [0.0, 30.0, 90.0, 180.0, 270.0, 360.0] + NamedColors.Hue.allCases.map(NamedColors.hue)

    // Endpoints, out-of-range, and nonfinite inputs always return exact 0 from both APIs.
    for h in hues {
      for endpointL in [-0.5, 0.0, 1.0, 1.5, Double.nan, Double.infinity, -Double.infinity] {
        XCTAssertEqual(srgbMaxChroma(l: endpointL, h: h), 0.0, "L=\(endpointL), H=\(h)")
        XCTAssertEqual(NamedColors.maxChroma(l: endpointL, h: h), 0.0, "L=\(endpointL), H=\(h)")
      }
    }
    for badH in [Double.nan, Double.infinity, -Double.infinity] {
      XCTAssertEqual(srgbMaxChroma(l: 0.5, h: badH), 0.0)
      XCTAssertEqual(NamedColors.maxChroma(l: 0.5, h: badH), 0.0)
      let peak = srgbGamutPeak(h: badH)
      XCTAssertEqual(peak.l, 0.0)
      XCTAssertEqual(peak.c, 0.0)
    }

    // Exact parity and strict [0, 1] linear sRGB channel bounds across lightnesses and hues.
    let lightnesses: [Double] = [0.0, 1e-6, 1e-4, 0.01, 0.25, 0.5, 0.75, 0.99, 0.9999, 1.0]
    for h in hues {
      for l in lightnesses {
        let webChroma = srgbMaxChroma(l: l, h: h)
        let canonicalChroma = NamedColors.maxChroma(l: l, h: h)
        XCTAssertEqual(webChroma, canonicalChroma, "Solver parity mismatch at L=\(l), H=\(h)")
        XCTAssertGreaterThanOrEqual(webChroma, 0.0)
        if l >= 0.01 && l <= 0.99 {
          XCTAssertGreaterThan(webChroma, 0.0, "Interior lightness L=\(l), H=\(h) must have positive sRGB chroma")
        }

        let rgb = NamedColors.linearSRGB(.init(l, webChroma, h))
        XCTAssertGreaterThanOrEqual(rgb.r, 0.0, "Negative R at L=\(l), H=\(h)")
        XCTAssertLessThanOrEqual(rgb.r, 1.0, "R > 1 at L=\(l), H=\(h)")
        XCTAssertGreaterThanOrEqual(rgb.g, 0.0, "Negative G at L=\(l), H=\(h)")
        XCTAssertLessThanOrEqual(rgb.g, 1.0, "G > 1 at L=\(l), H=\(h)")
        XCTAssertGreaterThanOrEqual(rgb.b, 0.0, "Negative B at L=\(l), H=\(h)")
        XCTAssertLessThanOrEqual(rgb.b, 1.0, "B > 1 at L=\(l), H=\(h)")
      }
    }

    let bluePeak = srgbGamutPeak(h: NamedColors.hue(.blue))
    XCTAssertGreaterThan(bluePeak.l, 0.0)
    XCTAssertLessThan(bluePeak.l, 1.0)
    XCTAssertGreaterThan(bluePeak.c, 0.0)
    let peakRGB = NamedColors.linearSRGB(.init(bluePeak.l, bluePeak.c, NamedColors.hue(.blue)))
    XCTAssertTrue(peakRGB.r >= 0 && peakRGB.r <= 1 && peakRGB.g >= 0 && peakRGB.g <= 1 && peakRGB.b >= 0 && peakRGB.b <= 1)
  }

  // MARK: - ExtremeColors Nonfinite RGB Normalization & Validation

  func testF87ExtremeColorsNonfiniteRGBNormalizationAndValidation() {
    // Counterexample: NaN channel never traps during CSS generation.
    let nanRed = ExtremeColors.RGB(r: .nan, g: 0, b: 0)
    XCTAssertEqual(nanRed, .black)
    XCTAssertEqual(nanRed.cssColor.value, "black")
    XCTAssertEqual(nanRed, nanRed, "Normalized RGB preserves reflexive Equatable")

    // Nonfinite values in every channel normalize to 0.0 while preserving valid finite siblings.
    let nonfiniteCases: [(Double, Double, Double, String)] = [
      (.nan, 0.5, 1.0, "rgb(0, 128, 255)"),
      (0.5, .signalingNaN, 1.0, "rgb(128, 0, 255)"),
      (1.0, 0.5, .nan, "rgb(255, 128, 0)"),
      (.infinity, 0.5, -.infinity, "rgb(0, 128, 0)"),
      (-.infinity, .infinity, .nan, "black"),
    ]
    for (r, g, b, expectedCSS) in nonfiniteCases {
      let color = ExtremeColors.RGB(r: r, g: g, b: b)
      XCTAssertTrue(color.r.isFinite && color.g.isFinite && color.b.isFinite)
      XCTAssertEqual(color.cssColor.value, expectedCSS)
    }

    // Finite out-of-range channels clamp deterministically to [0.0, 1.0].
    let clamped = ExtremeColors.RGB(r: -0.5, g: 1.5, b: 0.5)
    XCTAssertEqual(clamped.r, 0.0)
    XCTAssertEqual(clamped.g, 1.0)
    XCTAssertEqual(clamped.b, 0.5)
    XCTAssertEqual(clamped.cssColor.value, "rgb(0, 255, 128)")

    XCTAssertEqual(ExtremeColors.RGB(r: -0.0, g: -1.0, b: 0.0).cssColor.value, "black")
    XCTAssertEqual(ExtremeColors.RGB(r: 2.0, g: 1.0, b: 3.0).cssColor.value, "white")

    // Failable validating initializer rejects every nonfinite input.
    XCTAssertNil(ExtremeColors.RGB(validatingR: .nan, g: 0, b: 0))
    XCTAssertNil(ExtremeColors.RGB(validatingR: 0, g: .signalingNaN, b: 0))
    XCTAssertNil(ExtremeColors.RGB(validatingR: 0, g: 0, b: .infinity))
    XCTAssertNil(ExtremeColors.RGB(validatingR: -.infinity, g: 1, b: 1))

    // Validating initializer accepts finite channels and applies [0, 1] clamping.
    let validBlack = ExtremeColors.RGB(validatingR: 0, g: 0, b: 0)
    XCTAssertEqual(validBlack, .black)
    XCTAssertEqual(validBlack?.cssColor.value, "black")

    let validWhite = ExtremeColors.RGB(validatingR: 1, g: 1, b: 1)
    XCTAssertEqual(validWhite, .white)
    XCTAssertEqual(validWhite?.cssColor.value, "white")

    let validMid = ExtremeColors.RGB(validatingR: 0.25, g: 0.5, b: 0.75)
    XCTAssertNotNil(validMid)
    XCTAssertEqual(validMid?.cssColor.value, "rgb(64, 128, 191)")

    let validClamped = ExtremeColors.RGB(validatingR: -0.2, g: 1.2, b: 0.5)
    XCTAssertEqual(validClamped, ExtremeColors.RGB(r: 0.0, g: 1.0, b: 0.5))

    // Existing extreme/inverted scheme polarity remains locked.
    XCTAssertEqual(ExtremeColors.extremeCSS(scheme: .light).value, "black")
    XCTAssertEqual(ExtremeColors.extremeInvertedCSS(scheme: .light).value, "white")
    XCTAssertEqual(ExtremeColors.extremeCSS(scheme: .lightMoreContrast).value, "black")
    XCTAssertEqual(ExtremeColors.extremeInvertedCSS(scheme: .lightMoreContrast).value, "white")
    XCTAssertEqual(ExtremeColors.extremeCSS(scheme: .dark).value, "white")
    XCTAssertEqual(ExtremeColors.extremeInvertedCSS(scheme: .dark).value, "black")
    XCTAssertEqual(ExtremeColors.extremeCSS(scheme: .darkMoreContrast).value, "white")
    XCTAssertEqual(ExtremeColors.extremeInvertedCSS(scheme: .darkMoreContrast).value, "black")
  }
}
