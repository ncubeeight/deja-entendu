import SwiftUI
import UIKit

/// The palette from the "Déjà Entendu" home-screen design
/// (claude.ai/code/artifact/ee88d591-cb09-4093-a70a-4dbf66bf8534), lifted
/// into SwiftUI. Kept as plain Color constants rather than an asset
/// catalog color set so it's a single file to adjust.
enum AppTheme {
    static let background = Color(hex: 0xFBF6EF)
    static let surface = Color(hex: 0xFFFDF9)
    static let ink = Color(hex: 0x241C16)
    static let inkSoft = Color(hex: 0x7A6F63)
    static let line = Color(hex: 0xECE3D8)

    // Adaptive counterparts for the Home tab's own background/card/text
    // colors — Home was the only screen painting a fixed light surface
    // (background/surface/ink/inkSoft/line above are deliberately fixed,
    // since ink also has to stay dark everywhere it sits against the
    // always-light `rainbow` word-highlight colors in TranscriptWordToken).
    // Without these, dark mode left Home's status bar area and card text
    // sitting on a surface that never actually went dark, which is what
    // read as "forced light mode." homeInk/homeInkSoft mirror the
    // proportions and hues of their fixed counterparts rather than reusing
    // plain white/gray, so Home still reads as the same warm palette in
    // dark mode instead of a generic system dark theme.
    static let homeBackground = Color(light: 0xFBF6EF, dark: 0x17130F)
    static let homeSurface = Color(light: 0xFFFDF9, dark: 0x241F18)
    static let homeInk = Color(light: 0x241C16, dark: 0xF5EFE6)
    static let homeInkSoft = Color(light: 0x7A6F63, dark: 0xAEA192)
    static let homeLine = Color(light: 0xECE3D8, dark: 0x39332A)

    static let coral = Color(hex: 0xFF6B4A)
    static let coralSoft = Color(hex: 0xFFE4DA)
    static let teal = Color(hex: 0x2BBAA3)
    static let tealSoft = Color(hex: 0xDFF6F1)
    static let sky = Color(hex: 0x3D84D6)
    static let skySoft = Color(hex: 0xE1EDFB)
    static let gold = Color(hex: 0xE8A93D)
    static let goldSoft = Color(hex: 0xFCEFD7)
    static let lavender = Color(hex: 0x8B7CD6)
    static let lavenderSoft = Color(hex: 0xEAE6FA)
    static let rose = Color(hex: 0xE0609E)
    static let roseSoft = Color(hex: 0xFBE3EE)

    /// Soft backgrounds cycled across consecutive parsed words/tokens so
    /// word boundaries stay visible even in scripts with no whitespace
    /// between words (Japanese, Chinese) — the same six-hue set used
    /// elsewhere just at reduced saturation, so it reads as an accent
    /// rather than competing with the ink/coral UI.
    static let rainbow: [Color] = [coralSoft, goldSoft, tealSoft, skySoft, lavenderSoft, roseSoft]

    // Matches the blue-green header gradient on the GitHub Pages site
    // (jekyll-theme-cayman's .page-header: linear-gradient(120deg, #155799, #159957)).
    static let headerGradientStart = Color(hex: 0x155799)
    static let headerGradientEnd = Color(hex: 0x159957)
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// A color that resolves to `dark` when the effective trait
    /// collection (system setting, or this app's own Appearance override
    /// in Settings) is dark, and `light` otherwise.
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

extension View {
    /// Right-click menu for actions that are otherwise swipe-only: a Mac
    /// with a mouse has no swipe gesture, so those rows would have no way
    /// to be deleted. Does nothing on iPhone and iPad.
    @ViewBuilder
    func macContextMenu<MenuItems: View>(@ViewBuilder _ menuItems: () -> MenuItems) -> some View {
        #if targetEnvironment(macCatalyst)
        contextMenu(menuItems: menuItems)
        #else
        self
        #endif
    }

    /// Applies the Mac text size chosen in Settings to everything inside,
    /// including sheets and popovers. Does nothing on iPhone and iPad, which
    /// follow the system's Dynamic Type.
    @ViewBuilder
    func macTextSize() -> some View {
        #if targetEnvironment(macCatalyst)
        modifier(MacTextSizeModifier())
        #else
        self
        #endif
    }

    /// Use instead of `font(_:)` so the text follows the Mac text size.
    /// The same as `font(_:)` on iPhone and iPad.
    func scaledFont(_ font: Font) -> some View {
        modifier(ScaledFontModifier(font: font))
    }

    /// Scales text whose font a Form or List picks itself (section headers
    /// and footers) on the Mac. Leaves it alone on iPhone and iPad.
    @ViewBuilder
    func macScaledFont(_ font: Font) -> some View {
        #if targetEnvironment(macCatalyst)
        scaledFont(font)
        #else
        self
        #endif
    }

    /// For a Label that is a whole Form row. The built-in style gives the
    /// icon a fixed-width column on the Mac, which large text overruns.
    /// Does nothing on iPhone and iPad.
    @ViewBuilder
    func macRowLabel() -> some View {
        #if targetEnvironment(macCatalyst)
        labelStyle(MacRowLabelStyle())
        #else
        self
        #endif
    }
}

extension EnvironmentValues {
    /// How much larger than standard to draw text. Always 1 on iPhone and iPad.
    @Entry var textScale: CGFloat = 1
}

private struct ScaledFontModifier: ViewModifier {
    @Environment(\.textScale) private var textScale
    let font: Font

    func body(content: Content) -> some View {
        content.font(textScale == 1 ? font : font.scaled(by: textScale))
    }
}

#if targetEnvironment(macCatalyst)
private struct MacRowLabelStyle: LabelStyle {
    @Environment(\.textScale) private var textScale

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon.frame(minWidth: 26 * textScale)
            configuration.title
        }
    }
}

/// Mac Catalyst ignores Dynamic Type entirely (`dynamicTypeSize`, content size
/// trait overrides and `ScaledMetric` all have no effect), so the size is
/// applied by scaling each font: here for text with no font of its own, and
/// through `scaledFont(_:)` for the rest.
private struct MacTextSizeModifier: ViewModifier {
    @AppStorage(AppSettings.macTextSizeKey) private var textSize: MacTextSize = .standard

    func body(content: Content) -> some View {
        content
            .environment(\.textScale, textSize.scale)
            .environment(\.font, .body.scaled(by: textSize.scale))
    }
}
#endif
