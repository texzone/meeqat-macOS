import MeeqatCore
import SwiftUI

struct QiblaView: View {
    @EnvironmentObject var store: MeeqatStore

    var body: some View {
        let loc = store.settings.location
        let qiblaBearing = PrayerCalculationEngine.qiblaDirection(latitude: loc.latitude, longitude: loc.longitude)
        let distanceKm = Int(CalculationMethodOption.distanceToMakkahKm(lat: loc.latitude, lon: loc.longitude).rounded())
        let delta = CompassMath.signedDelta(from: store.manualCompassHeading, to: qiblaBearing)
        let isAligned = abs(delta) <= 3.0
        let cardinal = CompassMath.cardinalLabel(for: qiblaBearing, language: store.languageCode)

        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 4) {
                    Text("القبلة")
                        .font(MeeqatFonts.arabicCalligraphy(26))
                        .foregroundStyle(MeeqatColors.champagneGold)
                    Text(store.t("qibla_astrolabe_title"))
                        .font(MeeqatFonts.displaySerif(36))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    HStack(spacing: 6) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(MeeqatColors.champagneGold)
                        Text("\(store.locationLabel(loc))  ·  \(store.tf("qibla_distance", distanceKm))")
                            .font(MeeqatFonts.labelMedium())
                            .foregroundStyle(MeeqatColors.mutedIvory)
                    }
                }

                AstrolabeCompassView(
                    headingDegrees: $store.manualCompassHeading,
                    qiblaBearingDegrees: qiblaBearing,
                    language: store.languageCode
                )
                .frame(maxWidth: 380, maxHeight: 380)

                // Alignment Status Pill
                let statusText: String = {
                    if isAligned { return "\(store.t("qibla_aligned")) (\(Int(qiblaBearing.rounded()))°)" }
                    if delta > 0 { return "\(store.t("qibla_turn_right")) \(Int(abs(delta).rounded()))°" }
                    return "\(store.t("qibla_turn_left")) \(Int(abs(delta).rounded()))°"
                }()

                Text(statusText)
                    .font(MeeqatFonts.labelLarge())
                    .foregroundStyle(isAligned ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(isAligned ? MeeqatColors.champagneGold : MeeqatColors.obsidianCard))
                    .overlay(Capsule().strokeBorder(MeeqatColors.champagneGold.opacity(0.5), lineWidth: 1))

                // Bearing & Heading Telemetry Bar
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("bearing"))
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.mutedIvory)
                        Text("\(Int(qiblaBearing.rounded()))° \(cardinal)")
                            .font(MeeqatFonts.tabularHero(22))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(store.t("heading"))
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.mutedIvory)
                        Text("\(Int(store.manualCompassHeading.rounded()))° \(CompassMath.cardinalLabel(for: store.manualCompassHeading, language: store.languageCode))")
                            .font(MeeqatFonts.tabularHero(22))
                            .foregroundStyle(MeeqatColors.ivoryText)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(maxWidth: 460)
                .meeqatCard(radius: 18)

                // Desktop Compass Dial Control (since Macs have no built-in magnetometer)
                VStack(spacing: 8) {
                    HStack {
                        Text(store.t("calibrate"))
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.mutedIvory)
                        Spacer()
                        Button("North (0°)") {
                            store.manualCompassHeading = 0
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button("Align Qibla") {
                            store.manualCompassHeading = qiblaBearing
                        }
                        .buttonStyle(.bordered)
                        .tint(MeeqatColors.champagneGold)
                        .controlSize(.small)
                    }
                    Slider(value: $store.manualCompassHeading, in: 0...359.9)
                        .tint(MeeqatColors.champagneGold)
                }
                .padding(14)
                .frame(maxWidth: 460)
                .meeqatCard(radius: 16)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .background(
            LinearGradient(colors: [MeeqatColors.obsidianDeep, Color(hex: 0x0E1428), MeeqatColors.obsidianDeep], startPoint: .top, endPoint: .bottom)
        )
    }
}
