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
        "https://github.com/texzone/meeqat-android/releases/download/night-skies-v\(version)/\(name)"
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
            return SkyAsset(name: "stargazing-previews.webp", bytes: 564166, sha256: "ef7f77a7cae38714173a78b5ba7e5526e3171ab696c28f5f1bdbf3fc62afa0af", version: 2)
        case .cosmos:
            return SkyAsset(name: "cosmos-previews.webp", bytes: 543904, sha256: "cf6d94405b813aaa0c7a2e0486d369098e231d2fae4fbd539e4dcec4abcf839a", version: 2)
        case .landscapes:
            return SkyAsset(name: "landscapes-previews.webp", bytes: 526252, sha256: "a10fee3d250a84bf662856294454d2d1f591f864c768d78c2252935677f6a57a", version: 2)
        case .lights:
            return SkyAsset(name: "lights-previews.webp", bytes: 704424, sha256: "683f0c9e9a1ba421853a7cbf856016a61026add8405d483ed507cb070c197bef", version: 2)
        case .dreams:
            return SkyAsset(name: "dreams-previews.webp", bytes: 628230, sha256: "f0c88b366e1ec591d1eeef74b3f89911a78a6a086c6af88bb8d0f48f66a33bce", version: 2)
        case .originals:
            return SkyAsset(name: "previews-hd.webp", bytes: 473946, sha256: "1fad7d5ccdbbe74b6af0f45c680116ae47ecdcdb8a636053dd7d6248dc4b2741", version: 1)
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
        case .forestCanopy: return SkyAsset(name: rawValue, bytes: 4619258, sha256: "0e85396b6f242293e46979ea441066b6e89bc8b85a22c9d85e7edbdc88802584", version: 2)
        case .perseids: return SkyAsset(name: rawValue, bytes: 3808350, sha256: "ffd994adb0c86a913da010a8ffb39db393e66ec48e63a9d22f4e0ba0d7f0eefb", version: 2)
        case .starTrails: return SkyAsset(name: rawValue, bytes: 4319268, sha256: "9bfe4c47c45bde766a088d5900941e770c1239cec986b8d335d37d61401c4fa3", version: 2)
        case .polarNight: return SkyAsset(name: rawValue, bytes: 3067920, sha256: "e89ae8eb09afe23674bbe31410a98e4a9bb484d57adcb84f794a187f9ec2b61d", version: 2)
        case .radioSilence: return SkyAsset(name: rawValue, bytes: 3769022, sha256: "55c5dbdfc9e9fcfcaab992afe43fba8640f213969a1b88817465e74773fcc11e", version: 2)
        case .lightPillars: return SkyAsset(name: rawValue, bytes: 3077314, sha256: "6ddd01c16ac5208631aa2b6e96ea1f84ef76bc0cd81b23240b8420a56afb2ba3", version: 2)
        case .midnightSpires: return SkyAsset(name: rawValue, bytes: 3764586, sha256: "7b60d22ee3132393ab88f85fab71e09b143ad91bf7d05b82bf53dc8f29b5a794", version: 2)
        case .theCrossing: return SkyAsset(name: rawValue, bytes: 4239704, sha256: "87bacf3c8c7d5e5c88f4e941bcb8665693d8d91168f8818ade191b78b6e35aba", version: 2)
        case .hiddenLagoon: return SkyAsset(name: rawValue, bytes: 4027680, sha256: "cf235aa70076b643a25b9ac2cc84c81a7f9c8210b7addbf3afd7647d1b47828c", version: 2)
        case .blueHour: return SkyAsset(name: rawValue, bytes: 2450708, sha256: "701d8a3472b9fbe2d056e4499f71e530d9fcfa2d115df67f6de2366ecad01764", version: 2)
        case .violetDust: return SkyAsset(name: rawValue, bytes: 3621384, sha256: "ebadd9610848aecd51d2b60b5fe1afac7a88749b261b5f76f12e8e839d6c89bd", version: 2)
        case .veilOfStars: return SkyAsset(name: rawValue, bytes: 3980700, sha256: "f6902c76e90414fdbe584913918141bd7ed1fbc6d4d290b37bfe143e45ad0cb5", version: 2)
        case .celestialAtlas: return SkyAsset(name: rawValue, bytes: 4282920, sha256: "b06f46e79f48bf10aa0fa0dd750c9e0bf0d0229aaea41aeddd618d445e0ca514", version: 2)
        case .theRift: return SkyAsset(name: rawValue, bytes: 4686304, sha256: "fbeb743c6eb1c9eb1efe019ffd9ef079b71d8db5c0338698f8cbf05b235d87b1", version: 2)
        case .solarWind: return SkyAsset(name: rawValue, bytes: 3149822, sha256: "fc754ebefa859f471fe1efadcda2a809cf2243915555ee96ae706b5d6955ad57", version: 2)
        case .pillarsOfLight: return SkyAsset(name: rawValue, bytes: 3431832, sha256: "5cd0c3b8365d509656757a30c4684615aa62e3fa8e5e4b2063314dccdcc862f2", version: 2)
        case .stardust: return SkyAsset(name: rawValue, bytes: 3708628, sha256: "75a5f530231c9ee59af1ff88784131930dcfcb008a5c57df6ba6c3e0474df83f", version: 2)
        case .starCluster: return SkyAsset(name: rawValue, bytes: 3373984, sha256: "384dd9fe18b25c7fc953c5979cbe6b6a715c5941a8cf605049fb9c15c1d3ca3a", version: 2)
        case .shootingStar: return SkyAsset(name: rawValue, bytes: 3555880, sha256: "16676c65b5d9109b0d147b3384bef58cc8860e06182494d78926bbc13684fb50", version: 2)
        case .afterglow: return SkyAsset(name: rawValue, bytes: 3559244, sha256: "26ce22b71fef1002fdfdcfea314fa1b0f10b2c89a6d387fb7878e8c8144385b7", version: 2)
        case .violetSummit: return SkyAsset(name: rawValue, bytes: 3050718, sha256: "c1b878c82b47f8c83f5411a39802feb2c22ff0ba4fc57ebacb89ac6e5258023a", version: 2)
        case .blueGlacier: return SkyAsset(name: rawValue, bytes: 2664410, sha256: "247a15cc8e1f8c2fb922516e453fd07d1a8654b7eb324c7005b9bdd0cf7273e7", version: 2)
        case .inkPeaks: return SkyAsset(name: rawValue, bytes: 3983352, sha256: "97a1fbf42fdc4d62734e1032f5081a686d0582f571bec8079a5e2015737e2d66", version: 2)
        case .fireRidge: return SkyAsset(name: rawValue, bytes: 3284416, sha256: "514ce64e9baebcb4ebbe0fc9812cd65a49554cfe2714627cecb5a85acf17a40e", version: 2)
        case .snowPines: return SkyAsset(name: rawValue, bytes: 4575624, sha256: "a6f4c667bde9d2c1848c936a53628aa4096a44ba5c9e6723c00928b5696a30c4", version: 2)
        case .stormPass: return SkyAsset(name: rawValue, bytes: 3039432, sha256: "be92b743dff94f56ac64ff5e47a90e926277fd08eb3f8fa85b6bfc3921a9ec60", version: 2)
        case .stoneArch: return SkyAsset(name: rawValue, bytes: 3254632, sha256: "5f780b489aadd5f15ef97a6998a084469272c4cc907f98a4278eddbff130c6de", version: 2)
        case .silkDunes: return SkyAsset(name: rawValue, bytes: 2668860, sha256: "bda26fb9adc8a0736a0d30ab16a3ac161a43f420dd7742977e50cf39449b65ce", version: 2)
        case .sapphireCurl: return SkyAsset(name: rawValue, bytes: 3694290, sha256: "95ec77967c37def9f29be5d976a3614795dac5060747a36782c816bd1cd5c7a3", version: 2)
        case .thunderhead: return SkyAsset(name: rawValue, bytes: 2775412, sha256: "d7075c00c805e1b6ae42329502480f7a452a84fd0b033d3b28a2726fba584831", version: 2)
        case .azureMosque: return SkyAsset(name: rawValue, bytes: 3345640, sha256: "7ac7fcd92745323e4fc3a54373b3078792489c346e9a3ab24c6690a5ad43e78b", version: 2)
        case .nightTrain: return SkyAsset(name: rawValue, bytes: 3561444, sha256: "e137193d7dadec27b87f7b82ab11b5eb8ec284e765ece63551b64fd4f005eff3", version: 2)
        case .starCourt: return SkyAsset(name: rawValue, bytes: 4259246, sha256: "9462e421439c176b4ea25e3159613e7eb79a73bb878a827fc05427899d7ae897", version: 2)
        case .nightPassage: return SkyAsset(name: rawValue, bytes: 2907582, sha256: "24304f6f373aff4e2de698e79da4fbc2f1bad5433d9b4bb5b30acc550c5d8d50", version: 2)
        case .winterMinaret: return SkyAsset(name: rawValue, bytes: 4217300, sha256: "1b82fe637836efbb02cda43a2080fa3ec77d5476b8c922a0731afb02e38d5da6", version: 2)
        case .lanternValley: return SkyAsset(name: rawValue, bytes: 4157058, sha256: "5ee4f9e65c2c79298ae60b11deb16c69375c50c8a6a1d288b7e6c9319d584467", version: 2)
        case .rainCity: return SkyAsset(name: rawValue, bytes: 3750462, sha256: "94ac4feb6ac50a2a9277dd7228fc509ebef546dec17ce253c97422c7a7761fdf", version: 2)
        case .stormBeacon: return SkyAsset(name: rawValue, bytes: 4067288, sha256: "74427c1dda2988bdf054b2a28585170fb72c2a33a5d56bb2ec969e0edcaeb7d0", version: 2)
        case .lanternDrift: return SkyAsset(name: rawValue, bytes: 3006196, sha256: "7f748fcf11734b722061b85cfdacbc4df7bdc6bdab399799a75459c8ff69c33b", version: 2)
        case .wisteria: return SkyAsset(name: rawValue, bytes: 4262552, sha256: "df9a498234182fe19b4b9347dd16a14062abafe03dc0127d01cd9f03c92ac7c6", version: 2)
        case .starfall: return SkyAsset(name: rawValue, bytes: 4573874, sha256: "ad1e69e15a61a8a9ef31ccce0f41473d54cc34a476de42487538c9fdf10d4c0a", version: 2)
        case .skyGate: return SkyAsset(name: rawValue, bytes: 2862132, sha256: "d82d1d3b26af32f416ac1a544e5b4f2ca3ea55fb084ea70f94b31a635abd6cf4", version: 2)
        case .midnightQuartz: return SkyAsset(name: rawValue, bytes: 4343210, sha256: "75ee7cbb6913fb811bf037e8ee5c1fd2c6b558efdd24cec22cf2c52bac160364", version: 2)
        case .skyRiver: return SkyAsset(name: rawValue, bytes: 3093744, sha256: "0b154e76e911fd712483d0bbdcf4853fae9b3661ab03e3036dde69c3a96b18e6", version: 2)
        case .cloudPalace: return SkyAsset(name: rawValue, bytes: 3404088, sha256: "f2515ba30604d73b976caa39a9753bf905a340a7f73ae80c596990bf6ea86d39", version: 2)
        case .starCaravan: return SkyAsset(name: rawValue, bytes: 3337280, sha256: "885eb8ef4e1b4a6078ef09283c0cf5671447ed9f6419a2515666a367e3ab2da7", version: 2)
        case .violetCurrent: return SkyAsset(name: rawValue, bytes: 2640832, sha256: "c0d2833ba72f6d269fef791fb6ac0aaff0b7247b6c6766690ce828403b97d1b1", version: 2)
        case .skyIslands: return SkyAsset(name: rawValue, bytes: 3479744, sha256: "80a7cd44a6ccb19ffa87604e270c49c06025edcd855505f22998a8af5581ae6a", version: 2)
        case .crystalLibrary: return SkyAsset(name: rawValue, bytes: 4403370, sha256: "9f24cc3f986e02c7a14ece479390a20a06248bf8cf3ab2d9560f5e306629afd8", version: 2)
        case .cloudFalls: return SkyAsset(name: rawValue, bytes: 3707012, sha256: "6e6d0dfd0ad25ee0513e9951220a088aceefc8d93edf7ec2a2554e63e5070b9a", version: 2)
        case .aurora: return SkyAsset(name: rawValue, bytes: 2530564, sha256: "1cc1f9573d147a3f9640221e8c756a866c98221ee7428347bcbb955fe20fb627", version: 1)
        case .eclipse: return SkyAsset(name: rawValue, bytes: 1791960, sha256: "1d6039ce2f0c81922692e6abc9722f4406300391a5cf677d7042fbd322d667ca", version: 1)
        case .dunes: return SkyAsset(name: rawValue, bytes: 2773870, sha256: "da5a240db8fa7b943b12e8927036fccd6e88a1cbdd2a414477273816ed744ea3", version: 1)
        case .sanctuary: return SkyAsset(name: rawValue, bytes: 3295388, sha256: "048288fc7660acec0abaa13719708b23f9ffe5714f5447c83121ff10c0299dfb", version: 1)
        case .andromeda: return SkyAsset(name: rawValue, bytes: 2656344, sha256: "cf275a49d1f35f525f7a9c748d0acd8e94ca355bbb926ad2c621f68e9c5bf563", version: 1)
        case .earthrise: return SkyAsset(name: rawValue, bytes: 2358794, sha256: "c0db521c5525f8ea63e14f4dfe1cbd617419f4736d60ce68a43de6f1fe690981", version: 1)
        case .nebula: return SkyAsset(name: rawValue, bytes: 2678348, sha256: "4277c1697a07fd0594fd5258fdc1f745559fd834ae26f8739950945ef086dc6c", version: 1)
        case .comet: return SkyAsset(name: rawValue, bytes: 2621232, sha256: "4d7b09e704813c394a28f8bf44be271baad5c509d31f7ad77851ce071766f654", version: 1)
        case .rings: return SkyAsset(name: rawValue, bytes: 1993726, sha256: "c1bcfc666501ffefd5a185fbf8c5fdc89bf9c34cfa27b4ae67f43ceb5f02ae3e", version: 1)
        case .tide: return SkyAsset(name: rawValue, bytes: 3199916, sha256: "1392425e9262c4edec05769dc4254b501d42a1b9460956aa3f83a6abd7b4f930", version: 1)
        }
    }

    public static func fromAssetName(_ name: String?) -> NightSky? {
        guard let name else { return nil }
        return allCases.first { $0.asset.name == name || $0.asset.name.replacingOccurrences(of: "-hd.webp", with: ".webp") == name }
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

    public func installed() -> [NightSky] {
        NightSky.allCases.filter { $0.asset.matches(fileURL: localURL(for: $0.asset)) }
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
