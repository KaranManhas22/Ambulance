import Foundation
import FirebaseAuth
import FirebaseFirestore
import SwiftUI
import Combine // <-- ADD THIS

// Ensure this block ONLY exists once in your entire project!
enum loginRole {
    case driver
    case user
    case loading
    case none
}

class AuthManager: ObservableObject {
    static let shared = AuthManager()
    
    @Published var currentRole: loginRole = .loading
    @Published var isAuthenticated = false
    
    private let auth = Auth.auth()
    private let db = Firestore.firestore()
    private var authStateHandle: AuthStateDidChangeListenerHandle?
    
    init() {
        // Listen for Firebase Auth state changes\
        
        \\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\
        \
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        \\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\
        \\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\
        authStateHandle = auth.addStateDidChangeListener { [weak self] _, user in
            guard let self = self else { return }
            if let user = user {
                self.isAuthenticated = true
                self.currentRole = .loading
                Task { await self.fetchUserRole(uid: user.uid) }
            } else {
                self.isAuthenticated = false
                self.currentRole = .none
            }
        }
    }
    
    // Check Firestore to see if the UID belongs to a Driver or a User
    func fetchUserRole(uid: String) async {
            do {
                print("🔍 Searching for profile with UID: \(uid)")
                
                // Check Driver
                let driverDoc = try await db.collection("driverRegistration").document(uid).getDocument()
                if driverDoc.exists {
                    print("✅ Driver profile found! Redirecting to Driver Home...")
                    await MainActor.run { self.currentRole = .driver }
                    return
                }
                
                // Check Patient. New registrations are stored in patientRegistration.
                let patientDoc = try await db.collection("patientRegistration").document(uid).getDocument()
                if patientDoc.exists {
                    print("✅ Patient profile found! Redirecting to Map...")
                    await MainActor.run { self.currentRole = .user }
                    return
                }

                // Backward compatibility for older patient documents.
                let userDoc = try await db.collection("users").document(uid).getDocument()
                if userDoc.exists {
                    print("✅ Patient profile found! Redirecting to Map...")
                    await MainActor.run { self.currentRole = .user }
                    return
                }
                
                print("❌ No profile found for this UID in any role collection.")
                await MainActor.run { self.currentRole = .none }
                
            } catch {
                print("🚨 Firestore Error: \(error.localizedDescription)")
                await MainActor.run { self.currentRole = .none }
            }
        }
    
    func signOut() {
        do {
            try auth.signOut()
            self.currentRole = .none
            self.isAuthenticated = false
        } catch {
            print("Error signing out: \(error.localizedDescription)")
        }
    }
}
