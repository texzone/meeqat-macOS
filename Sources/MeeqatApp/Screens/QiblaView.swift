import MeeqatCore
import SwiftUI

struct QiblaView: View {
    @EnvironmentObject var store: MeeqatStore
    @Environment(\.meeqatGlassBackdrop) private var glassBackdrop

    var body: some View {
        let loc = store.settings.location
        let qiblaBearing = PrayerCalculationEngine.qiblaDirection(latitude: loc.latitude, longitude: loc.longitude)
        let distanceKm = Int(CalculationMethodOption.distanceToMakkahKm(lat: loc.latitude, lon: loc.longitude).rounded())
        let delta = CompassMath.signedDelta(from: store.manualCompassHeading, to: qiblaBearing)
        let isAligned = abs(delta) <= 3.0
        let cardinal = CompassMath.cardinalLabel(for: qiblaBearing, language: store.languageCode)

        let statusText: String = {
            if isAligned { return "\(store.t("qibla_aligned")) (\(Int(qiblaBearing.rounded()))°)" }
            if delta > 0 { return "\(store.t("qibla_turn_right")) \(Int(abs(delta).rounded()))°" }
            return "\(store.t("qibla_turn_left")) \(Int(abs(delta).rounded()))°"
        }()

        GeometryReader { geo in
            let wide = geo.size.width >= 820
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 4) {
                        Text("القبلة")
                            .font(MeeqatFonts.arabicCalligraphy(24))
                            .foregroundStyle(MeeqatColors.champagneGold)
                        Text(store.t("qibla_astrolabe_title"))
                            .font(MeeqatFonts.displaySerif(36))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        HStack(spacing: 6) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(MeeqatColors.champagneGold)
                            Text("\(store.locationLabel(loc))  ·  \(store.tf("qibla_distance", distanceKm))")
                                .font(MeeqatFonts.labelMedium())
                                .foregroundStyle(MeeqatColors.mutedIvory)
                        }
                    }

                    if wide {
                        HStack(alignment: .center, spacing: 32) {
                            AstrolabeCompassView(
                                headingDegrees: $store.manualCompassHeading,
                                qiblaBearingDegrees: qiblaBearing,
                                language: store.languageCode
                            )
                            .frame(width: 380, height: 380)

                            qiblaControlsColumn(
                                qiblaBearing: qiblaBearing,
                                cardinal: cardinal,
                                isAligned: isAligned,
                                statusText: statusText
                            )
                            .frame(maxWidth: 360)
                        }
                        .padding(.top, 8)
                    } else {
                        AstrolabeCompassView(
                            headingDegrees: $store.manualCompassHeading,
                            qiblaBearingDegrees: qiblaBearing,
                            language: store.languageCode
                        )
                        .frame(maxWidth: 360, maxHeight: 360)

                        qiblaControlsColumn(
                            qiblaBearing: qiblaBearing,
                            cardinal: cardinal,
                            isAligned: isAligned,
                            statusText: statusText
                        )
                        .frame(maxWidth: 440)
                    }
                }
                .padding(26)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
        }
        .background {
            if glassBackdrop {
                Color.clear
            } else {
                LinearGradient(
                    colors: [MeeqatColors.obsidianDeep, Color(hex: 0x0D1326), MeeqatColors.obsidianDeep],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }

    private func qiblaControlsColumn(
        qiblaBearing: Double,
        cardinal: String,
        isAligned: Bool,
        statusText: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Alignment Status Pill
            HStack {
                Image(systemName: isAligned ? "checkmark.seal.fill" : "safari")
                    .foregroundStyle(isAligned ? MeeqatColors.obsidianDeep : MeeqatColors.champagneGold)
                Text(statusText)
                    .font(MeeqatFonts.labelLarge())
                    .foregroundStyle(isAligned ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(isAligned ? MeeqatColors.champagneGold : Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(MeeqatColors.champagneGold.opacity(0.4), lineWidth: 1))

            // Bearing & Heading Telemetry Bar
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.t("bearing"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                    Text("\(Int(qiblaBearing.rounded()))° \(cardinal)")
                        .font(MeeqatFonts.tabularHero(24))
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(store.t("heading"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                    Text("\(Int(store.manualCompassHeading.rounded()))° \(CompassMath.cardinalLabel(for: store.manualCompassHeading, language: store.languageCode))")
                        .font(MeeqatFonts.tabularHero(24))
                        .foregroundStyle(MeeqatColors.ivoryText)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .meeqatCard(radius: 16)

            // Desktop Compass Dial Control
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(store.t("calibrate"))
                        .font(MeeqatFonts.labelMedium())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                    Spacer()
                    Button("North (0°)") {
                        store.manualCompassHeading = 0
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))

                    Button("Align Qibla") {
                        store.manualCompassHeading = qiblaBearing
                    }
                    .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))
                }
                Slider(value: $store.manualCompassHeading, in: 0...359.9)
                    .tint(MeeqatColors.champagneGold)
            }
            .padding(16)
            .meeqatCard(radius: 16)
        }
    }
}
