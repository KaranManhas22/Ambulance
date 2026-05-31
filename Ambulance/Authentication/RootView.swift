import SwiftUI

struct RootView: View {
    @StateObject private var authManager = AuthManager.shared
    
    var body: some View {
        Group {
            if authManager.isAuthenticated {
                switch authManager.currentRole {
                case .driver:
                    DriverHomeScreen()
                case .user:
                    RideBookingView()
                case .loading:
                    ProgressView("Loading your profile...")
                case .none:
                    // Failsafe if role isn't found
                    NavigationStack { LoginScreen() }
                }
            } else {
                // Not logged in? Go straight to Login!
                NavigationStack {
                    LoginScreen()
                }
            }
        }
    }
}
