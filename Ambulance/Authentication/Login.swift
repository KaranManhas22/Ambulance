////
////  LoginScreen.swift
////  Ambulance
////
//
//import SwiftUI
//
//struct LoginScreen: View {
//    @State private var phoneNumber = ""
//    @FocusState private var isInputActive: Bool
//    
//    // Allows our custom back button to pop the screen
//    @Environment(\.dismiss) private var dismiss
//    
//    var isPhoneNumberValid: Bool {
//        phoneNumber.count == 10
//    }
//
//    var body: some View {
//        VStack(alignment: .leading, spacing: 0) {
//            
//            // 1. Top Bar (Back Button)
//            Button(action: {
//                dismiss() // Triggers the back navigation
//            }) {
//                Image(systemName: "chevron.left")
//                    .font(.system(size: 20, weight: .semibold))
//                    .foregroundColor(.primary)
//                    .frame(width: 44, height: 44) // Standard iOS touch target size
//                    .background(Color(.systemGray6))
//                    .clipShape(Circle())
//            }
//            // Removed top padding so it sits naturally under the dynamic island
//            .padding(.bottom, 16)
//            
//            // 2. Trust Icon
//            Image(systemName: "cross.case.fill")
//                .font(.system(size: 36))
//                .foregroundColor(.red)
//                .padding(.bottom, 16)
//            
//            // 3. Headers
//            Text("Enter your number")
//                .font(.system(size: 34, weight: .bold))
//                .foregroundColor(.primary)
//                .padding(.bottom, 8)
//            
//            Text("We'll send you an OTP to verify your account.")
//                .font(.system(size: 18))
//                .foregroundColor(.secondary)
//                .padding(.bottom, 32)
//            
//            // 4. Input Fields
//            HStack(spacing: 12) {
//                // Country Code Picker
//                Button(action: {}) {
//                    HStack(spacing: 6) {
//                        Text("🇮🇳")
//                            .font(.system(size: 20))
//                        Text("+91")
//                            .font(.system(size: 18, weight: .semibold))
//                            .foregroundColor(.primary)
//                    }
//                    .frame(height: 60)
//                    .padding(.horizontal, 16)
//                    .background(Color(.systemGray6))
//                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
//                }
//                
//                // Phone Number Text Field
//                TextField("00000 00000", text: $phoneNumber)
//                    .font(.system(size: 20, weight: .medium))
//                    .keyboardType(.numberPad)
//                    .focused($isInputActive) // Tracks if keyboard is open
//                    .frame(height: 60)
//                    .padding(.horizontal, 16)
//                    .background(Color(.systemGray6))
//                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
//                    .onChange(of: phoneNumber) { _, newValue in
//                        if newValue.count > 10 {
//                            phoneNumber = String(newValue.prefix(10))
//                        }
//                    }
//                    // A "Done" button right above the number pad
//                    .toolbar {
//                        ToolbarItemGroup(placement: .keyboard) {
//                            Spacer() // Pushes the Done button to the right
//                            Button("Done") {
//                                isInputActive = false // Dismisses keyboard
//                            }
//                            .font(.system(size: 16, weight: .bold))
//                        }
//                    }
//            }
//            .padding(.bottom, 32)
//            
//            // 5. Quick Logins
//            VStack(spacing: 16) {
//                HStack {
//                    VStack { Divider() }
//                    Text("or")
//                        .font(.system(size: 14))
//                        .foregroundColor(.secondary)
//                    VStack { Divider() }
//                }
//                .padding(.bottom, 8)
//                
//                Button(action: {}) {
//                    HStack {
//                        Image(systemName: "applelogo")
//                            .font(.system(size: 20))
//                        Text("Continue with Apple")
//                            .font(.system(size: 16, weight: .semibold))
//                    }
//                    .foregroundColor(.primary)
//                    .frame(maxWidth: .infinity)
//                    .frame(height: 56)
//                    .background(Color(.systemGray6))
//                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
//                }
//                
//                Button(action: {}) {
//                    HStack {
//                        Image(systemName: "globe")
//                            .font(.system(size: 20))
//                        Text("Continue with Google")
//                            .font(.system(size: 16, weight: .semibold))
//                    }
//                    .foregroundColor(.primary)
//                    .frame(maxWidth: .infinity)
//                    .frame(height: 56)
//                    .background(Color(.systemGray6))
//                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
//                }
//            }
//            
//            Spacer()
//            
//            // 6. Legal & Trust Disclaimer
//            Text("By continuing, you agree to our Terms of Service and Privacy Policy.")
//                .font(.system(size: 12))
//                .foregroundColor(.secondary)
//                .multilineTextAlignment(.center)
//                .frame(maxWidth: .infinity)
//                .padding(.bottom, 16)
//            
//            // 7. Dynamic Continue Button / Navigation Link
//            // Ensure you have RideBookingView initialized properly here
//            NavigationLink(destination: RideBookingView()) {
//                Text("Continue")
//                    .font(.system(size: 18, weight: .semibold))
//                    .foregroundColor(.white)
//                    .frame(maxWidth: .infinity)
//                    .frame(height: 60)
//                    .background(isPhoneNumberValid ? Color.primary : Color.primary.opacity(0.3))
//                    .clipShape(Capsule())
//            }
//            .disabled(!isPhoneNumberValid)
//            .padding(.bottom, 10)
//            
//        } // <-- PROPERLY CLOSED VSTACK
//        .padding(.horizontal, 24)
//        // Forces the default Apple back button to hide so it doesn't overlap ours
//        .navigationBarBackButtonHidden(true)
//        // Dismisses the keyboard if the user taps anywhere on the background
//        .onTapGesture {
//            isInputActive = false
//        }
//        .onAppear {
//            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
//                isInputActive = true
//            }
//        }
//    } // <-- PROPERLY CLOSED BODY
//}
//
////#Preview {
////    LoginScreen()
////}


//
//  LoginScreen.swift
//  Ambulance
//

import SwiftUI

// MARK: - Role Definition
enum UserRole: Hashable {
    case admin
    case driver
    case user
}

struct LoginScreen: View {
    @State private var email = ""
    @State private var password = ""
    
    // Navigation State
    @State private var loggedInRole: UserRole? = nil
    @State private var showError = false
    
    @Environment(\.dismiss) private var dismiss

    var isFormValid: Bool {
        !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty
    }

    var body: some View {
        // We use a NavigationStack here to manage the routing to the 3 different panels
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                
                // 1. Top Bar (Back Button)
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 44, height: 44)
                        .background(Color(.systemGray6))
                        .clipShape(Circle())
                }
                .padding(.bottom, 16)
                
                // 2. Trust Icon
                Image(systemName: "cross.case.fill")
                    .font(.system(size: 36))
                    .foregroundColor(.red)
                    .padding(.bottom, 16)
                
                // 3. Headers
                Text("Welcome back")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.primary)
                    .padding(.bottom, 8)
                
                Text("Enter your email and password to continue.")
                    .font(.system(size: 18))
                    .foregroundColor(.secondary)
                    .padding(.bottom, 32)
                
                // 4. Input Fields
                VStack(spacing: 16) {
                    // Email Field
                    TextField("Email address", text: $email)
                        .font(.system(size: 18, weight: .medium))
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .frame(height: 60)
                        .padding(.horizontal, 16)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    
                    // Password Field
                    SecureField("Password", text: $password)
                        .font(.system(size: 18, weight: .medium))
                        .frame(height: 60)
                        .padding(.horizontal, 16)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .padding(.bottom, 16)
                
                // Error Message
                if showError {
                    Text("Invalid email or password.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.red)
                        .padding(.bottom, 16)
                }
                
                Spacer()
                
                // 5. Dynamic Login Button
                Button(action: handleLogin) {
                    Text("Login")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(isFormValid ? Color.primary : Color.primary.opacity(0.3))
                        .clipShape(Capsule())
                }
                .disabled(!isFormValid)
                .padding(.bottom, 10)
                
            }
            .padding(.horizontal, 24)
            .navigationBarBackButtonHidden(true)
            
            // MARK: - The Routing Engine
            // This listens to the loggedInRole variable and pushes the correct screen
            .navigationDestination(item: $loggedInRole) { role in
                switch role {
                case .admin:
                    adminHomeScreen()
                case .driver:
                    DriverRegistrationView()
                case .user:
                    // This is the map screen we built earlier!
                    RideBookingView()
                }
            }
        }
    }
    
    // MARK: - Hardcoded Login Logic
    private func handleLogin() {
        showError = false
        
        let cleanedEmail = email.trimmingCharacters(in: .whitespaces).lowercased()
        
        if cleanedEmail == "admin@gmail.com" && password == "123" {
            loggedInRole = .admin
        } else if cleanedEmail == "driver@gmail.com" && password == "123" {
            loggedInRole = .driver
        } else if cleanedEmail == "user@gmail.com" && password == "123" {
            loggedInRole = .user
        } else {
            showError = true
        }
    }
}

// MARK: - Placeholder Screens
// These ensure your code compiles and the routing works immediately

struct AdminDashboardScreen: View {
    var body: some View {
        VStack {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 60))
                .foregroundColor(.red)
            Text("Admin Dashboard")
                .font(.largeTitle).bold()
            Text("Verify drivers and manage fares here.")
                .foregroundColor(.secondary)
        }
        .navigationBarBackButtonHidden(true)
    }
}

struct DriverDashboardScreen: View {
    var body: some View {
        VStack {
            Image(systemName: "steeringwheel")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            Text("Driver Dashboard")
                .font(.largeTitle).bold()
            Text("Go online to receive ride requests.")
                .foregroundColor(.secondary)
        }
        .navigationBarBackButtonHidden(true)
    }
}

//#Preview {
//    LoginScreen()
//}
