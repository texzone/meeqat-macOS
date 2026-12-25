import Foundation
import SQLite3

public struct OfflineCity: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let name: String
    public let asciiName: String
    public let admin1: String
    public let countryCode: String
    public let latitude: Double
    public let longitude: Double
    public let timeZoneId: String
    public let population: Int

    public init(
        id: Int64,
        name: String,
        asciiName: String,
        admin1: String,
        countryCode: String,
        latitude: Double,
        longitude: Double,
        timeZoneId: String,
        population: Int
    ) {
        self.id = id
        self.name = name
        self.asciiName = asciiName
        self.admin1 = admin1
        self.countryCode = countryCode
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneId = timeZoneId
        self.population = population
    }

    public var displayName: String {
        let trimmedAdmin = admin1.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAdmin.isEmpty,
           trimmedAdmin.caseInsensitiveCompare(name) != .orderedSame,
           ["US", "CA", "AU"].contains(countryCode) {
            return "\(name), \(trimmedAdmin)"
        }
        return "\(name), \(countryCode)"
    }

    public func toLocationConfig(useCurrentLocation: Bool) -> LocationConfig {
        LocationConfig(
            name: displayName,
            latitude: latitude,
            longitude: longitude,
            timeZoneId: timeZoneId,
            useCurrentLocation: useCurrentLocation,
            countryCode: countryCode
        )
    }
}

public final class OfflineCityDatabase: @unchecked Sendable {
    private let lock = NSLock()
    private var db: OpaquePointer?
    private let databaseURL: URL?

    public init(databaseURL: URL? = nil) {
        self.databaseURL = databaseURL ?? MeeqatResources.citiesDatabaseURL()
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    private func ensureOpen() -> OpaquePointer? {
        if let existing = db { return existing }
        guard let url = databaseURL else { return nil }
        var handle: OpaquePointer?
        if sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK {
            db = handle
            return handle
        }
        if let handle { sqlite3_close(handle) }
        return nil
    }

    public func parseCoordinates(_ raw: String) -> (latitude: Double, longitude: Double)? {
        let cleaned = raw
            .replacingOccurrences(of: "°", with: "")
            .replacingOccurrences(of: "˚", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = cleaned.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard parts.count == 2,
              let lat = Double(parts[0]),
              let lon = Double(parts[1]),
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon)
        else { return nil }
        return (lat, lon)
    }

    public func searchCities(query: String, limit: Int = 25) -> [OfflineCity] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return topPopularCities(limit: limit) }

        lock.lock()
        defer { lock.unlock() }
        guard let database = ensureOpen() else { return [] }

        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        let tokens = trimmed
            .components(separatedBy: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",")))
            .map { token in
                String(token.unicodeScalars.filter { allowed.contains($0) })
            }
            .filter { !$0.isEmpty }

        var results: [OfflineCity] = []
        if !tokens.isEmpty {
            let ftsMatch = tokens.map { "\($0)*" }.joined(separator: " ")
            let sql = """
                SELECT c.id, c.name, c.ascii_name, c.admin1, c.country_code, c.lat, c.lon, c.timezone, c.population
                FROM cities_fts f
                JOIN cities c ON c.id = f.docid
                WHERE cities_fts MATCH ?
                ORDER BY c.population DESC
                LIMIT ?
                """
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(database, sql, -1, &stmt, nil) == SQLITE_OK {
                defer { sqlite3_finalize(stmt) }
                sqlite3_bind_text(stmt, 1, (ftsMatch as NSString).utf8String, -1, nil)
                sqlite3_bind_int(stmt, 2, Int32(limit))
                while sqlite3_step(stmt) == SQLITE_ROW {
                    results.append(readCity(stmt))
                }
            }
        }

        if results.isEmpty {
            let likeArg = "%\(trimmed)%"
            let sql = """
                SELECT id, name, ascii_name, admin1, country_code, lat, lon, timezone, population
                FROM cities
                WHERE name LIKE ? OR ascii_name LIKE ? OR admin1 LIKE ?
                ORDER BY population DESC
                LIMIT ?
                """
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(database, sql, -1, &stmt, nil) == SQLITE_OK {
                defer { sqlite3_finalize(stmt) }
                let nsLike = likeArg as NSString
                sqlite3_bind_text(stmt, 1, nsLike.utf8String, -1, nil)
                sqlite3_bind_text(stmt, 2, nsLike.utf8String, -1, nil)
                sqlite3_bind_text(stmt, 3, nsLike.utf8String, -1, nil)
                sqlite3_bind_int(stmt, 4, Int32(limit))
                while sqlite3_step(stmt) == SQLITE_ROW {
                    results.append(readCity(stmt))
                }
            }
        }
        return results
    }

    public func topPopularCities(limit: Int = 20) -> [OfflineCity] {
        lock.lock()
        defer { lock.unlock() }
        guard let database = ensureOpen() else { return [] }

        let sql = """
            SELECT id, name, ascii_name, admin1, country_code, lat, lon, timezone, population
            FROM cities
            ORDER BY population DESC
            LIMIT ?
            """
        var stmt: OpaquePointer?
        var results: [OfflineCity] = []
        if sqlite3_prepare_v2(database, sql, -1, &stmt, nil) == SQLITE_OK {
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int(stmt, 1, Int32(limit))
            while sqlite3_step(stmt) == SQLITE_ROW {
                results.append(readCity(stmt))
            }
        }
        return results
    }

    public func reverseGeocode(
        latitude: Double,
        longitude: Double,
        maxDistanceKm: Double = 120.0
    ) -> OfflineCity? {
        lock.lock()
        defer { lock.unlock() }
        guard let database = ensureOpen() else { return nil }

        let latDelta = maxDistanceKm / 111.0
        let cosLat = max(0.1, cos(latitude * .pi / 180.0))
        let lonDelta = maxDistanceKm / (111.0 * cosLat)

        let sql = """
            SELECT id, name, ascii_name, admin1, country_code, lat, lon, timezone, population
            FROM cities
            WHERE lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?
            """
        var stmt: OpaquePointer?
        var bestCity: OfflineCity?
        var bestDist = Double.greatestFiniteMagnitude
        if sqlite3_prepare_v2(database, sql, -1, &stmt, nil) == SQLITE_OK {
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_double(stmt, 1, latitude - latDelta)
            sqlite3_bind_double(stmt, 2, latitude + latDelta)
            sqlite3_bind_double(stmt, 3, longitude - lonDelta)
            sqlite3_bind_double(stmt, 4, longitude + lonDelta)
            while sqlite3_step(stmt) == SQLITE_ROW {
                let city = readCity(stmt)
                let dist = CalculationMethodOption.haversineMeters(
                    lat1: latitude, lon1: longitude,
                    lat2: city.latitude, lon2: city.longitude
                )
                if dist < bestDist {
                    bestDist = dist
                    bestCity = city
                }
            }
        }
        if let bestCity, bestDist <= maxDistanceKm * 1000.0 {
            return bestCity
        }
        return nil
    }

    public func resolveCoordinateToLocation(
        latitude: Double,
        longitude: Double,
        useCurrentLocation: Bool
    ) -> LocationConfig {
        if let nearest = reverseGeocode(latitude: latitude, longitude: longitude) {
            return LocationConfig(
                name: nearest.displayName,
                latitude: latitude,
                longitude: longitude,
                timeZoneId: nearest.timeZoneId,
                useCurrentLocation: useCurrentLocation,
                countryCode: nearest.countryCode
            )
        }
        return LocationConfig(
            name: String(format: "%.2f°, %.2f°", latitude, longitude),
            latitude: latitude,
            longitude: longitude,
            timeZoneId: TimeZone.current.identifier,
            useCurrentLocation: useCurrentLocation,
            countryCode: nil
        )
    }

    private func readCity(_ stmt: OpaquePointer?) -> OfflineCity {
        func text(_ col: Int32) -> String {
            guard let ptr = sqlite3_column_text(stmt, col) else { return "" }
            return String(cString: ptr)
        }
        return OfflineCity(
            id: sqlite3_column_int64(stmt, 0),
            name: text(1),
            asciiName: text(2),
            admin1: text(3),
            countryCode: text(4),
            latitude: sqlite3_column_double(stmt, 5),
            longitude: sqlite3_column_double(stmt, 6),
            timeZoneId: text(7),
            population: Int(sqlite3_column_int(stmt, 8))
        )
    }
}
