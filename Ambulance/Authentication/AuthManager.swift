import Foundation
import Combine

enum LoginRole: String, Codable {
    case driver
    case patient = "user" // Maps backend 'user' role to iOS 'patient' role
    case loading
    case none
}

struct AuthResponse: Codable {
    let _id: String
    let fullName: String
    let email: String
    let role: String
    let token: String
}

@MainActor
final class AuthManager: ObservableObject {
    static let shared = AuthManager()

    @Published private(set) var currentRole: LoginRole = .loading
    @Published private(set) var isAuthenticated = false
    @Published private(set) var authErrorMessage: String?

    private init() {
        checkExistingSession()
    }

    private func checkExistingSession() {
        if let token = NetworkManager.shared.authToken, 
           let roleStr = UserDefaults.standard.string(forKey: "userRole"),
           let role = LoginRole(rawValue: roleStr) {
            self.isAuthenticated = true
            self.currentRole = role
        } else {
            self.isAuthenticated = false
            self.currentRole = .none
        }
    }

    func saveSession(authData: AuthResponse) {
        NetworkManager.shared.authToken = authData.token
        UserDefaults.standard.set(authData.role, forKey: "userRole")
        UserDefaults.standard.set(authData._id, forKey: "userId")
        
        self.isAuthenticated = true
        self.currentRole = LoginRole(rawValue: authData.role) ?? .patient
        self.authErrorMessage = nil
    }

    func signOut() {
        NetworkManager.shared.authToken = nil
        UserDefaults.standard.removeObject(forKey: "userRole")
        UserDefaults.standard.removeObject(forKey: "userId")
        
        currentRole = .none
        isAuthenticated = false
        authErrorMessage = nil
    }
    
    func registerPatient(profile: UserProfile, password: String) async throws {
        var dict = try JSONEncoder().encode(profile)
        var dictMap = try JSONSerialization.jsonObject(with: dict) as? [String: Any] ?? [:]
        dictMap["password"] = password
        
        let bodyData = try JSONSerialization.data(withJSONObject: dictMap)
        let response: AuthResponse = try await NetworkManager.shared.request(path: "/auth/register/patient", method: "POST", body: bodyData)
        
        await MainActor.run {
            self.saveSession(authData: response)
        }
    }
    
    func registerDriver(profile: DriverProfile, password: String) async throws {
        var dict = try JSONEncoder().encode(profile)
        var dictMap = try JSONSerialization.jsonObject(with: dict) as? [String: Any] ?? [:]
        dictMap["password"] = password
        
        let bodyData = try JSONSerialization.data(withJSONObject: dictMap)
        let response: AuthResponse = try await NetworkManager.shared.request(path: "/auth/register/driver", method: "POST", body: bodyData)
        
        await MainActor.run {
            self.saveSession(authData: response)
        }
    }
}
