import CryptoKit
import Foundation

public struct SemVer: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let preRelease: String?

    public init(major: Int, minor: Int, patch: Int, preRelease: String? = nil) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.preRelease = preRelease
    }

    public var description: String {
        if let preRelease { return "\(major).\(minor).\(patch)-\(preRelease)" }
        return "\(major).\(minor).\(patch)"
    }

    public static func < (lhs: SemVer, rhs: SemVer) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        switch (lhs.preRelease, rhs.preRelease) {
        case (nil, nil): return false
        case (nil, .some): return false // stable > pre-release
        case (.some, nil): return true
        case (.some(let a), .some(let b)): return a < b
        }
    }

    public static func parse(_ raw: String) -> SemVer? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^[vV]?(\d+)\.(\d+)(?:\.(\d+))?(?:-([0-9A-Za-z.-]+))?(?:\+.*)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed))
        else { return nil }

        func group(_ idx: Int) -> String? {
            let range = match.range(at: idx)
            guard range.location != NSNotFound, let r = Range(range, in: trimmed) else { return nil }
            return String(trimmed[r])
        }

        guard let majStr = group(1), let maj = Int(majStr),
              let minStr = group(2), let min = Int(minStr)
        else { return nil }
        let patch = group(3).flatMap(Int.init) ?? 0
        let pre = group(4).flatMap { $0.isEmpty ? nil : $0 }
        return SemVer(major: maj, minor: min, patch: patch, preRelease: pre)
    }

    public static func isNewer(candidateTag: String, currentVersion: String) -> Bool {
        guard let cand = parse(candidateTag), let curr = parse(currentVersion) else { return false }
        return cand > curr
    }
}

public struct ReleaseAsset: Hashable, Codable, Sendable {
    public let name: String
    public let sizeBytes: Int64
    public let browserDownloadUrl: String
    public let apiUrl: String

    public init(name: String, sizeBytes: Int64, browserDownloadUrl: String, apiUrl: String) {
        self.name = name
        self.sizeBytes = sizeBytes
        self.browserDownloadUrl = browserDownloadUrl
        self.apiUrl = apiUrl
    }
}

public struct GitHubReleaseInfo: Hashable, Codable, Sendable {
    public let tagName: String
    public let name: String
    public let body: String
    public let publishedAt: String
    public let macAsset: ReleaseAsset?
    public let sha256Asset: ReleaseAsset?

    public init(tagName: String, name: String, body: String, publishedAt: String, macAsset: ReleaseAsset?, sha256Asset: ReleaseAsset?) {
        self.tagName = tagName
        self.name = name
        self.body = body
        self.publishedAt = publishedAt
        self.macAsset = macAsset
        self.sha256Asset = sha256Asset
    }
}

public enum UpdateCheckOutcome: Sendable {
    case updateAvailable(GitHubReleaseInfo)
    case upToDate(currentVersion: String, latestTag: String)
    case error(message: String, httpCode: Int? = nil, isPermanent: Bool = false)
}

public enum GitHubSecurityError: Error, LocalizedError {
    case blockedScheme(String)
    case blockedUserInfo
    case blockedPort(Int)
    case blockedHost(String)
    case invalidURL(String)
    case httpStatus(Int)
    case checksumMismatch
    case missingAsset

    public var errorDescription: String? {
        switch self {
        case .blockedScheme(let s): return "Blocked non-HTTPS URL scheme: \(s)"
        case .blockedUserInfo: return "Blocked URL containing userInfo credentials"
        case .blockedPort(let p): return "Blocked non-443 HTTPS port: \(p)"
        case .blockedHost(let h): return "Blocked non-allowlisted host: \(h)"
        case .invalidURL(let u): return "Invalid URL: \(u)"
        case .httpStatus(let c): return "GitHub returned HTTP \(c)"
        case .checksumMismatch: return "SHA-256 checksum mismatch"
        case .missingAsset: return "Release has no downloadable macOS archive"
        }
    }
}

/// Isolated HTTPS-only GitHub Releases client.
/// Strictly allowlists official GitHub hosts and verifies redirects manually.
public enum GitHubReleaseClient {
    public static let defaultRepo = "texzone/meeqat-macOS"
    public static let appVersion = "1.0.26"

    public static let allowedHosts: Set<String> = [
        "api.github.com",
        "github.com",
        "objects.githubusercontent.com",
        "release-assets.githubusercontent.com",
    ]

    public static func isValidRepoSlug(_ repo: String) -> Bool {
        let trimmed = repo.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(of: #"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$"#, options: .regularExpression) != nil
    }

    public static func validateAllowedHttpsUrl(_ rawUrl: String) throws -> URL {
        guard let url = URL(string: rawUrl), let comps = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            throw GitHubSecurityError.invalidURL(rawUrl)
        }
        let scheme = (comps.scheme ?? "").lowercased()
        guard scheme == "https" else {
            throw GitHubSecurityError.blockedScheme(scheme)
        }
        if !(comps.user?.isEmpty ?? true) || !(comps.password?.isEmpty ?? true) {
            throw GitHubSecurityError.blockedUserInfo
        }
        if let port = comps.port, port != 443 {
            throw GitHubSecurityError.blockedPort(port)
        }
        let host = (comps.host ?? "").lowercased()
        guard allowedHosts.contains(host) else {
            throw GitHubSecurityError.blockedHost(host)
        }
        return url
    }

    public static func parseReleaseJson(_ jsonText: String) throws -> GitHubReleaseInfo {
        guard let data = jsonText.data(using: .utf8),
              let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            throw NSError(domain: "MeeqatUpdater", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid JSON"])
        }
        let tag = (obj["tag_name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let rawName = (obj["name"] as? String ?? tag).trimmingCharacters(in: .whitespacesAndNewlines)
        let name = rawName.isEmpty ? tag : rawName
        let body = obj["body"] as? String ?? ""
        let publishedAt = obj["published_at"] as? String ?? ""

        let assetsArr = obj["assets"] as? [[String: Any]] ?? []
        let assets: [ReleaseAsset] = assetsArr.map { a in
            ReleaseAsset(
                name: a["name"] as? String ?? "",
                sizeBytes: (a["size"] as? NSNumber)?.int64Value ?? -1,
                browserDownloadUrl: a["browser_download_url"] as? String ?? "",
                apiUrl: a["url"] as? String ?? ""
            )
        }

        let macAsset = assets.first {
            let lower = $0.name.lowercased()
            return lower.hasSuffix(".dmg") || lower.hasSuffix(".zip") || lower.hasSuffix(".pkg")
        }
        let shaAsset: ReleaseAsset? = macAsset.flatMap { primary in
            assets.first {
                $0.name.caseInsensitiveCompare("\(primary.name).sha256") == .orderedSame
                    || $0.name.lowercased().hasSuffix(".sha256")
            }
        }
        return GitHubReleaseInfo(
            tagName: tag, name: name, body: body, publishedAt: publishedAt,
            macAsset: macAsset, sha256Asset: shaAsset
        )
    }

    public static func resolveAssetDownloadTarget(asset: ReleaseAsset, token: String?) -> (url: String, accept: String) {
        if let token, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !asset.apiUrl.isEmpty {
            return (asset.apiUrl, "application/octet-stream")
        }
        return (asset.browserDownloadUrl, "application/octet-stream")
    }

    public static func parseSha256Text(_ raw: String) -> String? {
        guard let range = raw.range(of: #"\b[0-9a-fA-F]{64}\b"#, options: .regularExpression) else { return nil }
        return String(raw[range]).lowercased()
    }

    public static func computeSha256(fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = handle.readData(ofLength: 64 * 1024)
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public static func checkLatestRelease(
        repo: String = defaultRepo,
        currentVersion: String = appVersion,
        token: String?
    ) async -> UpdateCheckOutcome {
        let cleaned = repo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidRepoSlug(cleaned) else {
            return .error(message: "Invalid GitHub repository format.", isPermanent: true)
        }
        do {
            let urlStr = "https://api.github.com/repos/\(cleaned)/releases/latest"
            let data = try await fetchData(initialUrl: urlStr, accept: "application/vnd.github+json", token: token)
            guard let json = String(data: data, encoding: .utf8) else {
                return .error(message: "Invalid response encoding")
            }
            let info = try parseReleaseJson(json)
            if info.tagName.isEmpty {
                return .error(message: "Latest release has no tag name.", isPermanent: true)
            }
            if SemVer.isNewer(candidateTag: info.tagName, currentVersion: currentVersion) {
                return .updateAvailable(info)
            }
            return .upToDate(currentVersion: currentVersion, latestTag: info.tagName)
        } catch let secErr as GitHubSecurityError {
            if case .httpStatus(let code) = secErr {
                return .error(message: secErr.localizedDescription, httpCode: code, isPermanent: [400, 401, 403, 404, 422].contains(code))
            }
            return .error(message: secErr.localizedDescription)
        } catch {
            return .error(message: error.localizedDescription)
        }
    }

    public static func downloadToFile(
        initialUrl: String,
        accept: String = "application/octet-stream",
        token: String? = nil,
        outURL: URL,
        expectedBytes: Int64? = nil,
        onProgress: (@Sendable (Int64, Int64) -> Void)? = nil
    ) async throws {
        let delegate = AllowlistRedirectDelegate()
        let session = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        let url = try validateAllowedHttpsUrl(initialUrl)
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.setValue("Meeqat-macOS-Updater", forHTTPHeaderField: "User-Agent")
        req.setValue(accept, forHTTPHeaderField: "Accept")
        if let token, !token.isEmpty, url.host?.lowercased() == "api.github.com" {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (bytes, response) = try await session.bytes(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw GitHubSecurityError.invalidURL(initialUrl)
        }
        guard (200...299).contains(http.statusCode) else {
            throw GitHubSecurityError.httpStatus(http.statusCode)
        }
        let total = http.expectedContentLength > 0 ? http.expectedContentLength : (expectedBytes ?? -1)
        try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: outURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: outURL)
        defer { try? handle.close() }

        var buffer = Data()
        buffer.reserveCapacity(32 * 1024)
        var downloaded: Int64 = 0
        for try await byte in bytes {
            buffer.append(byte)
            if buffer.count >= 32 * 1024 {
                handle.write(buffer)
                downloaded += Int64(buffer.count)
                buffer.removeAll(keepingCapacity: true)
                onProgress?(downloaded, total)
            }
        }
        if !buffer.isEmpty {
            handle.write(buffer)
            downloaded += Int64(buffer.count)
            onProgress?(downloaded, total)
        }
    }

    public static func fetchData(initialUrl: String, accept: String, token: String?) async throws -> Data {
        let delegate = AllowlistRedirectDelegate()
        let session = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        let url = try validateAllowedHttpsUrl(initialUrl)
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.setValue("Meeqat-macOS-Updater", forHTTPHeaderField: "User-Agent")
        req.setValue(accept, forHTTPHeaderField: "Accept")
        if let token, !token.isEmpty, url.host?.lowercased() == "api.github.com" {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw GitHubSecurityError.invalidURL(initialUrl)
        }
        guard (200...299).contains(http.statusCode) else {
            throw GitHubSecurityError.httpStatus(http.statusCode)
        }
        return data
    }
}

private final class AllowlistRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let urlStr = request.url?.absoluteString,
              (try? GitHubReleaseClient.validateAllowedHttpsUrl(urlStr)) != nil
        else {
            completionHandler(nil)
            return
        }
        var sanitized = request
        if request.url?.host?.lowercased() != "api.github.com" {
            sanitized.setValue(nil, forHTTPHeaderField: "Authorization")
        }
        completionHandler(sanitized)
    }
}
