import SwiftUI

struct RootView: View {
    @StateObject private var authManager = AuthManager.shared
    
    var body: some View {
        Group {
            if authManager.isAuthenticated {
                switch authManager.currentRole {
                case .admin:
                    AdminHomeScreen()
                case .driver:
                    DriverHomeScreen()
                case .patient:
                    RideBookingView()
                case .loading:
                    ZStack {
                        AppPageBackground()
                        AppLoadingView(title: "Preparing your account")
                    }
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
        .task(id: authManager.isAuthenticated) {
            guard authManager.isAuthenticated else { return }
            ActivityNotificationService.shared.requestPermissionIfNeeded()
        }
    }
}
