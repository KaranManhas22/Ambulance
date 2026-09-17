import SwiftUI

struct RootView: View {
    @StateObject private var authManager = AuthManager.shared
    
    var body: some View {
        Group {
            if authManager.isAuthenticated {
                switch authManager.currentRole {
                case .driver:
                    DriverHomeScreen()
                case .patient:
                    RideBookingView()
                case .loading:
                    ProgressView("Loading your profile...")
                case .none:
                    NavigationStack {
                        LoginScreen(initialErrorMessage: authManager.authErrorMessage)
                    }
                }
            } else {
                NavigationStack {
                    LoginScreen(initialErrorMessage: authManager.authErrorMessage)
                }
            }
        }
    }
}
