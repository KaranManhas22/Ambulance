//
//  LoginScreen.swift
//  Ambulance
//

import SwiftUI

struct LoginScreen: View {
    @State private var phoneNumber = ""
    @FocusState private var isInputActive: Bool
    
    // Allows our custom back button to pop the screen
    @Environment(\.dismiss) private var dismiss
    
    var isPhoneNumberValid: Bool {
        phoneNumber.count == 10
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            
            // 1. Top Bar (Back Button)
            Button(action: {
                dismiss() // Triggers the back navigation
            }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 44, height: 44) // Standard iOS touch target size
                    .background(Color(.systemGray6))
                    .clipShape(Circle())
            }
            // Removed top padding so it sits naturally under the dynamic island
            .padding(.bottom, 16)
            
            // 2. Trust Icon
            Image(systemName: "cross.case.fill")
                .font(.system(size: 36))
                .foregroundColor(.red)
                .padding(.bottom, 16)
            
            // 3. Headers
            Text("Enter your number")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(.primary)
                .padding(.bottom, 8)
            
            Text("We'll send you an OTP to verify your account.")
                .font(.system(size: 18))
                .foregroundColor(.secondary)
                .padding(.bottom, 32)
            
            // 4. Input Fields
            HStack(spacing: 12) {
                // Country Code Picker
                Button(action: {}) {
                    HStack(spacing: 6) {
                        Text("🇮🇳")
                            .font(.system(size: 20))
                        Text("+91")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                    .frame(height: 60)
                    .padding(.horizontal, 16)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                
                // Phone Number Text Field
                TextField("00000 00000", text: $phoneNumber)
                    .font(.system(size: 20, weight: .medium))
                    .keyboardType(.numberPad)
                    .focused($isInputActive) // Tracks if keyboard is open
                    .frame(height: 60)
                    .padding(.horizontal, 16)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .onChange(of: phoneNumber) { _, newValue in
                        if newValue.count > 10 {
                            phoneNumber = String(newValue.prefix(10))
                        }
                    }
                    // A "Done" button right above the number pad
                    .toolbar {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer() // Pushes the Done button to the right
                            Button("Done") {
                                isInputActive = false // Dismisses keyboard
                            }
                            .font(.system(size: 16, weight: .bold))
                        }
                    }
            }
            .padding(.bottom, 32)
            
            // 5. Quick Logins
            VStack(spacing: 16) {
                HStack {
                    VStack { Divider() }
                    Text("or")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                    VStack { Divider() }
                }
                .padding(.bottom, 8)
                
                Button(action: {}) {
                    HStack {
                        Image(systemName: "applelogo")
                            .font(.system(size: 20))
                        Text("Continue with Apple")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                
                Button(action: {}) {
                    HStack {
                        Image(systemName: "globe")
                            .font(.system(size: 20))
                        Text("Continue with Google")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            
            Spacer()
            
            // 6. Legal & Trust Disclaimer
            Text("By continuing, you agree to our Terms of Service and Privacy Policy.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 16)
            
            // 7. Dynamic Continue Button / Navigation Link
            // Ensure you have RideBookingView initialized properly here
            NavigationLink(destination: RideBookingView()) {
                Text("Continue")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .background(isPhoneNumberValid ? Color.primary : Color.primary.opacity(0.3))
                    .clipShape(Capsule())
            }
            .disabled(!isPhoneNumberValid)
            .padding(.bottom, 10)
            
        } // <-- PROPERLY CLOSED VSTACK
        .padding(.horizontal, 24)
        // Forces the default Apple back button to hide so it doesn't overlap ours
        .navigationBarBackButtonHidden(true)
        // Dismisses the keyboard if the user taps anywhere on the background
        .onTapGesture {
            isInputActive = false
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isInputActive = true
            }
        }
    } // <-- PROPERLY CLOSED BODY
}

//#Preview {
//    LoginScreen()
//}
