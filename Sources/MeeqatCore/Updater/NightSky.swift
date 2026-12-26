import CoreGraphics
import Foundation
import ImageIO

public struct SkyAsset: Hashable, Codable, Sendable {
    public let name: String
    public let bytes: Int64
    public let sha256: String
    public let version: Int

    public init(name: String, bytes: Int64, sha256: String, version: Int = 1) {
        self.name = name
        self.bytes = bytes
        self.sha256 = sha256
        self.version = version
    }

    public var url: String {
        "https://github.com/texzone/meeqat-macOS/releases/download/night-skies-mac-v\(version)/\(name)"
    }

    public func matches(fileURL: URL) -> Bool {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let size = (attrs[.size] as? NSNumber)?.int64Value,
              size == bytes,
              let digest = try? GitHubReleaseClient.computeSha256(fileURL: fileURL)
        else { return false }
        return digest == sha256
    }

    public func install(in directory: URL, transfer: (URL) throws -> Void) throws -> URL {
        let dest = directory.appendingPathComponent(name)
        if matches(fileURL: dest) { return dest }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let temp = directory.appendingPathComponent("sky-\(UUID().uuidString).part")
        defer { try? FileManager.default.removeItem(at: temp) }
        try transfer(temp)
        guard matches(fileURL: temp) else {
            throw GitHubSecurityError.checksumMismatch
        }
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: temp, to: dest)
        return dest
    }
}

public enum SkyAlbum: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case stargazing = "STARGAZING"
    case cosmos = "COSMOS"
    case landscapes = "LANDSCAPES"
    case lights = "LIGHTS"
    case dreams = "DREAMS"
    case originals = "ORIGINALS"

    public var id: String { rawValue }

    public var labelKey: String {
        switch self {
        case .stargazing: return "sky_album_stargazing"
        case .cosmos: return "sky_album_cosmos"
        case .landscapes: return "sky_album_landscapes"
        case .lights: return "sky_album_lights"
        case .dreams: return "sky_album_dreams"
        case .originals: return "sky_album_originals"
        }
    }

    public var preview: SkyAsset {
        switch self {
        case .stargazing:
            return SkyAsset(name: "stargazing-previews-mac.jpg", bytes: 835807, sha256: "204d3674c029cdf690f5fe78c523d7225c4365a6ee63a9bb4cacd777717fc25a", version: 1)
        case .cosmos:
            return SkyAsset(name: "cosmos-previews-mac.jpg", bytes: 786498, sha256: "62eb73d85b90cfc03a7d4c003358c8599f8d32ff5990e574e9b80e95740704cd", version: 1)
        case .landscapes:
            return SkyAsset(name: "landscapes-previews-mac.jpg", bytes: 777140, sha256: "bfef48399ec17ebb0456b05ca91679c4dcda5f924b1eeb2b517b3dd8f02b45ed", version: 1)
        case .lights:
            return SkyAsset(name: "lights-previews-mac.jpg", bytes: 1098661, sha256: "967ce8ea2b147ce0049a605d9eae67891ce042da5fc03dce452996e334fd0ca7", version: 1)
        case .dreams:
            return SkyAsset(name: "dreams-previews-mac.jpg", bytes: 902497, sha256: "c6726e6fd283814ee427aecca38a394f983f783661ef5cc482956674cfa2a8af", version: 1)
        case .originals:
            return SkyAsset(name: "originals-previews-mac.jpg", bytes: 724185, sha256: "b460aef7b6491969ac24e0e220e0938408fd1aa4a4da0eaa7943cce3e32fe795", version: 1)
        }
    }

    public var skies: [NightSky] {
        NightSky.allCases.filter { $0.album == self }
    }
}

public enum NightSky: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    // Stargazing
    case forestCanopy = "forest-canopy-hd.webp"
    case perseids = "perseids-hd.webp"
    case starTrails = "star-trails-hd.webp"
    case polarNight = "polar-night-hd.webp"
    case radioSilence = "radio-silence-hd.webp"
    case lightPillars = "light-pillars-hd.webp"
    case midnightSpires = "midnight-spires-hd.webp"
    case theCrossing = "the-crossing-hd.webp"
    case hiddenLagoon = "hidden-lagoon-hd.webp"
    case blueHour = "blue-hour-hd.webp"
    // Cosmos
    case violetDust = "violet-dust-hd.webp"
    case veilOfStars = "veil-of-stars-hd.webp"
    case celestialAtlas = "celestial-atlas-hd.webp"
    case theRift = "the-rift-hd.webp"
    case solarWind = "solar-wind-hd.webp"
    case pillarsOfLight = "pillars-of-light-hd.webp"
    case stardust = "stardust-hd.webp"
    case starCluster = "star-cluster-hd.webp"
    case shootingStar = "shooting-star-hd.webp"
    case afterglow = "afterglow-hd.webp"
    // Landscapes
    case violetSummit = "violet-summit-hd.webp"
    case blueGlacier = "blue-glacier-hd.webp"
    case inkPeaks = "ink-peaks-hd.webp"
    case fireRidge = "fire-ridge-hd.webp"
    case snowPines = "snow-pines-hd.webp"
    case stormPass = "storm-pass-hd.webp"
    case stoneArch = "stone-arch-hd.webp"
    case silkDunes = "silk-dunes-hd.webp"
    case sapphireCurl = "sapphire-curl-hd.webp"
    case thunderhead = "thunderhead-hd.webp"
    // Night Lights
    case azureMosque = "azure-mosque-hd.webp"
    case nightTrain = "night-train-hd.webp"
    case starCourt = "star-court-hd.webp"
    case nightPassage = "night-passage-hd.webp"
    case winterMinaret = "winter-minaret-hd.webp"
    case lanternValley = "lantern-valley-hd.webp"
    case rainCity = "rain-city-hd.webp"
    case stormBeacon = "storm-beacon-hd.webp"
    case lanternDrift = "lantern-drift-hd.webp"
    case wisteria = "wisteria-hd.webp"
    // Dreamscapes
    case starfall = "starfall-hd.webp"
    case skyGate = "sky-gate-hd.webp"
    case midnightQuartz = "midnight-quartz-hd.webp"
    case skyRiver = "sky-river-hd.webp"
    case cloudPalace = "cloud-palace-hd.webp"
    case starCaravan = "star-caravan-hd.webp"
    case violetCurrent = "violet-current-hd.webp"
    case skyIslands = "sky-islands-hd.webp"
    case crystalLibrary = "crystal-library-hd.webp"
    case cloudFalls = "cloud-falls-hd.webp"
    // Originals
    case aurora = "aurora-hd.webp"
    case eclipse = "eclipse-hd.webp"
    case dunes = "dunes-hd.webp"
    case sanctuary = "sanctuary-hd.webp"
    case andromeda = "andromeda-hd.webp"
    case earthrise = "earthrise-hd.webp"
    case nebula = "nebula-hd.webp"
    case comet = "comet-hd.webp"
    case rings = "rings-hd.webp"
    case tide = "tide-hd.webp"

    public var id: String { rawValue }

    public var labelKey: String {
        switch self {
        case .forestCanopy: return "sky_forest_canopy"
        case .perseids: return "sky_perseids"
        case .starTrails: return "sky_star_trails"
        case .polarNight: return "sky_polar_night"
        case .radioSilence: return "sky_radio_silence"
        case .lightPillars: return "sky_light_pillars"
        case .midnightSpires: return "sky_midnight_spires"
        case .theCrossing: return "sky_the_crossing"
        case .hiddenLagoon: return "sky_hidden_lagoon"
        case .blueHour: return "sky_blue_hour"
        case .violetDust: return "sky_violet_dust"
        case .veilOfStars: return "sky_veil_of_stars"
        case .celestialAtlas: return "sky_celestial_atlas"
        case .theRift: return "sky_the_rift"
        case .solarWind: return "sky_solar_wind"
        case .pillarsOfLight: return "sky_pillars_of_light"
        case .stardust: return "sky_stardust"
        case .starCluster: return "sky_star_cluster"
        case .shootingStar: return "sky_shooting_star"
        case .afterglow: return "sky_afterglow"
        case .violetSummit: return "sky_violet_summit"
        case .blueGlacier: return "sky_blue_glacier"
        case .inkPeaks: return "sky_ink_peaks"
        case .fireRidge: return "sky_fire_ridge"
        case .snowPines: return "sky_snow_pines"
        case .stormPass: return "sky_storm_pass"
        case .stoneArch: return "sky_stone_arch"
        case .silkDunes: return "sky_silk_dunes"
        case .sapphireCurl: return "sky_sapphire_curl"
        case .thunderhead: return "sky_thunderhead"
        case .azureMosque: return "sky_azure_mosque"
        case .nightTrain: return "sky_night_train"
        case .starCourt: return "sky_star_court"
        case .nightPassage: return "sky_night_passage"
        case .winterMinaret: return "sky_winter_minaret"
        case .lanternValley: return "sky_lantern_valley"
        case .rainCity: return "sky_rain_city"
        case .stormBeacon: return "sky_storm_beacon"
        case .lanternDrift: return "sky_lantern_drift"
        case .wisteria: return "sky_wisteria"
        case .starfall: return "sky_starfall"
        case .skyGate: return "sky_sky_gate"
        case .midnightQuartz: return "sky_midnight_quartz"
        case .skyRiver: return "sky_sky_river"
        case .cloudPalace: return "sky_cloud_palace"
        case .starCaravan: return "sky_star_caravan"
        case .violetCurrent: return "sky_violet_current"
        case .skyIslands: return "sky_sky_islands"
        case .crystalLibrary: return "sky_crystal_library"
        case .cloudFalls: return "sky_cloud_falls"
        case .aurora: return "sky_aurora"
        case .eclipse: return "sky_eclipse"
        case .dunes: return "sky_dunes"
        case .sanctuary: return "sky_sanctuary"
        case .andromeda: return "sky_andromeda"
        case .earthrise: return "sky_earthrise"
        case .nebula: return "sky_nebula"
        case .comet: return "sky_comet"
        case .rings: return "sky_rings"
        case .tide: return "sky_tide"
        }
    }

    public var album: SkyAlbum {
        switch self {
        case .forestCanopy, .perseids, .starTrails, .polarNight, .radioSilence, .lightPillars, .midnightSpires, .theCrossing, .hiddenLagoon, .blueHour:
            return .stargazing
        case .violetDust, .veilOfStars, .celestialAtlas, .theRift, .solarWind, .pillarsOfLight, .stardust, .starCluster, .shootingStar, .afterglow:
            return .cosmos
        case .violetSummit, .blueGlacier, .inkPeaks, .fireRidge, .snowPines, .stormPass, .stoneArch, .silkDunes, .sapphireCurl, .thunderhead:
            return .landscapes
        case .azureMosque, .nightTrain, .starCourt, .nightPassage, .winterMinaret, .lanternValley, .rainCity, .stormBeacon, .lanternDrift, .wisteria:
            return .lights
        case .starfall, .skyGate, .midnightQuartz, .skyRiver, .cloudPalace, .starCaravan, .violetCurrent, .skyIslands, .crystalLibrary, .cloudFalls:
            return .dreams
        case .aurora, .eclipse, .dunes, .sanctuary, .andromeda, .earthrise, .nebula, .comet, .rings, .tide:
            return .originals
        }
    }

    public var asset: SkyAsset {
        switch self {
        case .forestCanopy: return SkyAsset(name: "forest-canopy-mac-4k.jpg", bytes: 3887791, sha256: "a3bf2481def6f9e24f01d64a4e2fe5ed9e410d39827cae927f85194dfe498466", version: 1)
        case .perseids: return SkyAsset(name: "perseids-mac-4k.jpg", bytes: 3264628, sha256: "eef08f4d76ef62aca6e0a7354a9ca713194fecc374562e646549c0236ddfa7a4", version: 1)
        case .starTrails: return SkyAsset(name: "star-trails-mac-4k.jpg", bytes: 4162975, sha256: "872c1ed1ba9105bdfe9604ecc89a03d49b61c07a5196dbb2fcfd9e1871942c32", version: 1)
        case .polarNight: return SkyAsset(name: "polar-night-mac-4k.jpg", bytes: 2403321, sha256: "2322468e6078b49b9adf73282713d9a57a0611c65cc6313974fba8d329c0ac3d", version: 1)
        case .radioSilence: return SkyAsset(name: "radio-silence-mac-4k.jpg", bytes: 2485122, sha256: "51abc19d31962edaebb2d493e4c4136d11d04940aa43e5e59bcb4d6b32b08da3", version: 1)
        case .lightPillars: return SkyAsset(name: "light-pillars-mac-4k.jpg", bytes: 2105942, sha256: "18b103d5ad76955c0977760447a1c73152a24d65231388ceebad704ed1624dd7", version: 1)
        case .midnightSpires: return SkyAsset(name: "midnight-spires-mac-4k.jpg", bytes: 3189915, sha256: "6dbb3669fdb544302d815fd5ebc90fd1ef4d4a499670cac7a505ab7c185f24fe", version: 1)
        case .theCrossing: return SkyAsset(name: "the-crossing-mac-4k.jpg", bytes: 3582652, sha256: "8ee655eb0896ab4396cc51412f6079d6da5216b6d93a861752e5892fa579fbed", version: 1)
        case .hiddenLagoon: return SkyAsset(name: "hidden-lagoon-mac-4k.jpg", bytes: 3390575, sha256: "4d191f35764e12193fdf84955b516e962a713fd1a7d5ffca622a132dad456398", version: 1)
        case .blueHour: return SkyAsset(name: "blue-hour-mac-4k.jpg", bytes: 1561951, sha256: "f7446b01a03f863d0509ada62d21c119bfd00e5f9ddade0460607648c9609b7d", version: 1)
        case .violetDust: return SkyAsset(name: "violet-dust-mac-4k.jpg", bytes: 2624112, sha256: "ffa8a85fa09c15ed0498c1aeb3dc201bf30f3826d3e90cf44d9ff6274febf5fc", version: 1)
        case .veilOfStars: return SkyAsset(name: "veil-of-stars-mac-4k.jpg", bytes: 2960295, sha256: "6e68ec608e818f5cf235d3b93d8be14f1ec3c388e13bbf91611414abd1a15f0b", version: 1)
        case .celestialAtlas: return SkyAsset(name: "celestial-atlas-mac-4k.jpg", bytes: 3563750, sha256: "97c2c662ca2eeec83ac8f27bb206ec12342fca216a4d08100f402af5f206c27e", version: 1)
        case .theRift: return SkyAsset(name: "the-rift-mac-4k.jpg", bytes: 3581273, sha256: "9f9075021ae294e1af48b05ae746e7b4ca2cc39b93f10a13b7cc8610e2fe6e33", version: 1)
        case .solarWind: return SkyAsset(name: "solar-wind-mac-4k.jpg", bytes: 2122251, sha256: "dfcbc5e60594e2fccbc0f68628485666578100f00f4d275e4624f2613f25c695", version: 1)
        case .pillarsOfLight: return SkyAsset(name: "pillars-of-light-mac-4k.jpg", bytes: 2606214, sha256: "03881cc182ccb130554132033e9a29c403bb812f81a6ad0731d761edb1a71dc8", version: 1)
        case .stardust: return SkyAsset(name: "stardust-mac-4k.jpg", bytes: 2573571, sha256: "a6e7ead7ae46c6882b9f62057e5bd8af0e4ade0564ad900ef5585eab2cfdf3bd", version: 1)
        case .starCluster: return SkyAsset(name: "star-cluster-mac-4k.jpg", bytes: 1906414, sha256: "cf51e0599ae6caec1ab5d01693f72f960f606c6e2adfd41279d84bb3796eee27", version: 1)
        case .shootingStar: return SkyAsset(name: "shooting-star-mac-4k.jpg", bytes: 2537334, sha256: "2f59c9a15269c87f81cb5ec9dffa7b796f16ae6695fba2831893ae2807371b59", version: 1)
        case .afterglow: return SkyAsset(name: "afterglow-mac-4k.jpg", bytes: 2521155, sha256: "4a21d90e28be03bc0b78df188009c4cbf780eb8d6a26a50f7b3009c84e394522", version: 1)
        case .violetSummit: return SkyAsset(name: "violet-summit-mac-4k.jpg", bytes: 2241441, sha256: "6d51686289c693cc033e3f7633dd4105a6ef12f65fbf48c0a517f324046504a7", version: 1)
        case .blueGlacier: return SkyAsset(name: "blue-glacier-mac-4k.jpg", bytes: 2561276, sha256: "ee36082ebb2d506321e94eb1d4632ee69cfc8322ad8a0ed2eca81a5105e24e23", version: 1)
        case .inkPeaks: return SkyAsset(name: "ink-peaks-mac-4k.jpg", bytes: 3198155, sha256: "382b06e084d48bb91dc865580c6accfcb624d290906874e38596c47c1433c6f8", version: 1)
        case .fireRidge: return SkyAsset(name: "fire-ridge-mac-4k.jpg", bytes: 2250747, sha256: "726cbc0acc79884df24da47ac64efea292966264994fac687d84b31e6792fcc5", version: 1)
        case .snowPines: return SkyAsset(name: "snow-pines-mac-4k.jpg", bytes: 5025449, sha256: "9c0d3222a417f820474ef560a15307d66c70e01ce91a00460978b5dbbabb5095", version: 1)
        case .stormPass: return SkyAsset(name: "storm-pass-mac-4k.jpg", bytes: 2608766, sha256: "e01edbc4f6e1922a9b94eb905505f58f7d7f419ea2eb088948ca204b20634b49", version: 1)
        case .stoneArch: return SkyAsset(name: "stone-arch-mac-4k.jpg", bytes: 2382642, sha256: "9996582c576aea5792d6e06791ec25e9a7cd7e65abeebaad59211078595fd9ba", version: 1)
        case .silkDunes: return SkyAsset(name: "silk-dunes-mac-4k.jpg", bytes: 1715555, sha256: "252e2c1284fb8fea8220d0f70d63acebc61b997b8edb3f3690bd573b5f24b62d", version: 1)
        case .sapphireCurl: return SkyAsset(name: "sapphire-curl-mac-4k.jpg", bytes: 2535866, sha256: "38a12f8186b53a6fb13b67ac74878e164207f978f366b1ef6fc77446aedd060f", version: 1)
        case .thunderhead: return SkyAsset(name: "thunderhead-mac-4k.jpg", bytes: 1887892, sha256: "b712eac45b6c6c2c9549e79c8b906a48a7d014f0d8ff1db2c775c435d1bc7157", version: 1)
        case .azureMosque: return SkyAsset(name: "azure-mosque-mac-4k.jpg", bytes: 2345191, sha256: "e86936fd64dc69b787521d1e9da6e6ed31eba4eb82f3afc797745bf39768b3c1", version: 1)
        case .nightTrain: return SkyAsset(name: "night-train-mac-4k.jpg", bytes: 3303179, sha256: "1671789a1f1e938acdf8c0578345b3f910f828a203921978ffceac4b0005d92d", version: 1)
        case .starCourt: return SkyAsset(name: "star-court-mac-4k.jpg", bytes: 5070330, sha256: "051282ec6dc431fc545dba3e7c4545ad99a048c8912dcdce5da1d9a40023639b", version: 1)
        case .nightPassage: return SkyAsset(name: "night-passage-mac-4k.jpg", bytes: 2385249, sha256: "362638f3b2f5009c42c48157879eaa0ce42965e372a1904d880c412b74162cf7", version: 1)
        case .winterMinaret: return SkyAsset(name: "winter-minaret-mac-4k.jpg", bytes: 4280020, sha256: "bf550f70b4b043d22f12c0f2f213fef08f8eb38f19310dbe36c201a37b16f1b5", version: 1)
        case .lanternValley: return SkyAsset(name: "lantern-valley-mac-4k.jpg", bytes: 4598301, sha256: "cbfdb493e27246eae78b9814838ec5943c7824c0e8ebd748e96c7a0f279b96af", version: 1)
        case .rainCity: return SkyAsset(name: "rain-city-mac-4k.jpg", bytes: 3508582, sha256: "01d81fbb3ba0214439e5ef213f617bd1456c9901c57ea73cb02d84a8ecef7274", version: 1)
        case .stormBeacon: return SkyAsset(name: "storm-beacon-mac-4k.jpg", bytes: 3562535, sha256: "fe7dc43f622ad48a2bc3230fb9fc672d2adf7c1873ac880b033ce3625fa39805", version: 1)
        case .lanternDrift: return SkyAsset(name: "lantern-drift-mac-4k.jpg", bytes: 2384413, sha256: "f7c1de9adc5487a761142da1a66772ce940ad5ea19a110866b72ba2d69db17e6", version: 1)
        case .wisteria: return SkyAsset(name: "wisteria-mac-4k.jpg", bytes: 4760506, sha256: "c5ef918f1c60a3854156169452183ec4e55dc1ee419d632883b280465cef34e8", version: 1)
        case .starfall: return SkyAsset(name: "starfall-mac-4k.jpg", bytes: 3674413, sha256: "1fc4828dc0c8584fb69cba73efc9efcb0da2b2626427dac86ac7469e4ec73f3d", version: 1)
        case .skyGate: return SkyAsset(name: "sky-gate-mac-4k.jpg", bytes: 1987299, sha256: "aa0daf262cb417eba653b54e162cec24a210f87578d1b2accb1c1da0fa07c722", version: 1)
        case .midnightQuartz: return SkyAsset(name: "midnight-quartz-mac-4k.jpg", bytes: 3743773, sha256: "77f22c6030cd6eaf8afe2fee570698ba4fbfbec2ded0f891690ff6ab39e1a8cd", version: 1)
        case .skyRiver: return SkyAsset(name: "sky-river-mac-4k.jpg", bytes: 2375216, sha256: "c9a419d7d4fcae8b718f0b008cc119540fbce540ba94a828a8abcac4b0f34424", version: 1)
        case .cloudPalace: return SkyAsset(name: "cloud-palace-mac-4k.jpg", bytes: 3321610, sha256: "77c6bab17c8afc50fb4d9ee24f382669a191ba561f9faf828d9d1c930ced227c", version: 1)
        case .starCaravan: return SkyAsset(name: "star-caravan-mac-4k.jpg", bytes: 2573237, sha256: "e1d86a927ca5ba10eb57a2eb73ec5c882c9592541a4a22814d9e9482f662efeb", version: 1)
        case .violetCurrent: return SkyAsset(name: "violet-current-mac-4k.jpg", bytes: 2187938, sha256: "99ff0b3ef1f002932465a0c14cd48e7c7c6b36192c42c67dfca878957d260f63", version: 1)
        case .skyIslands: return SkyAsset(name: "sky-islands-mac-4k.jpg", bytes: 2682713, sha256: "43becdd1579b91300ea92905a63d0755fad2df1c79343c16a6c992beb395cd30", version: 1)
        case .crystalLibrary: return SkyAsset(name: "crystal-library-mac-4k.jpg", bytes: 4839563, sha256: "026eed81c9125f855081799efa222f4eb0418711fad73d9bfd4488f24a966d6a", version: 1)
        case .cloudFalls: return SkyAsset(name: "cloud-falls-mac-4k.jpg", bytes: 2601384, sha256: "2c857cc111089e75cdbd0dc68e49a1fc1bede6b8efd7f59975f0a0632d5945d2", version: 1)
        case .aurora: return SkyAsset(name: "aurora-mac-4k.jpg", bytes: 2652210, sha256: "ec97c8b74c1ab20d4e921bb1e6c5e008ec5c9447d25d10544d79ae553d328765", version: 1)
        case .eclipse: return SkyAsset(name: "eclipse-mac-4k.jpg", bytes: 1623056, sha256: "1a3ceff570f1797b47f4aa45c2a51a3b43f8acd2ec1557fdd485462e951036b7", version: 1)
        case .dunes: return SkyAsset(name: "dunes-mac-4k.jpg", bytes: 2154310, sha256: "86a40bf472d39a61003bcd38c8d07678e16c051c76ca2c4926869d75a848a5fa", version: 1)
        case .sanctuary: return SkyAsset(name: "sanctuary-mac-4k.jpg", bytes: 3653800, sha256: "1f88fb4ce4c2c2ddfecb6381c18b8fab1b43fbc85d6aec632e137566e3a8df8b", version: 1)
        case .andromeda: return SkyAsset(name: "andromeda-mac-4k.jpg", bytes: 2347753, sha256: "4b979bcce721c4d539b6cff983f2f8cfd68b949b40807b313fa0410206c30677", version: 1)
        case .earthrise: return SkyAsset(name: "earthrise-mac-4k.jpg", bytes: 2099515, sha256: "097385effec880266b755b16f7c94d605eba3d37cafe6ea03dcb3904c377e6c0", version: 1)
        case .nebula: return SkyAsset(name: "nebula-mac-4k.jpg", bytes: 2503245, sha256: "3ddd8a1f8cd186cf7d122ab114b19077fa4699b1a89997a5e2077801131b8ab4", version: 1)
        case .comet: return SkyAsset(name: "comet-mac-4k.jpg", bytes: 2063346, sha256: "2d73c62f06d7036a3e106c6b079a16f64d1f18b043b5edfe82947631dd002d27", version: 1)
        case .rings: return SkyAsset(name: "rings-mac-4k.jpg", bytes: 1492559, sha256: "bd6cf81ee069d571cc8ced4d06b34ece9835f69a6e8ac149b3f1dc916a58869e", version: 1)
        case .tide: return SkyAsset(name: "tide-mac-4k.jpg", bytes: 3487111, sha256: "2aa27b58d8bc5ced38950057f8bf6092a9a69b93a33f3ac1e8ef29a9d78afc89", version: 1)
        }
    }

    public static func fromAssetName(_ name: String?) -> NightSky? {
        guard let name else { return nil }
        return allCases.first {
            $0.asset.name == name
                || $0.rawValue == name
                || $0.rawValue.replacingOccurrences(of: "-hd.webp", with: ".webp") == name
        }
    }
}

public final class NightSkyStore: @unchecked Sendable {
    public let directory: URL
    private let lock = NSLock()
    private var sheetCache: [SkyAlbum: CGImage] = [:]

    public init(directory: URL) {
        self.directory = directory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    public func localURL(for asset: SkyAsset) -> URL {
        directory.appendingPathComponent(asset.name)
    }

    public func loadCGImage(sky: NightSky) -> CGImage? {
        let url = localURL(for: sky.asset)
        guard sky.asset.matches(fileURL: url) else { return nil }
        return WallpaperRenderer.loadCGImage(from: url)
    }

    public func isInstalled(_ sky: NightSky) -> Bool {
        sky.asset.matches(fileURL: localURL(for: sky.asset))
    }

    public func installed() -> [NightSky] {
        NightSky.allCases.filter { isInstalled($0) }
    }

    public func preview(for sky: NightSky) async throws -> CGImage {
        let album = sky.album
        let sheet: CGImage
        let cached: CGImage? = lock.withLock { sheetCache[album] }

        if let cached {
            sheet = cached
        } else {
            let fileURL = try await acquire(asset: album.preview)
            guard let decoded = WallpaperRenderer.loadCGImage(from: fileURL) else {
                throw NSError(domain: "MeeqatNightSky", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to decode preview sheet"])
            }
            lock.withLock { sheetCache[album] = decoded }
            sheet = decoded
        }

        let cellW = sheet.width / 5
        let cellH = sheet.height / 2
        let index = album.skies.firstIndex(of: sky) ?? 0
        let rect = CGRect(x: (index % 5) * cellW, y: (index / 5) * cellH, width: cellW, height: cellH)
        guard let cropped = sheet.cropping(to: rect) else {
            throw NSError(domain: "MeeqatNightSky", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to crop preview cell"])
        }
        return cropped
    }

    public func download(sky: NightSky, progress: (@Sendable (Float) -> Void)? = nil) async throws -> URL {
        try await acquire(asset: sky.asset, progress: progress)
    }

    public func remove(sky: NightSky) throws {
        let url = localURL(for: sky.asset)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    private func acquire(asset: SkyAsset, progress: (@Sendable (Float) -> Void)? = nil) async throws -> URL {
        let dest = localURL(for: asset)
        if asset.matches(fileURL: dest) {
            progress?(1.0)
            return dest
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let temp = directory.appendingPathComponent("sky-\(UUID().uuidString).part")
        defer { try? FileManager.default.removeItem(at: temp) }

        try await GitHubReleaseClient.downloadToFile(
            initialUrl: asset.url,
            accept: "application/octet-stream",
            token: nil,
            outURL: temp,
            expectedBytes: asset.bytes
        ) { bytes, _ in
            if asset.bytes > 0 {
                progress?(min(1.0, Float(bytes) / Float(asset.bytes)))
            }
        }
        guard asset.matches(fileURL: temp) else {
            throw GitHubSecurityError.checksumMismatch
        }
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: temp, to: dest)
        return dest
    }
}
