import Foundation
import Combine

enum NetworkError: Error, LocalizedError {
    case invalidURL
    case noData
    case decodingError
    case serverError(String)
    case offline
    case timedOut
    case sessionExpired
    
    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid server URL."
        case .noData: return "No data received from server."
        case .decodingError: return "We couldn't load this information. Please try again."
        case .serverError(let msg): return msg
        case .offline: return "We can’t reach RESQ. Check your mobile data or Wi‑Fi and try again."
        case .timedOut: return "RESQ couldn’t reach the service in time. Check your connection and try again."
        case .sessionExpired: return "Your session has expired. Please sign in again."
        }
    }
}

class NetworkManager {
    static let shared = NetworkManager()
    
    private let session: URLSession
    
    // JWTs are device-bound and never persisted in UserDefaults.
    var authToken: String? {
        get { KeychainStore.string(for: "authToken") }
        set { KeychainStore.set(newValue, for: "authToken") }
    }
    
    private init() {
        // One-time migration for users signed in by an older app build.
        if KeychainStore.string(for: "authToken") == nil,
           let legacyToken = UserDefaults.standard.string(forKey: "authToken") {
            KeychainStore.set(legacyToken, for: "authToken")
        }
        UserDefaults.standard.removeObject(forKey: "authToken")
        let configuration = URLSessionConfiguration.default
        configuration.waitsForConnectivity = false
        configuration.allowsExpensiveNetworkAccess = true
        configuration.allowsConstrainedNetworkAccess = true
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 25
        session = URLSession(configuration: configuration)
    }
    
    // Helper to create requests with Auth header
    private func createRequest(path: String, method: String, body: Data? = nil) -> URLRequest? {
        guard let url = URL(string: "\(AppConfiguration.apiURL.absoluteString)\(path)") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if let token = authToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        request.httpBody = body
        return request
    }
    
    func request<T: Decodable>(path: String, method: String = "GET", body: Data? = nil) async throws -> T {
        guard let request = createRequest(path: path, method: method, body: body) else {
            throw NetworkError.invalidURL
        }
        
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost,
                 .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                throw NetworkError.offline
            case .timedOut: throw NetworkError.timedOut
            default: throw error
            }
        }
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.serverError("Invalid response")
        }
        
        if !(200...299).contains(httpResponse.statusCode) {
            if httpResponse.statusCode == 401 && !path.hasPrefix("/auth/") {
                if let currentToken = authToken,
                   request.value(forHTTPHeaderField: "Authorization") == "Bearer \(currentToken)" {
                    AuthManager.shared.sessionExpired()
                }
                throw NetworkError.sessionExpired
            }
            if httpResponse.statusCode >= 500 {
                throw NetworkError.serverError("Service temporarily unavailable. Please try again shortly.")
            }
            if let errorMsg = try? JSONDecoder().decode([String: String].self, from: data), let msg = errorMsg["message"] {
                throw NetworkError.serverError(msg)
            }
            throw NetworkError.serverError("Server error \(httpResponse.statusCode)")
        }
        
        do {
            let decodedData = try APIJSON.decoder().decode(T.self, from: data)
            return decodedData
        } catch {
            throw NetworkError.decodingError
        }
    }
}
