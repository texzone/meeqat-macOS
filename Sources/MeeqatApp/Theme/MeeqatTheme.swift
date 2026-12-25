import AppKit
import CoreText
import MeeqatCore
import SwiftUI

public enum MeeqatColors {
    public static let obsidianDeep = Color(hex: 0x070A12)
    public static let obsidianSurface = Color(hex: 0x0C111E)
    public static let obsidianCard = Color(hex: 0x101526)
    public static let obsidianElevated = Color(hex: 0x171E34)
    public static let champagneGold = Color(hex: 0xE5C68A)
    public static let warmBrass = Color(hex: 0xC59B57)
    public static let ivoryText = Color(hex: 0xF6F1E7)
    public static let mutedIvory = Color(hex: 0xF6F1E7, opacity: 0.68)
    public static let faintIvory = Color(hex: 0xF6F1E7, opacity: 0.42)
    public static let subtleBorder = Color.white.opacity(0.085)
    public static let goldBorder = Color(hex: 0xE5C68A, opacity: 0.42)
    public static let hairline = Color.white.opacity(0.065)
    public static let glassSurface = Color(hex: 0x0B101E, opacity: 0.56)
    public static let coralAlert = Color(hex: 0xE07A5F)
    public static let emeraldReady = Color(hex: 0x7FD1AE)
    public static let amberWarn = Color(hex: 0xF0B45B)
}

public extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

public struct CelestialSkyPalette: Sendable {
    public let zenith: Color
    public let middle: Color
    public let horizon: Color
    public let accent: Color
    public let duneBack: Color
    public let duneFront: Color
    public let isNightSky: Bool

    public static func forPrayer(_ prayer: PrayerType, dynamic: Bool = true) -> CelestialSkyPalette {
        if !dynamic { return isha }
        switch prayer {
        case .fajr: return fajr
        case .sunrise: return sunrise
        case .dhuhr: return dhuhr
        case .asr: return asr
        case .maghrib: return maghrib
        case .isha, .qiyam: return isha
        }
    }

    public static let fajr = CelestialSkyPalette(
        zenith: Color(hex: 0x090E24), middle: Color(hex: 0x1F2B52), horizon: Color(hex: 0x9A596B),
        accent: Color(hex: 0xEFBFA4), duneBack: Color(hex: 0x1C1730), duneFront: Color(hex: 0x0D0F1E), isNightSky: true
    )
    public static let sunrise = CelestialSkyPalette(
        zenith: Color(hex: 0x0F313E), middle: Color(hex: 0x7D5540), horizon: Color(hex: 0xE5B16A),
        accent: Color(hex: 0xF7D794), duneBack: Color(hex: 0x332325), duneFront: Color(hex: 0x14131D), isNightSky: false
    )
    public static let dhuhr = CelestialSkyPalette(
        zenith: Color(hex: 0x133868), middle: Color(hex: 0x2B6DA1), horizon: Color(hex: 0xB3C7D1),
        accent: Color(hex: 0xF5DFB2), duneBack: Color(hex: 0x18314F), duneFront: Color(hex: 0x0C182B), isNightSky: false
    )
    public static let asr = CelestialSkyPalette(
        zenith: Color(hex: 0x1E273B), middle: Color(hex: 0x8C4C30), horizon: Color(hex: 0xD69853),
        accent: Color(hex: 0xF2CB8D), duneBack: Color(hex: 0x2E1E24), duneFront: Color(hex: 0x12131F), isNightSky: false
    )
    public static let maghrib = CelestialSkyPalette(
        zenith: Color(hex: 0x180D24), middle: Color(hex: 0x68223C), horizon: Color(hex: 0xC85D4E),
        accent: Color(hex: 0xF5B79A), duneBack: Color(hex: 0x241022), duneFront: Color(hex: 0x0E0B18), isNightSky: true
    )
    public static let isha = CelestialSkyPalette(
        zenith: Color(hex: 0x060811), middle: Color(hex: 0x111933), horizon: Color(hex: 0x21294A),
        accent: MeeqatColors.champagneGold, duneBack: Color(hex: 0x0D1326), duneFront: Color(hex: 0x070912), isNightSky: true
    )
}

public enum MeeqatFonts {
    private static var registered = false

    public static func registerBundledFonts() {
        guard !registered else { return }
        registered = true
        for url in MeeqatResources.fontURLs() {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    public static func displaySerif(_ size: CGFloat = 36) -> Font {
        Font.custom("CormorantGaramond-Bold", size: size)
    }

    public static func headlineSerif(_ size: CGFloat = 24) -> Font {
        Font.custom("CormorantGaramond-SemiBold", size: size)
    }

    public static func arabicCalligraphy(_ size: CGFloat = 24) -> Font {
        Font.custom("Amiri-Bold", size: size)
    }

    public static func tabularHero(_ size: CGFloat = 34) -> Font {
        Font.custom("PlusJakartaSans-Bold", size: size).monospacedDigit()
    }

    public static func tabularTime(_ size: CGFloat = 16) -> Font {
        Font.custom("PlusJakartaSans-SemiBold", size: size).monospacedDigit()
    }

    public static func titleMedium(_ size: CGFloat = 15) -> Font {
        Font.custom("PlusJakartaSans-SemiBold", size: size)
    }

    public static func bodyMedium(_ size: CGFloat = 13.5) -> Font {
        Font.custom("PlusJakartaSans-Regular", size: size)
    }

    public static func labelLarge(_ size: CGFloat = 13) -> Font {
        Font.custom("PlusJakartaSans-SemiBold", size: size)
    }

    public static func labelMedium(_ size: CGFloat = 12) -> Font {
        Font.custom("PlusJakartaSans-Medium", size: size)
    }

    public static func labelSmall(_ size: CGFloat = 11) -> Font {
        Font.custom("PlusJakartaSans-Medium", size: size)
    }
}

public enum SceneImageCache {
    private static var cache: [String: NSImage] = [:]

    @MainActor
    public static func image(theme: TodayTheme, prayer: PrayerType) -> NSImage? {
        let key = "\(theme.rawValue)_\(prayer.rawValue)"
        if let existing = cache[key] { return existing }
        guard let url = MeeqatResources.sceneURL(theme: theme, prayer: prayer),
              let cg = WallpaperRenderer.loadCGImage(from: url)
        else { return nil }
        let ns = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        cache[key] = ns
        return ns
    }

    public static func sceneInk(theme: TodayTheme, prayer: PrayerType) -> Color {
        if theme.isBrightSky(for: prayer) {
            return prayer == .dhuhr ? Color(hex: 0x062935) : Color(hex: 0x391D19)
        }
        return MeeqatColors.ivoryText
    }
}

// MARK: - Native macOS Vibrancy & Window Chrome

public struct VisualEffectBackdrop: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode
    public var state: NSVisualEffectView.State

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .withinWindow,
        state: NSVisualEffectView.State = .active
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    public func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
    }
}

/// Configures the hosting macOS window for full-bleed transparent titlebar chrome.
public struct MacWindowConfigurator: NSViewRepresentable {
    public init() {}

    public func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true
            window.backgroundColor = NSColor(red: 0.027, green: 0.039, blue: 0.071, alpha: 1.0)
        }
        return view
    }

    public func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Adaptive Surface Modifiers

private struct MeeqatGlassModeKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

public extension EnvironmentValues {
    var meeqatGlassBackdrop: Bool {
        get { self[MeeqatGlassModeKey.self] }
        set { self[MeeqatGlassModeKey.self] = newValue }
    }
}

public struct MeeqatCardModifier: ViewModifier {
    @Environment(\.meeqatGlassBackdrop) private var glassBackdrop
    var elevated: Bool = false
    var highlighted: Bool = false
    var radius: CGFloat = 16

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                if glassBackdrop {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(Color(hex: 0x090D1A, opacity: elevated ? 0.62 : 0.48))
                    }
                } else {
                    shape.fill(elevated ? MeeqatColors.obsidianElevated : MeeqatColors.obsidianSurface)
                }
            }
            .overlay(
                shape.strokeBorder(
                    highlighted
                        ? MeeqatColors.champagneGold.opacity(0.55)
                        : (glassBackdrop ? Color.white.opacity(0.12) : MeeqatColors.subtleBorder),
                    lineWidth: highlighted ? 1.2 : 0.85
                )
            )
    }
}

public struct MeeqatGlassModifier: ViewModifier {
    var opacity: Double = 0.50
    var highlighted: Bool = false
    var radius: CGFloat = 18

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(Color(hex: 0x080C18, opacity: opacity))
                }
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: highlighted
                            ? [MeeqatColors.champagneGold.opacity(0.65), MeeqatColors.champagneGold.opacity(0.22)]
                            : [Color.white.opacity(0.20), Color.white.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: highlighted ? 1.2 : 0.9
                )
            )
    }
}

public struct MeeqatHoverRowModifier: ViewModifier {
    var selected: Bool
    var radius: CGFloat
    @State private var hovered = false

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        selected
                            ? MeeqatColors.champagneGold.opacity(0.14)
                            : (hovered ? Color.white.opacity(0.05) : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(selected ? MeeqatColors.champagneGold.opacity(0.32) : Color.clear, lineWidth: 0.9)
            )
            .onHover { hovered = $0 }
    }
}

public extension View {
    func meeqatCard(elevated: Bool = false, highlighted: Bool = false, radius: CGFloat = 16) -> some View {
        modifier(MeeqatCardModifier(elevated: elevated, highlighted: highlighted, radius: radius))
    }

    func meeqatGlass(opacity: Double = 0.50, highlighted: Bool = false, radius: CGFloat = 18) -> some View {
        modifier(MeeqatGlassModifier(opacity: opacity, highlighted: highlighted, radius: radius))
    }

    func meeqatHoverRow(selected: Bool = false, radius: CGFloat = 10) -> some View {
        modifier(MeeqatHoverRowModifier(selected: selected, radius: radius))
    }
}

private struct HoverReactiveWrapper<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @State private var isHovered = false

    var body: some View {
        content(isHovered)
            .onHover { isHovered = $0 }
    }
}

public struct MeeqatPrimaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        HoverReactiveWrapper { hovered in
            let radius: CGFloat = compact ? 8 : 10
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            configuration.label
                .font(compact ? MeeqatFonts.labelMedium(12) : MeeqatFonts.labelLarge(13))
                .foregroundStyle(Color(hex: 0x0B0E17))
                .padding(.horizontal, compact ? 12 : 16)
                .padding(.vertical, compact ? 6 : 8.5)
                .background(
                    shape.fill(
                        LinearGradient(
                            colors: configuration.isPressed
                                ? [Color(hex: 0xD8BE87), Color(hex: 0xC4A366)]
                                : (hovered
                                    ? [Color(hex: 0xF5E7C6), Color(hex: 0xE2C890)]
                                    : [Color(hex: 0xEDE0BE), Color(hex: 0xD7BC82)]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                )
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.48), Color.black.opacity(0.18)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.75
                    )
                )
                .shadow(color: Color.black.opacity(configuration.isPressed ? 0.12 : 0.28), radius: 5, y: 2)
                .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
                .animation(.easeOut(duration: 0.12), value: hovered)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
        }
    }
}

public struct MeeqatSecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false
    var accent: Bool = false

    public init(compact: Bool = false, accent: Bool = false) {
        self.compact = compact
        self.accent = accent
    }

    public func makeBody(configuration: Configuration) -> some View {
        HoverReactiveWrapper { hovered in
            let radius: CGFloat = compact ? 8 : 10
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            configuration.label
                .font(compact ? MeeqatFonts.labelMedium(12) : MeeqatFonts.labelMedium(12.5))
                .foregroundStyle(accent ? MeeqatColors.champagneGold : MeeqatColors.ivoryText.opacity(0.92))
                .padding(.horizontal, compact ? 11 : 13)
                .padding(.vertical, compact ? 5.5 : 7.5)
                .background(
                    shape.fill(
                        accent
                            ? MeeqatColors.champagneGold.opacity(configuration.isPressed ? 0.24 : (hovered ? 0.18 : 0.12))
                            : Color.white.opacity(configuration.isPressed ? 0.16 : (hovered ? 0.12 : 0.075))
                    )
                )
                .overlay(
                    shape.strokeBorder(
                        accent
                            ? MeeqatColors.champagneGold.opacity(hovered ? 0.48 : 0.34)
                            : Color.white.opacity(hovered ? 0.22 : 0.13),
                        lineWidth: 0.8
                    )
                )
                .animation(.easeOut(duration: 0.12), value: hovered)
        }
    }
}

// MARK: - Shared Layout Switcher Control

public struct DesktopLayoutMenuButton: View {
    @EnvironmentObject var store: MeeqatStore
    var compact: Bool = true

    public init(compact: Bool = true) {
        self.compact = compact
    }

    public var body: some View {
        Menu {
            ForEach(DesktopLayoutStyle.allCases) { style in
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        store.updateSettings { $0.desktopLayoutStyle = style }
                        if style != .minimalSanctuary {
                            store.zenModeEnabled = false
                        }
                    }
                } label: {
                    HStack {
                        Label(style.displayName, systemImage: style.systemImage)
                        if store.settings.desktopLayoutStyle == style {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
            Divider()
            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    if store.settings.desktopLayoutStyle != .minimalSanctuary {
                        store.updateSettings { $0.desktopLayoutStyle = .minimalSanctuary }
                        store.selectedTab = .today
                        store.zenModeEnabled = true
                    } else {
                        store.zenModeEnabled.toggle()
                    }
                }
            } label: {
                Label(
                    store.zenModeEnabled ? "Exit Zen Mode" : "Zen Mode",
                    systemImage: store.zenModeEnabled ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
                )
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: store.settings.desktopLayoutStyle.systemImage)
                    .font(.system(size: 12, weight: .semibold))
                if !compact {
                    Text(store.settings.desktopLayoutStyle.shortName)
                        .font(MeeqatFonts.labelSmall(11.5))
                }
            }
            .foregroundStyle(MeeqatColors.ivoryText.opacity(0.9))
            .padding(.horizontal, compact ? 9 : 11)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.white.opacity(0.08)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Switch macOS Layout (Living Canvas · Editorial Split · Minimal Sanctuary)")
    }
}
