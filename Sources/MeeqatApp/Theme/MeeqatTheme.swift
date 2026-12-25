import AppKit
import CoreText
import MeeqatCore
import SwiftUI

public enum MeeqatColors {
    public static let obsidianDeep = Color(hex: 0x070912)
    public static let obsidianCard = Color(hex: 0x101526)
    public static let obsidianElevated = Color(hex: 0x171E34)
    public static let champagneGold = Color(hex: 0xDFC086)
    public static let warmBrass = Color(hex: 0xC59B57)
    public static let ivoryText = Color(hex: 0xF6F1E7)
    public static let mutedIvory = Color(hex: 0xF6F1E7, opacity: 0.72)
    public static let subtleBorder = Color(hex: 0xDFC086, opacity: 0.16)
    public static let glassSurface = Color(hex: 0x0E1426, opacity: 0.72)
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

public struct MeeqatCardModifier: ViewModifier {
    var elevated: Bool = false
    var highlighted: Bool = false
    var radius: CGFloat = 18

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(elevated ? MeeqatColors.obsidianElevated : MeeqatColors.obsidianCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        highlighted ? MeeqatColors.champagneGold.opacity(0.6) : MeeqatColors.subtleBorder,
                        lineWidth: highlighted ? 1.3 : 1.0
                    )
            )
    }
}

public extension View {
    func meeqatCard(elevated: Bool = false, highlighted: Bool = false, radius: CGFloat = 18) -> some View {
        modifier(MeeqatCardModifier(elevated: elevated, highlighted: highlighted, radius: radius))
    }
}
