import MeeqatCore
import SwiftUI

struct LivingSkyHeroView: View {
    @EnvironmentObject var store: MeeqatStore
    let active: ActivePrayerSnapshot
    let activePrayerLabel: String
    let nextPrayerLabel: String
    let countdownText: String
    let hijriDateText: String
    let gregorianDateText: String
    let activeWindowAlarms: [ResolvedAlarmOccurrence]
    let onHijriPillClick: () -> Void
    let onAlarmBarClick: () -> Void

    private struct StarPoint {
        let nx: CGFloat
        let ny: CGFloat
        let radius: CGFloat
        let phase: Double
    }

    private static let stars: [StarPoint] = (0..<44).map { i in
        let seed = (UInt64(i) &* 2654435761) & 0xFFFFFF
        let nx = CGFloat(seed % 997) / 997.0
        let ny = (CGFloat((seed / 997) % 613) / 613.0) * 0.62
        let r = CGFloat(1.1 + Double((i * 7) % 10) * 0.17)
        return StarPoint(nx: nx, ny: ny, radius: r, phase: Double(i % 6) / 6.0)
    }

    var body: some View {
        let palette = CelestialSkyPalette.forPrayer(active.currentPrayer, dynamic: store.settings.dynamicSkyTheme)
        let moon = SunCalc.getMoonIllumination(at: store.now)
        let tz = store.settings.location.timeZone
        let spanSec = max(1.0, active.nextPrayerStart.timeIntervalSince(active.currentPrayerStart))

        ZStack {
            // Sky Canvas
            TimelineView(.animation(minimumInterval: 1.0 / 15.0)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let twinklePhase = (sin(t * 1.1) + 1.0) / 2.0

                Canvas { ctx, size in
                    let rect = CGRect(origin: .zero, size: size)
                    let skyGrad = Gradient(stops: [
                        .init(color: palette.zenith, location: 0.0),
                        .init(color: palette.middle, location: 0.55),
                        .init(color: palette.horizon, location: 1.0),
                    ])
                    ctx.fill(Path(rect), with: .linearGradient(skyGrad, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

                    // Girih filigree
                    drawGirih(in: ctx, size: size, color: palette.accent.opacity(0.055))

                    let orbCenter = CGPoint(
                        x: size.width * (0.80 - CGFloat(active.progress) * 0.12),
                        y: size.height * (0.24 + CGFloat(sin(active.progress * .pi)) * 0.06)
                    )

                    if palette.isNightSky {
                        for st in Self.stars {
                            let alpha = 0.25 + 0.65 * abs(sin((twinklePhase + st.phase) * .pi))
                            let pt = CGPoint(x: st.nx * size.width, y: st.ny * size.height)
                            let r = st.radius
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                                with: .color(MeeqatColors.ivoryText.opacity(alpha * 0.78))
                            )
                        }
                        drawLunarOrb(in: ctx, center: orbCenter, radius: 24, moon: moon, glow: palette.accent)
                    } else {
                        let sunGlow = Gradient(colors: [.white.opacity(0.65), palette.accent.opacity(0.28), .clear])
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: orbCenter.x - 68, y: orbCenter.y - 68, width: 136, height: 136)),
                            with: .radialGradient(sunGlow, center: orbCenter, startRadius: 0, endRadius: 68)
                        )
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: orbCenter.x - 14, y: orbCenter.y - 14, width: 28, height: 28)),
                            with: .color(MeeqatColors.ivoryText.opacity(0.92))
                        )
                    }

                    drawHorizon(in: ctx, size: size, duneBack: palette.duneBack, duneFront: palette.duneFront, accent: palette.accent)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                // Hijri Date Pill
                Button(action: onHijriPillClick) {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.accent)
                        Text("\(hijriDateText)  ·  \(gregorianDateText)")
                            .font(MeeqatFonts.labelSmall(11.5))
                            .foregroundStyle(MeeqatColors.ivoryText.opacity(0.92))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(MeeqatColors.obsidianDeep.opacity(0.45)))
                    .overlay(Capsule().strokeBorder(palette.accent.opacity(0.28), lineWidth: 1))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    Text(active.currentPrayer.arabicName)
                        .font(MeeqatFonts.arabicCalligraphy(24))
                        .foregroundStyle(palette.accent)
                    Text(activePrayerLabel)
                        .font(MeeqatFonts.displaySerif(42))
                        .foregroundStyle(MeeqatColors.ivoryText)
                }

                HStack(alignment: .lastTextBaseline, spacing: 12) {
                    Text(countdownText)
                        .font(MeeqatFonts.tabularHero(34))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text("→ \(nextPrayerLabel) · \(FormattingHelpers.formatTime(active.nextPrayerStart, timeZone: tz, locale: store.locale))")
                        .font(MeeqatFonts.bodyMedium(14))
                        .foregroundStyle(MeeqatColors.ivoryText.opacity(0.80))
                        .lineLimit(1)
                }

                // Elapsed Progress Bar with Brass Alarm Markers
                Button(action: onAlarmBarClick) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(FormattingHelpers.formatTime(active.currentPrayerStart, timeZone: tz, locale: store.locale))
                                .font(MeeqatFonts.tabularTime(11.5))
                                .foregroundStyle(MeeqatColors.ivoryText.opacity(0.75))
                            Spacer()
                            Text(store.tf("elapsed", Int(active.progress * 100)))
                                .font(MeeqatFonts.tabularTime(11.5))
                                .foregroundStyle(palette.accent)
                            Spacer()
                            Text(FormattingHelpers.formatTime(active.nextPrayerStart, timeZone: tz, locale: store.locale))
                                .font(MeeqatFonts.tabularTime(11.5))
                                .foregroundStyle(MeeqatColors.ivoryText.opacity(0.75))
                        }

                        GeometryReader { geo in
                            let w = geo.size.width
                            let cy = geo.size.height / 2
                            let progX = w * CGFloat(min(max(0, active.progress), 1))
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(MeeqatColors.ivoryText.opacity(0.18))
                                    .frame(height: 6)
                                Capsule()
                                    .fill(LinearGradient(colors: [palette.accent.opacity(0.75), MeeqatColors.ivoryText], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: max(6, progX), height: 6)

                                ForEach(activeWindowAlarms, id: \.rule.id) { occ in
                                    let frac = min(max(0, occ.triggerAt.timeIntervalSince(active.currentPrayerStart) / spanSec), 1)
                                    let mx = min(max(6, w * CGFloat(frac)), w - 6)
                                    Circle()
                                        .fill(MeeqatColors.obsidianDeep)
                                        .frame(width: 13, height: 13)
                                        .overlay(Circle().fill(MeeqatColors.champagneGold).frame(width: 9, height: 9))
                                        .position(x: mx, y: cy)
                                }

                                Circle()
                                    .fill(MeeqatColors.ivoryText)
                                    .frame(width: 9, height: 9)
                                    .position(x: min(max(5, progX), w - 5), y: cy)
                            }
                        }
                        .frame(height: 16)

                        if !activeWindowAlarms.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "alarm")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(MeeqatColors.champagneGold)
                                let summary = activeWindowAlarms.map { occ in
                                    "\(store.ruleDescription(occ.rule)) (\(FormattingHelpers.formatTime(occ.triggerAt, timeZone: tz, locale: store.locale)))"
                                }.joined(separator: "  ·  ")
                                Text(summary)
                                    .font(MeeqatFonts.labelSmall(11))
                                    .foregroundStyle(MeeqatColors.champagneGold)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeeqatColors.obsidianDeep.opacity(0.45)))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.accent.opacity(0.22), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(22)
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(palette.accent.opacity(0.28), lineWidth: 1)
        )
    }

    private func drawGirih(in ctx: GraphicsContext, size: CGSize, color: Color) {
        let cell: CGFloat = 64
        let cols = Int(size.width / cell) + 2
        let rows = Int(size.height / cell) + 2
        let r = cell * 0.34
        for gx in 0..<cols {
            for gy in 0..<rows {
                let cx = CGFloat(gx) * cell
                let cy = CGFloat(gy) * cell
                let sq = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                ctx.stroke(Path(sq), with: .color(color), lineWidth: 1)
                var rotated = Path(sq)
                let xf = CGAffineTransform(translationX: cx, y: cy)
                    .rotated(by: .pi / 4)
                    .translatedBy(x: -cx, y: -cy)
                rotated = rotated.applying(xf)
                ctx.stroke(rotated, with: .color(color), lineWidth: 1)
            }
        }
    }

    private func drawLunarOrb(in ctx: GraphicsContext, center: CGPoint, radius: CGFloat, moon: SunCalc.MoonIllumination, glow: Color) {
        let glowGrad = Gradient(colors: [glow.opacity(0.28), .clear])
        ctx.fill(
            Path(ellipseIn: CGRect(x: center.x - radius * 2.4, y: center.y - radius * 2.4, width: radius * 4.8, height: radius * 4.8)),
            with: .radialGradient(glowGrad, center: center, startRadius: 0, endRadius: radius * 2.4)
        )
        ctx.fill(
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
            with: .color(Color(hex: 0x13192C))
        )

        let k = min(max(0, moon.fraction), 1)
        let dir: CGFloat = moon.isWaxing ? 1 : -1
        let steps = 40
        var litPath = Path()
        for i in 0...steps {
            let theta = -.pi / 2.0 + .pi * (Double(i) / Double(steps))
            let x = center.x + dir * radius * CGFloat(cos(theta))
            let y = center.y + radius * CGFloat(sin(theta))
            if i == 0 { litPath.move(to: CGPoint(x: x, y: y)) }
            else { litPath.addLine(to: CGPoint(x: x, y: y)) }
        }
        let termScale = CGFloat(1.0 - 2.0 * k)
        for i in stride(from: steps, through: 0, by: -1) {
            let theta = -.pi / 2.0 + .pi * (Double(i) / Double(steps))
            let x = center.x + dir * radius * termScale * CGFloat(cos(theta))
            let y = center.y + radius * CGFloat(sin(theta))
            litPath.addLine(to: CGPoint(x: x, y: y))
        }
        litPath.closeSubpath()
        let moonGrad = Gradient(colors: [Color(hex: 0xFFF8E8), Color(hex: 0xE7D3AA)])
        ctx.fill(litPath, with: .radialGradient(moonGrad, center: CGPoint(x: center.x - radius * 0.2, y: center.y - radius * 0.2), startRadius: 0, endRadius: radius * 1.4))
        ctx.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(MeeqatColors.ivoryText.opacity(0.28)), lineWidth: 1)
    }

    private func drawHorizon(in ctx: GraphicsContext, size: CGSize, duneBack: Color, duneFront: Color, accent: Color) {
        let w = size.width
        let h = size.height
        var back = Path()
        back.move(to: CGPoint(x: 0, y: h))
        back.addLine(to: CGPoint(x: 0, y: h * 0.78))
        back.addCurve(to: CGPoint(x: w, y: h * 0.72), control1: CGPoint(x: w * 0.28, y: h * 0.68), control2: CGPoint(x: w * 0.62, y: h * 0.85))
        back.addLine(to: CGPoint(x: w, y: h))
        back.closeSubpath()
        ctx.fill(back, with: .color(duneBack.opacity(0.62)))

        let domeCx = w * 0.86
        let domeBaseY = h * 0.80
        var arch = Path()
        arch.move(to: CGPoint(x: domeCx - 28, y: domeBaseY))
        arch.addCurve(to: CGPoint(x: domeCx, y: domeBaseY - 38), control1: CGPoint(x: domeCx - 26, y: domeBaseY - 22), control2: CGPoint(x: domeCx - 8, y: domeBaseY - 32))
        arch.addCurve(to: CGPoint(x: domeCx + 28, y: domeBaseY), control1: CGPoint(x: domeCx + 8, y: domeBaseY - 32), control2: CGPoint(x: domeCx + 26, y: domeBaseY - 22))
        arch.closeSubpath()
        ctx.fill(arch, with: .color(duneFront.opacity(0.55)))
        ctx.stroke(arch, with: .color(accent.opacity(0.16)), lineWidth: 1)

        var front = Path()
        front.move(to: CGPoint(x: 0, y: h))
        front.addLine(to: CGPoint(x: 0, y: h * 0.86))
        front.addCurve(to: CGPoint(x: w, y: h * 0.87), control1: CGPoint(x: w * 0.35, y: h * 0.94), control2: CGPoint(x: w * 0.68, y: h * 0.78))
        front.addLine(to: CGPoint(x: w, y: h))
        front.closeSubpath()
        ctx.fill(front, with: .color(duneFront.opacity(0.72)))
    }
}
