import Foundation
import Combine

enum NetworkError: Error, LocalizedError {
    case invalidURL
    case noData
    case decodingError
    case serverError(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid server URL."
        case .noData: return "No data received from server."
        case .decodingError: return "Failed to decode server response."
        case .serverError(let msg): return msg
        }
    }
}

class NetworkManager {
    static let shared = NetworkManager()
    
    // Use localhost for simulator testing. Change to your live server IP later.
    private let baseURL = "https://ambulance.deployhub.in/api"
    
    // Store JWT token securely (UserDefaults for now, Keychain recommended for production)
    var authToken: String? {
        get { UserDefaults.standard.string(forKey: "authToken") }
        set { UserDefaults.standard.set(newValue, forKey: "authToken") }
    }
    
    private init() {}
    
    // Helper to create requests with Auth header
    private func createRequest(path: String, method: String, body: Data? = nil) -> URLRequest? {
        guard let url = URL(string: "\(baseURL)\(path)") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = method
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
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.serverError("Invalid response")
        }
        
        if !(200...299).contains(httpResponse.statusCode) {
            if let errorMsg = try? JSONDecoder().decode([String: String].self, from: data), let msg = errorMsg["message"] {
                throw NetworkError.serverError(msg)
            }
            throw NetworkError.serverError("Server error \(httpResponse.statusCode)")
        }
        
        do {
            let decodedData = try JSONDecoder().decode(T.self, from: data)
            return decodedData
        } catch {
            throw NetworkError.decodingError
        }
    }
}
