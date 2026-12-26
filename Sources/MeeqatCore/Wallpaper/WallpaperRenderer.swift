import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO

public enum WallpaperBackground: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case night = "NIGHT"
    case lake = "LAKE"
    case arches = "ARCHES"
    case photo = "PHOTO"
    case skies = "SKIES"

    public var id: String { rawValue }

    public var labelKey: String {
        switch self {
        case .night: return "wall_night"
        case .lake: return "theme_lakeside"
        case .arches: return "theme_architecture"
        case .photo: return "wall_photo"
        case .skies: return "wall_skies"
        }
    }

    public func sceneTheme() -> TodayTheme? {
        switch self {
        case .lake: return .lakeside
        case .arches: return .architecture
        default: return nil
        }
    }
}

public struct WallpaperStyle: Hashable, Codable, Sendable {
    public var background: WallpaperBackground
    public var x: Float
    public var y: Float
    public var crop: Int
    public var size: Int
    public var serif: Bool
    public var gold: Bool
    public var photoRevision: Int
    public var inset: Float
    public var fitPhoto: Bool
    public var skies: [NightSky]
    public var firstSlot: Int64
    public var customPhotoPath: String?
    public var showText: Bool

    public init(
        background: WallpaperBackground = .night,
        x: Float = 0.03,
        y: Float = 0.34,
        crop: Int = 50,
        size: Int = 19,
        serif: Bool = false,
        gold: Bool = false,
        photoRevision: Int = 0,
        inset: Float = 0.05,
        fitPhoto: Bool = true,
        skies: [NightSky] = [],
        firstSlot: Int64 = 0,
        customPhotoPath: String? = nil,
        showText: Bool = true
    ) {
        self.background = background
        self.x = min(max(0, x), 1)
        self.y = min(max(0, y), 1)
        self.crop = min(max(0, crop), 100)
        self.size = min(max(14, size), 30)
        self.serif = serif
        self.gold = gold
        self.photoRevision = photoRevision
        self.inset = inset
        self.fitPhoto = fitPhoto
        self.skies = skies
        self.firstSlot = firstSlot
        self.customPhotoPath = customPhotoPath
        self.showText = showText
    }

    private enum CodingKeys: String, CodingKey {
        case background, x, y, crop, size, serif, gold, photoRevision, inset, fitPhoto, skies, firstSlot, customPhotoPath, showText
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = WallpaperStyle()
        self.init(
            background: try c.decodeIfPresent(WallpaperBackground.self, forKey: .background) ?? d.background,
            x: try c.decodeIfPresent(Float.self, forKey: .x) ?? d.x,
            y: try c.decodeIfPresent(Float.self, forKey: .y) ?? d.y,
            crop: try c.decodeIfPresent(Int.self, forKey: .crop) ?? d.crop,
            size: try c.decodeIfPresent(Int.self, forKey: .size) ?? d.size,
            serif: try c.decodeIfPresent(Bool.self, forKey: .serif) ?? d.serif,
            gold: try c.decodeIfPresent(Bool.self, forKey: .gold) ?? d.gold,
            photoRevision: try c.decodeIfPresent(Int.self, forKey: .photoRevision) ?? d.photoRevision,
            inset: try c.decodeIfPresent(Float.self, forKey: .inset) ?? d.inset,
            fitPhoto: try c.decodeIfPresent(Bool.self, forKey: .fitPhoto) ?? d.fitPhoto,
            skies: try c.decodeIfPresent([NightSky].self, forKey: .skies) ?? d.skies,
            firstSlot: try c.decodeIfPresent(Int64.self, forKey: .firstSlot) ?? d.firstSlot,
            customPhotoPath: try c.decodeIfPresent(String.self, forKey: .customPhotoPath) ?? d.customPhotoPath,
            showText: try c.decodeIfPresent(Bool.self, forKey: .showText) ?? true
        )
    }

    public func sky(at slot: Int64) -> NightSky? {
        guard background == .skies, !skies.isEmpty else { return nil }
        let count = Int64(skies.count)
        let mod = ((slot - firstSlot) % count + count) % count
        return skies[Int(mod)]
    }

    public func shuffledSkies(at slot: Int64) -> WallpaperStyle {
        var rng = SystemRandomNumberGenerator()
        return shuffledSkies(at: slot, using: &rng)
    }

    public func shuffledSkies<G: RandomNumberGenerator>(at slot: Int64, using generator: inout G) -> WallpaperStyle {
        guard background == .skies, skies.count >= 2 else { return self }
        let current = sky(at: slot)
        var next = skies.shuffled(using: &generator)
        if next.first == current {
            let swapIdx = Int.random(in: 1..<next.count, using: &generator)
            next.swapAt(0, swapIdx)
        }
        if next == skies && next.count >= 3 {
            next.swapAt(1, 2)
        }
        var copy = self
        copy.skies = next
        copy.firstSlot = slot
        return copy
    }
}

public struct WallpaperLabel: Hashable, Sendable {
    public let prayer: PrayerType
    public let text: String

    public init(prayer: PrayerType, text: String) {
        self.prayer = prayer
        self.text = text
    }
}

public struct WallpaperCountdown: Sendable {
    public let prayer: PrayerType
    public let minutes: Int64
    public let refreshAt: Date
    private let customName: String?

    public init(schedule: PrayerSchedule) {
        let upcoming = schedule.upcoming
        self.prayer = upcoming
        let start = schedule.starts[upcoming]!
        let remainingMs = max(Int64(1), Int64((start.timeIntervalSince(schedule.now) * 1000.0).rounded()))
        let mins = (remainingMs + 59_999) / 60_000
        self.minutes = mins
        let nextTick = start.addingTimeInterval(-Double((mins - 1) * 60))
        let candidates = [schedule.refreshAt, schedule.sceneRefreshAt ?? schedule.refreshAt, nextTick]
        self.refreshAt = candidates.min() ?? schedule.refreshAt
        self.customName = schedule.settings.customNameOrNull(upcoming)
    }

    public static func nextRefreshDate(schedule: PrayerSchedule, showText: Bool) -> Date {
        if showText {
            return WallpaperCountdown(schedule: schedule).refreshAt
        }
        return min(schedule.refreshAt, schedule.sceneRefreshAt ?? schedule.refreshAt)
    }

    public func label(language: String? = nil) -> WallpaperLabel {
        let locale = MeeqatLocalizer.shared.locale(for: language)
        let formatter = DateComponentsFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.calendar?.locale = locale
        formatter.unitsStyle = .full
        formatter.allowedUnits = [.hour, .minute]
        var comps = DateComponents()
        if minutes >= 60 { comps.hour = Int(minutes / 60) }
        if minutes % 60 != 0 { comps.minute = Int(minutes % 60) }
        let duration = formatter.string(from: comps) ?? "\(minutes) min"
        let name = customName ?? MeeqatLocalizer.shared.string(prayer.labelKey, language: language)
        let text = MeeqatLocalizer.shared.format("prayer_countdown", language: language, name, duration)
        return WallpaperLabel(prayer: prayer, text: text)
    }
}

public struct LabelPlacement: Hashable, Sendable {
    public let width: CGFloat
    public let height: CGFloat
    public let lineWidth: CGFloat
    public let lineHeight: CGFloat

    public init(width: CGFloat, height: CGFloat, lineWidth: CGFloat, lineHeight: CGFloat) {
        self.width = width
        self.height = height
        self.lineWidth = lineWidth
        self.lineHeight = lineHeight
    }

    private var padding: CGFloat { min(width, height) * 0.005 }
    private var minY: CGFloat { min(lineHeight / 2 + padding, height / 2) }

    public func bounds(for style: WallpaperStyle) -> CGRect {
        let margin = CGFloat(style.inset) * width
        let rawLeft = margin + (width - 2 * margin - lineWidth) * CGFloat(style.x)
        let maxLeft = max(padding, width - lineWidth - padding)
        let left = min(max(padding, rawLeft), maxLeft)
        let centerY = min(max(minY, height * CGFloat(style.y)), height - minY)
        let top = centerY - lineHeight / 2
        return CGRect(x: left, y: top, width: lineWidth, height: lineHeight)
    }

    public func place(style: WallpaperStyle, centerX: CGFloat, centerY: CGFloat) -> WallpaperStyle {
        let edge: Float
        if centerX < width / 2 - 0.01 { edge = 0 }
        else if centerX > width / 2 + 0.01 { edge = 1 }
        else { edge = 0.5 }

        let margin = min(centerX, width - centerX) - lineWidth / 2
        var copy = style
        copy.x = edge
        copy.y = Float(min(max(minY, centerY), height - minY) / height)
        copy.inset = Float(max(padding, margin) / width)
        return copy
    }

    public func move(style: WallpaperStyle, dx: CGFloat, dy: CGFloat) -> WallpaperStyle {
        let current = bounds(for: style)
        let moved = place(style: style, centerX: current.midX + dx, centerY: current.midY + dy)
        if dx == 0 {
            var copy = style
            copy.y = moved.y
            return copy
        }
        return moved
    }
}

public enum WallpaperGeometry {
    public static func fitRect(width w: CGFloat, height h: CGFloat, imageWidth iw: CGFloat, imageHeight ih: CGFloat) -> CGRect {
        let scale = min(w / iw, h / ih)
        let x = max(0, (w - iw * scale) / 2)
        let y = max(0, (h - ih * scale) / 2)
        return CGRect(x: x, y: y, width: w - 2 * x, height: h - 2 * y)
    }

    public static func cropRect(width w: CGFloat, height h: CGFloat, imageWidth iw: CGFloat, imageHeight ih: CGFloat, crop: Int) -> CGRect {
        let scale = max(w / iw, h / ih)
        let rw = iw * scale
        let rh = ih * scale
        let x = (w - rw) * CGFloat(crop) / 100.0
        let y = (h - rh) * CGFloat(crop) / 100.0
        return CGRect(x: x, y: y, width: rw, height: rh)
    }
}

/// CoreGraphics renderer for Desktop Wallpaper & previews (exact match to Android WallpaperRenderer).
public enum WallpaperRenderer {
    public static func loadCGImage(from url: URL) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    public static func loadWallpaperImage(
        style: WallpaperStyle,
        period: PrayerType,
        sky: NightSky?,
        nightSkyStore: NightSkyStore? = nil
    ) -> CGImage? {
        switch style.background {
        case .night:
            return nil
        case .lake:
            return MeeqatResources.sceneURL(theme: .lakeside, prayer: period).flatMap(loadCGImage)
        case .arches:
            return MeeqatResources.sceneURL(theme: .architecture, prayer: period).flatMap(loadCGImage)
        case .photo:
            guard let path = style.customPhotoPath else { return nil }
            return loadCGImage(from: URL(fileURLWithPath: path))
        case .skies:
            guard let sky, let store = nightSkyStore else { return nil }
            return store.loadCGImage(sky: sky)
        }
    }

    public static func render(
        style: WallpaperStyle,
        image: CGImage?,
        label: WallpaperLabel?,
        width: Int,
        height: Int
    ) -> (image: CGImage, labelBounds: CGRect)? {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        // Flip to top-left origin so all layout coordinates match Android/SwiftUI top-down geometry!
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)

        let w = CGFloat(width)
        let h = CGFloat(height)
        drawBackground(in: ctx, style: style, image: image, w: w, h: h)

        var labelBounds = CGRect.zero
        if style.showText, let label {
            labelBounds = drawLabel(in: ctx, style: style, label: label, w: w, h: h)
        }

        guard let out = ctx.makeImage() else { return nil }
        return (out, labelBounds)
    }

    public static func drawBackground(in ctx: CGContext, style: WallpaperStyle, image: CGImage?, w: CGFloat, h: CGFloat) {
        guard let image else {
            drawProceduralNight(in: ctx, w: w, h: h)
            return
        }
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        let fit = style.background == .photo && style.fitPhoto
        let rect = fit
            ? WallpaperGeometry.fitRect(width: w, height: h, imageWidth: CGFloat(image.width), imageHeight: CGFloat(image.height))
            : WallpaperGeometry.cropRect(width: w, height: h, imageWidth: CGFloat(image.width), imageHeight: CGFloat(image.height), crop: style.crop)

        if fit && (rect.minY > 0.5 || rect.minX > 0.5) {
            let tall = rect.minY > rect.minX
            let startColor = sampleEdgeColor(image: image, tall: tall, far: false)
            let endColor = sampleEdgeColor(image: image, tall: tall, far: true)
            let colors = [startColor, endColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.drawLinearGradient(
                    gradient,
                    start: .zero,
                    end: CGPoint(x: tall ? 0 : w, y: tall ? h : 0),
                    options: []
                )
            }
        }

        // Draw CGImage upright inside flipped context
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
        ctx.restoreGState()

        if style.background != .photo {
            ctx.setFillColor(CGColor(red: 0, green: 9.0/255.0, blue: 24.0/255.0, alpha: 0.25))
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        }
    }

    private static func sampleEdgeColor(image: CGImage, tall: Bool, far: Bool) -> CGColor {
        let w = min(image.width, 64)
        let h = min(image.height, 64)
        guard w > 0, h > 0 else { return CGColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 1) }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return CGColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 1) }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        var r = 0, g = 0, b = 0
        let samples = 16
        for i in 0..<samples {
            let x = tall ? (w * i / samples) : (far ? w - 1 : 0)
            let y = tall ? (far ? h - 1 : 0) : (h * i / samples)
            let idx = (y * w + x) * 4
            r += Int(pixels[idx])
            g += Int(pixels[idx + 1])
            b += Int(pixels[idx + 2])
        }
        return CGColor(red: CGFloat(r) / 32.0 / 255.0, green: CGFloat(g) / 32.0 / 255.0, blue: CGFloat(b) / 32.0 / 255.0, alpha: 1)
    }

    private static func drawProceduralNight(in ctx: CGContext, w: CGFloat, h: CGFloat) {
        let colors = [
            CGColor(red: 3/255, green: 7/255, blue: 23/255, alpha: 1),
            CGColor(red: 18/255, green: 40/255, blue: 74/255, alpha: 1),
            CGColor(red: 69/255, green: 101/255, blue: 132/255, alpha: 1),
            CGColor(red: 226/255, green: 165/255, blue: 118/255, alpha: 1),
        ] as CFArray
        let locations: [CGFloat] = [0.0, 0.57, 0.77, 0.90]
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
            ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: h), options: [.drawsAfterEndLocation])
        }

        // Deterministic PRNG for 135 stars
        var seed: UInt64 = 379
        func nextFloat() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((seed >> 33) & 0x7FFFFFFF) / CGFloat(0x7FFFFFFF)
        }
        let unit = min(w, h) / 390.0
        for _ in 0..<135 {
            let alpha = (45.0 + nextFloat() * 140.0) / 255.0
            let sx = w * nextFloat()
            let sy = h * 0.78 * nextFloat()
            let sr = unit * (0.3 + nextFloat() * 0.6)
            ctx.setFillColor(CGColor(red: 240/255, green: 238/255, blue: 224/255, alpha: alpha))
            ctx.fillEllipse(in: CGRect(x: sx - sr, y: sy - sr, width: sr * 2, height: sr * 2))
        }

        // Crescent moon
        let cx = w * 0.79
        let cy = h * 0.18
        let r1 = 19 * unit
        let r2 = 18 * unit
        ctx.saveGState()
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.setFillColor(CGColor(red: 1.0, green: 232/255, blue: 186/255, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: cx - r1, y: cy - r1, width: r1 * 2, height: r1 * 2))
        ctx.setBlendMode(.clear)
        ctx.fillEllipse(in: CGRect(x: cx + 7 * unit - r2, y: cy - 6 * unit - r2, width: r2 * 2, height: r2 * 2))
        ctx.endTransparencyLayer()
        ctx.restoreGState()

        // Three dune silhouettes
        let duneColors: [(CGFloat, CGFloat, CGFloat)] = [
            (47/255, 63/255, 89/255),
            (22/255, 36/255, 60/255),
            (8/255, 15/255, 32/255),
        ]
        for (idx, rgb) in duneColors.enumerated() {
            let y = h * (0.84 + CGFloat(idx) * 0.04)
            let rise = (idx == 1 ? -1.0 : 1.0) * h * 0.08
            ctx.setFillColor(CGColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1))
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: y - rise))
            path.addCurve(
                to: CGPoint(x: w, y: y - 0.4 * rise),
                control1: CGPoint(x: 0.38 * w, y: y - rise * 0.72),
                control2: CGPoint(x: 0.55 * w, y: y + rise)
            )
            path.addLine(to: CGPoint(x: w, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()
            ctx.addPath(path)
            ctx.fillPath()
        }
    }

    public static func measureLabel(style: WallpaperStyle, label: WallpaperLabel, w: CGFloat, h: CGFloat) -> (placement: LabelPlacement, font: CTFont, symbolSize: CGFloat, textOffset: CGFloat, line: CTLine) {
        let unit = min(w, h) / 390.0
        let fontName: CFString = (style.serif ? "Georgia" : "HelveticaNeue-Medium") as CFString
        var fontSize = CGFloat(style.size) * unit
        let text = label.text.replacingOccurrences(of: "\n", with: " ")
        let maxWidth = w * 0.90
        let symbolEm: CGFloat = 1.08
        let gapEm: CGFloat = 0.32
        let textColor = style.gold
            ? CGColor(red: 1.0, green: 220/255, blue: 151/255, alpha: 1)
            : CGColor(red: 1, green: 1, blue: 1, alpha: 1)

        func buildLine(size: CGFloat) -> (CTFont, CTLine, CGFloat, CGFloat) {
            let font = CTFontCreateWithName(fontName, size, nil)
            let attrs: [CFString: Any] = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: textColor]
            let attr = CFAttributedStringCreate(kCFAllocatorDefault, text as CFString, attrs as CFDictionary)!
            let line = CTLineCreateWithAttributedString(attr)
            var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
            let tw = CGFloat(CTLineGetTypographicBounds(line, &asc, &desc, &lead))
            return (font, line, tw, asc + desc)
        }

        var (font, line, tw, th) = buildLine(size: fontSize)
        let desired = tw + fontSize * (symbolEm + gapEm)
        if desired > maxWidth && desired > 0 {
            fontSize = max(13 * unit, fontSize * maxWidth / desired)
            (font, line, tw, th) = buildLine(size: fontSize)
        }
        let symbolSize = fontSize * symbolEm
        let textOffset = symbolSize + fontSize * gapEm
        let clampedTextW = min(ceil(tw), max(1, maxWidth - textOffset))
        let lineWidth = textOffset + clampedTextW
        let lineHeight = max(th, symbolSize)
        let placement = LabelPlacement(width: w, height: h, lineWidth: lineWidth, lineHeight: lineHeight)
        return (placement, font, symbolSize, textOffset, line)
    }

    public static func drawLabel(in ctx: CGContext, style: WallpaperStyle, label: WallpaperLabel, w: CGFloat, h: CGFloat) -> CGRect {
        let unit = min(w, h) / 390.0
        let measured = measureLabel(style: style, label: label, w: w, h: h)
        let bounds = measured.placement.bounds(for: style)
        let color = style.gold
            ? CGColor(red: 1.0, green: 220/255, blue: 151/255, alpha: 1)
            : CGColor(red: 1, green: 1, blue: 1, alpha: 1)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -unit), blur: 3 * unit, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.9))

        // Draw prayer symbol on left
        ctx.saveGState()
        ctx.translateBy(x: bounds.minX, y: bounds.midY - measured.symbolSize / 2)
        drawPrayerSymbol(in: ctx, prayer: label.prayer, size: measured.symbolSize, color: color)
        ctx.restoreGState()

        // Draw text (flip Y back locally for CoreText)
        var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
        _ = CTLineGetTypographicBounds(measured.line, &asc, &desc, &lead)
        ctx.saveGState()
        ctx.translateBy(x: bounds.minX + measured.textOffset, y: bounds.midY + (asc - desc) / 2)
        ctx.scaleBy(x: 1, y: -1)
        ctx.textMatrix = .identity
        ctx.textPosition = .zero
        CTLineDraw(measured.line, ctx)
        ctx.restoreGState()

        ctx.restoreGState()
        return bounds
    }

    /// Vector prayer symbols on a 24x24 grid (Fajr/Sunrise dawn, Dhuhr sun, Asr cloud+sun, Maghrib sunset, Isha/Qiyam crescent+star).
    public static func drawPrayerSymbol(in ctx: CGContext, prayer: PrayerType, size: CGFloat, color: CGColor) {
        ctx.saveGState()
        ctx.scaleBy(x: size / 24.0, y: size / 24.0)
        ctx.setStrokeColor(color)
        ctx.setFillColor(color)
        ctx.setLineWidth(2.1)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        switch prayer {
        case .fajr, .sunrise:
            ctx.move(to: CGPoint(x: 2, y: 17)); ctx.addLine(to: CGPoint(x: 22, y: 17))
            ctx.move(to: CGPoint(x: 6, y: 21)); ctx.addLine(to: CGPoint(x: 18, y: 21))
            ctx.addArc(center: CGPoint(x: 12, y: 17), radius: 6, startAngle: .pi, endAngle: 0, clockwise: false)
            ctx.move(to: CGPoint(x: 12, y: 7)); ctx.addLine(to: CGPoint(x: 12, y: 3))
            ctx.move(to: CGPoint(x: 8.8, y: 6.2)); ctx.addLine(to: CGPoint(x: 12, y: 3)); ctx.addLine(to: CGPoint(x: 15.2, y: 6.2))
            ctx.move(to: CGPoint(x: 3, y: 9)); ctx.addLine(to: CGPoint(x: 5, y: 11))
            ctx.move(to: CGPoint(x: 21, y: 9)); ctx.addLine(to: CGPoint(x: 19, y: 11))
            ctx.strokePath()

        case .dhuhr:
            ctx.strokeEllipse(in: CGRect(x: 7, y: 7, width: 10, height: 10))
            let rays: [(CGPoint, CGPoint)] = [
                (CGPoint(x: 12, y: 2), CGPoint(x: 12, y: 4)),
                (CGPoint(x: 12, y: 20), CGPoint(x: 12, y: 22)),
                (CGPoint(x: 2, y: 12), CGPoint(x: 4, y: 12)),
                (CGPoint(x: 20, y: 12), CGPoint(x: 22, y: 12)),
                (CGPoint(x: 5, y: 5), CGPoint(x: 6.5, y: 6.5)),
                (CGPoint(x: 17.5, y: 17.5), CGPoint(x: 19, y: 19)),
                (CGPoint(x: 5, y: 19), CGPoint(x: 6.5, y: 17.5)),
                (CGPoint(x: 17.5, y: 6.5), CGPoint(x: 19, y: 5)),
            ]
            for (a, b) in rays {
                ctx.move(to: a); ctx.addLine(to: b)
            }
            ctx.strokePath()

        case .asr:
            ctx.addArc(center: CGPoint(x: 16, y: 10), radius: 3.8, startAngle: -.pi * 0.85, endAngle: .pi * 0.25, clockwise: false)
            ctx.move(to: CGPoint(x: 16, y: 2)); ctx.addLine(to: CGPoint(x: 16, y: 4))
            ctx.move(to: CGPoint(x: 9, y: 4)); ctx.addLine(to: CGPoint(x: 10.5, y: 5.5))
            ctx.move(to: CGPoint(x: 21, y: 5.5)); ctx.addLine(to: CGPoint(x: 22, y: 4))
            ctx.strokePath()
            let cloud = CGMutablePath()
            cloud.move(to: CGPoint(x: 6, y: 20))
            cloud.addArc(center: CGPoint(x: 6, y: 16), radius: 4, startAngle: .pi / 2, endAngle: .pi * 1.45, clockwise: false)
            cloud.addArc(center: CGPoint(x: 11.2, y: 13.5), radius: 5.2, startAngle: .pi * 1.1, endAngle: 0, clockwise: false)
            cloud.addArc(center: CGPoint(x: 18, y: 16.5), radius: 3.5, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
            cloud.closeSubpath()
            ctx.addPath(cloud)
            ctx.strokePath()

        case .maghrib:
            ctx.move(to: CGPoint(x: 2, y: 13)); ctx.addLine(to: CGPoint(x: 22, y: 13))
            ctx.addArc(center: CGPoint(x: 12, y: 13), radius: 6, startAngle: .pi, endAngle: 0, clockwise: false)
            ctx.move(to: CGPoint(x: 12, y: 2)); ctx.addLine(to: CGPoint(x: 12, y: 3.5))
            ctx.move(to: CGPoint(x: 3, y: 5)); ctx.addLine(to: CGPoint(x: 4.8, y: 6.8))
            ctx.move(to: CGPoint(x: 21, y: 5)); ctx.addLine(to: CGPoint(x: 19.2, y: 6.8))
            ctx.move(to: CGPoint(x: 12, y: 16)); ctx.addLine(to: CGPoint(x: 12, y: 22))
            ctx.move(to: CGPoint(x: 8.5, y: 18.5)); ctx.addLine(to: CGPoint(x: 12, y: 22)); ctx.addLine(to: CGPoint(x: 15.5, y: 18.5))
            ctx.strokePath()

        case .isha, .qiyam:
            let crescent = CGMutablePath()
            crescent.addArc(center: CGPoint(x: 12, y: 12.5), radius: 8.5, startAngle: 0.35, endAngle: -.pi * 0.65, clockwise: false)
            crescent.addArc(center: CGPoint(x: 15.5, y: 9.0), radius: 7.2, startAngle: .pi * 0.92, endAngle: 0.28, clockwise: true)
            crescent.closeSubpath()
            ctx.addPath(crescent)
            ctx.strokePath()

            let star = CGMutablePath()
            star.move(to: CGPoint(x: 17, y: 1))
            star.addQuadCurve(to: CGPoint(x: 22, y: 6), control: CGPoint(x: 17.7, y: 5.3))
            star.addQuadCurve(to: CGPoint(x: 17, y: 11), control: CGPoint(x: 17.7, y: 6.7))
            star.addQuadCurve(to: CGPoint(x: 12, y: 6), control: CGPoint(x: 16.3, y: 6.7))
            star.addQuadCurve(to: CGPoint(x: 17, y: 1), control: CGPoint(x: 16.3, y: 5.3))
            star.closeSubpath()
            ctx.addPath(star)
            ctx.fillPath()
        }

        ctx.restoreGState()
    }

    public static func writePNG(_ image: CGImage, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
            throw NSError(domain: "MeeqatWallpaper", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG writer"])
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw NSError(domain: "MeeqatWallpaper", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to write PNG"])
        }
    }

    /// Computes the full native Retina pixel dimensions for a display (never below physical panel pixels).
    @MainActor
    public static func nativePixelSize(for screen: NSScreen?) -> (width: Int, height: Int) {
        guard let screen else { return (3456, 2234) }
        let scale = screen.backingScaleFactor
        var pixelW = Int((screen.frame.width * scale).rounded())
        var pixelH = Int((screen.frame.height * scale).rounded())
        if let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            let displayID = CGDirectDisplayID(num.uint32Value)
            if let mode = CGDisplayCopyDisplayMode(displayID) {
                pixelW = max(pixelW, mode.pixelWidth)
                pixelH = max(pixelH, mode.pixelHeight)
            }
        }
        return (max(1280, pixelW), max(800, pixelH))
    }

    /// Renders the wallpaper at native Retina pixel resolution for connected displays and applies it via NSWorkspace.
    @MainActor
    public static func applyToMacDesktop(
        style: WallpaperStyle,
        schedule: PrayerSchedule,
        language: String?,
        outputDirectory: URL,
        nightSkyStore: NightSkyStore
    ) throws -> URL {
        let screens = NSScreen.screens.isEmpty ? [NSScreen.main].compactMap { $0 } : NSScreen.screens
        let primaryScreen = NSScreen.main ?? screens.first
        let sky = style.sky(at: schedule.prayerSlot)
        let bgImage = loadWallpaperImage(style: style, period: schedule.scenePeriod, sky: sky, nightSkyStore: nightSkyStore)
        let label = style.showText ? WallpaperCountdown(schedule: schedule).label(language: language) : nil

        // Alternate filenames so macOS WindowServer immediately reloads the updated desktop image.
        let stamp = Int(Date().timeIntervalSince1970)
        // Clean up older rendered desktop snapshots
        if let files = try? FileManager.default.contentsOfDirectory(at: outputDirectory, includingPropertiesForKeys: nil) {
            for f in files where f.lastPathComponent.hasPrefix("meeqat-desktop-") {
                try? FileManager.default.removeItem(at: f)
            }
        }

        let desktopOptions: [NSWorkspace.DesktopImageOptionKey: Any] = [
            .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
            .allowClipping: true,
        ]

        if screens.isEmpty {
            let (pixelW, pixelH) = nativePixelSize(for: nil)
            guard let rendered = render(style: style, image: bgImage, label: label, width: pixelW, height: pixelH) else {
                throw NSError(domain: "MeeqatWallpaper", code: 3, userInfo: [NSLocalizedDescriptionKey: "Render failed"])
            }
            let outURL = outputDirectory.appendingPathComponent("meeqat-desktop-\(stamp).png")
            try writePNG(rendered.image, to: outURL)
            return outURL
        }

        var primaryURL: URL?
        for (idx, targetScreen) in screens.enumerated() {
            let (pixelW, pixelH) = nativePixelSize(for: targetScreen)
            guard let rendered = render(style: style, image: bgImage, label: label, width: pixelW, height: pixelH) else {
                throw NSError(domain: "MeeqatWallpaper", code: 3, userInfo: [NSLocalizedDescriptionKey: "Render failed"])
            }
            let suffix = screens.count == 1 ? "" : "-s\(idx)"
            let outURL = outputDirectory.appendingPathComponent("meeqat-desktop-\(stamp)\(suffix).png")
            try writePNG(rendered.image, to: outURL)
            try NSWorkspace.shared.setDesktopImageURL(outURL, for: targetScreen, options: desktopOptions)
            if targetScreen == primaryScreen || primaryURL == nil {
                primaryURL = outURL
            }
        }
        return primaryURL!
    }
}
