import Foundation

enum AppConfiguration {
    /// REST and Socket.IO share the same deployment so they cannot drift apart.
    static let serviceURL: URL = {
        let configured = Bundle.main.object(forInfoDictionaryKey: "ServiceBaseURL") as? String
        guard let configured, let url = URL(string: configured),
              url.scheme == "https", url.host != nil else {
            return URL(string: "https://ambulance.deployhub.in")!
        }
        return url
    }()

    static let apiURL = serviceURL.appendingPathComponent("api")
}

enum APIJSON {
    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            let precise = ISO8601DateFormatter()
            precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = precise.date(from: value) ?? ISO8601DateFormatter().date(from: value) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO-8601 date")
        }
        return decoder
    }
}
