import Foundation
import OSLog

/// Share links of the form `dpscalculator://build?d=<base64url of the build's JSON>`.
nonisolated enum BuildLink {
    static let scheme = "dpscalculator"
    static let host = "build"
    static let dataParameter = "d"
    static let currentVersion = 1

    struct EncodingError: Error {}

    private struct Payload: Codable {
        let version: Int
        let build: Build
    }

    private struct VersionProbe: Decodable {
        let version: Int
    }

    static func url(for build: Build) throws -> URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        // A value typed beyond Double's range is infinite, which JSON numbers can't hold. It is
        // shared as a string and shows up as an invalid input after the import.
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan"
        )
        let data = try encoder.encode(Payload(version: currentVersion, build: build))
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.queryItems = [URLQueryItem(name: dataParameter, value: Base64URL.encode(data))]
        guard let url = components.url else { throw EncodingError() }
        return url
    }

    static func isBuildLink(_ url: URL) -> Bool {
        url.scheme?.lowercased() == scheme && url.host()?.lowercased() == host
    }

    static func build(from url: URL) throws(BuildImportError) -> Build {
        guard isBuildLink(url) else { throw .notALink }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let encoded = components.queryItems?.first(where: { $0.name == dataParameter })?.value,
              let data = Base64URL.decode(encoded)
        else { throw .unreadableData }

        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan"
        )
        do {
            let version = try decoder.decode(VersionProbe.self, from: data).version
            guard version <= currentVersion else { throw BuildImportError.newerVersion }
            return try decoder.decode(Payload.self, from: data).build
        } catch let error as BuildImportError {
            throw error
        } catch {
            BuildImporter.logger.error("Share link data is unreadable: \(error.localizedDescription, privacy: .public)")
            throw .unreadableData
        }
    }
}

/// Base64 in the URL-safe alphabet without padding (RFC 4648 §5).
nonisolated enum Base64URL {
    static func encode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// Accepts both the URL-safe and the standard alphabet, with or without padding, and
    /// percent-escaped text as pasted from a browser.
    static func decode(_ text: String) -> Data? {
        guard let unescaped = text.removingPercentEncoding else { return nil }
        var base64 = unescaped
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
            .replacingOccurrences(of: "=", with: "")
        guard !base64.isEmpty, base64.count % 4 != 1 else { return nil }
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return Data(base64Encoded: base64)
    }
}
