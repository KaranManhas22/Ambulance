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
import FirebaseAuth
// MARK: - Role Definition
enum UserRole: Hashable {
    case admin
    case driver
    case user
}

struct LoginScreen: View {
    @State private var email = ""
    @State private var password = ""
    
    // Auth States
    @State private var isLoggingIn = false
    @State private var errorMessage = ""
    
    // Popup & Navigation States
    @State private var showingRolePopup = false
    @State private var navigateToDriverRegistration = false
    @State private var navigateToUserRegistration = false
    
    @FocusState private var isInputActive: Bool
    @Environment(\.dismiss) private var dismiss
    
    var isFormValid: Bool {
        !email.isEmpty && password.count >= 6
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 20)
            
//            // 1. Back Button
//            Button(action: {
//                dismiss()
//            }) {
//                Image(systemName: "chevron.left")
//                    .font(.system(size: 20, weight: .semibold))
//                    .foregroundColor(.primary)
//                    .frame(width: 44, height: 44)
//                    .background(Color(.systemGray6))
//                    .clipShape(Circle())
//            }
//            .padding(.top, 10)
//            .padding(.bottom, 24)
//            
            // 2. Trust Icon (Medical Briefcase)
            Image(systemName: "cross.case.fill")
                .font(.system(size: 36))
                .foregroundColor(.red)
                .padding(.bottom, 16)
            
            // 3. Headers
            Text("Welcome back")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(.primary)
                .padding(.bottom, 8)
            
            Text("Enter your credentials to access\nyour account.")
                .font(.system(size: 18))
                .foregroundColor(.secondary)
                .padding(.bottom, 32)
            
            // 4. Input Fields
            VStack(spacing: 16) {
                // Email
                HStack(spacing: 12) {
                    Image(systemName: "envelope.fill")
                        .foregroundColor(Color(.systemGray3))
                        .frame(width: 24)
                    
                    TextField("Email Address", text: $email)
                        .font(.system(size: 16, weight: .medium))
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.none)
                        .autocorrectionDisabled()
                        .focused($isInputActive)
                }
                .frame(height: 56)
                .padding(.horizontal, 16)
                .background(Color(.systemGray6))
                .cornerRadius(16)
                
                // Password
                HStack(spacing: 12) {
                    Image(systemName: "lock.fill")
                        .foregroundColor(Color(.systemGray3))
                        .frame(width: 24)
                    
                    SecureField("Password", text: $password)
                        .font(.system(size: 16, weight: .medium))
                        .textInputAutocapitalization(.none)
                        .autocorrectionDisabled()
                }
                .frame(height: 56)
                .padding(.horizontal, 16)
                .background(Color(.systemGray6))
                .cornerRadius(16)
            }
            .padding(.bottom, 24)
            
            // 5. ERROR VIEW
            if !errorMessage.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(errorMessage)
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundColor(.red)
                .padding(.bottom, 16)
                .transition(.opacity)
            }
            
            // 6. Social Login Section
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.25))
                        .frame(height: 1)
                    Text("or")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                    Rectangle()
                        .fill(Color.secondary.opacity(0.25))
                        .frame(height: 1)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                
                Button(action: {}) {
                    HStack {
                        Image(systemName: "applelogo")
                            .font(.system(size: 20))
                        Text("Continue with Apple")
                            .font(.system(size: 16, weight: .bold))
                    }
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color(.systemGray6))
                    .cornerRadius(16)
                }
                
                Button(action: {}) {
                    HStack {
                        Image(systemName: "globe") // Placeholder for Google Icon
                            .font(.system(size: 20))
                        Text("Continue with Google")
                            .font(.system(size: 16, weight: .bold))
                    }
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color(.systemGray6))
                    .cornerRadius(16)
                }
            }
            .padding(.bottom, 32)
            
            // 7. Log In Button
            Button(action: {
                loginUser()
            }) {
                HStack {
                    if isLoggingIn {
                        ProgressView().tint(.white)
                    } else {
                        Text("Log In")
                    }
                }
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(isFormValid ? .white : .secondary)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                // Colors match your screenshot: dark gray when disabled, black/primary when active
                .background(isFormValid ? Color.primary : Color(.systemGray4))
                .cornerRadius(28) // Pill shape
            }
            .disabled(!isFormValid || isLoggingIn)
            
            // 8. Footer (Sign Up Popup Trigger)
            HStack(spacing: 4) {
                Spacer()
                Text("Don't have an account?")
                    .foregroundColor(.secondary)
                Button(action: {
                    showingRolePopup = true
                }) {
                    Text("Sign Up")
                        .fontWeight(.bold)
                        .foregroundColor(.blue)
                }
                Spacer()
            }
            .padding(.top, 28)
            .padding(.bottom, 16)
            
            Spacer(minLength: 20)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .navigationBarHidden(true)
        .navigationDestination(isPresented: $navigateToDriverRegistration) {
            DriverRegistrationView()
        }
        .navigationDestination(isPresented: $navigateToUserRegistration) {
            UserRegistrationView()
        }
        .onTapGesture {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
        // MARK: - The Role Selection Popup
        .confirmationDialog("Choose your account type", isPresented: $showingRolePopup, titleVisibility: .visible) {
            
            Button("I am a Driver") {
                navigateToDriverRegistration = true
            }
            
            Button("I need a Ride (Patient/User)") {
                navigateToUserRegistration = true
            }
            
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Select how you want to use the app to continue registration.")
        }
    }
    
    // MARK: - Firebase Login Function
    private func loginUser() {
        errorMessage = ""
        isLoggingIn = true
        
        Auth.auth().signIn(withEmail: email, password: password) { result, error in
            isLoggingIn = false
            
            if let error = error {
                withAnimation {
                    errorMessage = error.localizedDescription
                }
                return
            }
            // Success! AuthManager automatically routes the user to the correct Home Screen.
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
