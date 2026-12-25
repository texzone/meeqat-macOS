import MeeqatCore
import SwiftUI

struct AstrolabeCompassView: View {
    @Binding var headingDegrees: Double
    let qiblaBearingDegrees: Double
    let language: String?

    @State private var unwrappedRose: Double = 0
    @State private var dragStartAngle: Double?
    @State private var dragStartHeading: Double = 0

    var body: some View {
        let delta = CompassMath.signedDelta(from: headingDegrees, to: qiblaBearingDegrees)
        let isAligned = abs(delta) <= 3.0
        let dirs = MeeqatLocalizer.shared.array("compass_points", language: language)
        let cardinals: [(Int, String)] = [
            (0, dirs.count == 8 ? dirs[0] : "N"),
            (90, dirs.count == 8 ? dirs[2] : "E"),
            (180, dirs.count == 8 ? dirs[4] : "S"),
            (270, dirs.count == 8 ? dirs[6] : "W"),
        ]

        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)

            Canvas { ctx, canvasSize in
                let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let outerR = min(canvasSize.width, canvasSize.height) * 0.44

                if isAligned {
                    let glow = Gradient(colors: [MeeqatColors.champagneGold.opacity(0.36), .clear])
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: c.x - outerR * 1.18, y: c.y - outerR * 1.18, width: outerR * 2.36, height: outerR * 2.36)),
                        with: .radialGradient(glow, center: c, startRadius: 0, endRadius: outerR * 1.18)
                    )
                }

                let dialGrad = Gradient(colors: [MeeqatColors.obsidianCard, MeeqatColors.obsidianDeep])
                ctx.fill(
                    Path(ellipseIn: CGRect(x: c.x - outerR, y: c.y - outerR, width: outerR * 2, height: outerR * 2)),
                    with: .radialGradient(dialGrad, center: c, startRadius: 0, endRadius: outerR)
                )

                ctx.stroke(
                    Path(ellipseIn: CGRect(x: c.x - outerR, y: c.y - outerR, width: outerR * 2, height: outerR * 2)),
                    with: .color(isAligned ? MeeqatColors.champagneGold : MeeqatColors.warmBrass.opacity(0.65)),
                    lineWidth: isAligned ? 3 : 1.8
                )
                ctx.stroke(
                    Path(ellipseIn: CGRect(x: c.x - outerR * 0.80, y: c.y - outerR * 0.80, width: outerR * 1.60, height: outerR * 1.60)),
                    with: .color(MeeqatColors.champagneGold.opacity(0.22)),
                    lineWidth: 1
                )

                // Rotated compass rose
                ctx.drawLayer { roseCtx in
                    roseCtx.translateBy(x: c.x, y: c.y)
                    roseCtx.rotate(by: Angle(degrees: unwrappedRose))
                    roseCtx.translateBy(x: -c.x, y: -c.y)

                    for deg in stride(from: 0, to: 360, by: 5) {
                        let rad = Double(deg - 90) * .pi / 180.0
                        let isCardinal = deg % 90 == 0
                        let isMajor = deg % 30 == 0
                        let tickLen: CGFloat = isCardinal ? 14 : (isMajor ? 10 : (deg % 15 == 0 ? 7 : 4))
                        let p1 = CGPoint(x: c.x + (outerR - 6) * CGFloat(cos(rad)), y: c.y + (outerR - 6) * CGFloat(sin(rad)))
                        let p2 = CGPoint(x: c.x + (outerR - 6 - tickLen) * CGFloat(cos(rad)), y: c.y + (outerR - 6 - tickLen) * CGFloat(sin(rad)))
                        var tick = Path()
                        tick.move(to: p1); tick.addLine(to: p2)
                        let color: Color = deg == 0 ? MeeqatColors.coralAlert : (isCardinal ? MeeqatColors.champagneGold : (isMajor ? MeeqatColors.ivoryText.opacity(0.62) : MeeqatColors.ivoryText.opacity(0.22)))
                        roseCtx.stroke(tick, with: .color(color), style: StrokeStyle(lineWidth: isCardinal ? 2.2 : 1.1, lineCap: .round))
                    }

                    let labelR = outerR * 0.70
                    for (deg, letter) in cardinals {
                        let rad = Double(deg - 90) * .pi / 180.0
                        let pt = CGPoint(x: c.x + labelR * CGFloat(cos(rad)), y: c.y + labelR * CGFloat(sin(rad)))
                        let text = Text(letter)
                            .font(MeeqatFonts.headlineSerif(16))
                            .foregroundStyle(deg == 0 ? MeeqatColors.coralAlert : MeeqatColors.champagneGold)
                        roseCtx.draw(text, at: pt, anchor: .center)
                    }

                    // Crosshairs
                    var cross = Path()
                    cross.move(to: CGPoint(x: c.x, y: c.y - outerR * 0.56))
                    cross.addLine(to: CGPoint(x: c.x, y: c.y + outerR * 0.56))
                    cross.move(to: CGPoint(x: c.x - outerR * 0.56, y: c.y))
                    cross.addLine(to: CGPoint(x: c.x + outerR * 0.56, y: c.y))
                    roseCtx.stroke(cross, with: .color(MeeqatColors.champagneGold.opacity(0.14)), lineWidth: 1)

                    // Qibla pointer + Kaaba emblem
                    roseCtx.drawLayer { qCtx in
                        qCtx.translateBy(x: c.x, y: c.y)
                        qCtx.rotate(by: Angle(degrees: qiblaBearingDegrees))
                        qCtx.translateBy(x: -c.x, y: -c.y)

                        var needle = Path()
                        needle.move(to: CGPoint(x: c.x, y: c.y - outerR * 0.78))
                        needle.addLine(to: CGPoint(x: c.x - 10, y: c.y - 16))
                        needle.addLine(to: CGPoint(x: c.x, y: c.y - 26))
                        needle.addLine(to: CGPoint(x: c.x + 10, y: c.y - 16))
                        needle.closeSubpath()
                        qCtx.fill(needle, with: .color(MeeqatColors.champagneGold))

                        var stem = Path()
                        stem.move(to: c)
                        stem.addLine(to: CGPoint(x: c.x, y: c.y - outerR * 0.66))
                        qCtx.stroke(stem, with: .color(MeeqatColors.champagneGold), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))

                        let kCenter = CGPoint(x: c.x, y: c.y - outerR * 0.46)
                        let kSize: CGFloat = 9
                        let kRect = CGRect(x: kCenter.x - kSize, y: kCenter.y - kSize, width: kSize * 2, height: kSize * 2)
                        qCtx.fill(Path(kRect), with: .color(MeeqatColors.obsidianDeep))
                        qCtx.stroke(Path(kRect), with: .color(MeeqatColors.champagneGold), lineWidth: 1.6)
                        var band = Path()
                        band.move(to: CGPoint(x: kCenter.x - kSize, y: kCenter.y - kSize * 0.35))
                        band.addLine(to: CGPoint(x: kCenter.x + kSize, y: kCenter.y - kSize * 0.35))
                        qCtx.stroke(band, with: .color(MeeqatColors.champagneGold), lineWidth: 2)
                    }
                }

                // Fixed top lubber triangle
                let topY = c.y - outerR - 8
                var lubber = Path()
                lubber.move(to: CGPoint(x: c.x, y: topY + 11))
                lubber.addLine(to: CGPoint(x: c.x - 6, y: topY))
                lubber.addLine(to: CGPoint(x: c.x + 6, y: topY))
                lubber.closeSubpath()
                ctx.fill(lubber, with: .color(isAligned ? MeeqatColors.champagneGold : MeeqatColors.ivoryText))

                // Center pin
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 9, y: c.y - 9, width: 18, height: 18)), with: .color(MeeqatColors.obsidianDeep))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(MeeqatColors.champagneGold))
            }
            .frame(width: size, height: size)
            .position(center)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let angle = atan2(value.location.y - center.y, value.location.x - center.x) * 180.0 / .pi
                        if dragStartAngle == nil {
                            dragStartAngle = angle
                            dragStartHeading = headingDegrees
                        }
                        if let start = dragStartAngle {
                            let diff = angle - start
                            let next = ((dragStartHeading - diff).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
                            headingDegrees = next
                        }
                    }
                    .onEnded { _ in
                        dragStartAngle = nil
                    }
            )
            .onAppear {
                unwrappedRose = -headingDegrees
            }
            .onChange(of: headingDegrees) { _, newValue in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                    unwrappedRose = CompassMath.shortestUnwrappedTarget(currentUnwrappedDeg: unwrappedRose, targetAngleDeg: -newValue)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
