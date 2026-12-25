import MeeqatCore
import SwiftUI

struct LocationPickerSheet: View {
    @EnvironmentObject var store: MeeqatStore
    let homePicker: Bool
    let isSetup: Bool
    let onClose: () -> Void

    @State private var query: String = ""
    @State private var coordError: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.t(homePicker ? "home_base" : "location"))
                        .font(MeeqatFonts.displaySerif(30))
                        .foregroundStyle(MeeqatColors.ivoryText)

                    let subtitle: String = {
                        if homePicker {
                            return store.settings.homeBase.map { store.locationLabel($0) } ?? store.t("set_home")
                        } else if isSetup {
                            return store.tf("location_keep", store.locationLabel(store.settings.location))
                        } else {
                            let loc = store.settings.location
                            return "\(store.locationLabel(loc)) (\(String(format: "%.2f, %.2f", loc.latitude, loc.longitude)))"
                        }
                    }()
                    Text(subtitle)
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(MeeqatColors.mutedIvory)
                }
                .buttonStyle(.plain)
            }

            Text(store.t(homePicker ? "home_help" : "location_help"))
                .font(MeeqatFonts.bodyMedium())
                .foregroundStyle(MeeqatColors.mutedIvory)

            Button {
                if homePicker {
                    store.setHomeBase(store.settings.location)
                    onClose()
                } else {
                    store.detectCurrentLocation()
                }
            } label: {
                HStack(spacing: 8) {
                    if store.isLocating {
                        ProgressView().controlSize(.small)
                        Text(store.t("finding"))
                    } else {
                        Image(systemName: homePicker ? "house.fill" : "location.fill")
                        Text(homePicker ? store.tf("home_use", store.locationLabel(store.settings.location)) : store.t("use_location"))
                    }
                }
                .font(MeeqatFonts.labelLarge())
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(MeeqatColors.champagneGold)
            .foregroundStyle(MeeqatColors.obsidianDeep)
            .disabled(store.isLocating)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(MeeqatColors.champagneGold)
                TextField(store.t("city_search"), text: $query)
                    .textFieldStyle(.plain)
                    .font(MeeqatFonts.bodyMedium())
                    .foregroundStyle(MeeqatColors.ivoryText)
                    .onChange(of: query) { _, val in
                        coordError = false
                        store.searchCities(val)
                    }
                if !query.isEmpty {
                    Button {
                        query = ""
                        store.searchCities("")
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(MeeqatColors.mutedIvory)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
            .meeqatCard(elevated: true, highlighted: coordError, radius: 12)

            if query.contains(",") {
                Button {
                    let ok = homePicker ? store.setHomeCoordinates(query) : store.selectManualCoordinates(query)
                    if ok { onClose() } else { coordError = true }
                } label: {
                    Text(store.t("use_coords"))
                        .font(MeeqatFonts.labelLarge())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(MeeqatColors.champagneGold)
            }

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(store.cityResults) { city in
                        Button {
                            if homePicker {
                                store.setHomeBase(city.toLocationConfig(useCurrentLocation: false))
                            } else {
                                store.selectOfflineCity(city)
                            }
                            onClose()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(city.displayName)
                                        .font(MeeqatFonts.titleMedium(14))
                                        .foregroundStyle(MeeqatColors.ivoryText)
                                    Text("\(city.timeZoneId) · \(String(format: "%.2f, %.2f", city.latitude, city.longitude))")
                                        .font(MeeqatFonts.labelSmall())
                                        .foregroundStyle(MeeqatColors.mutedIvory)
                                }
                                Spacer()
                                Text(city.countryCode)
                                    .font(MeeqatFonts.labelLarge())
                                    .foregroundStyle(MeeqatColors.champagneGold)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .meeqatCard(radius: 12)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 480, height: 560)
        .background(MeeqatColors.obsidianDeep)
        .onAppear {
            store.searchCities(query)
        }
    }
}
