//
//  LoginScreen.swift
//  Ambulance
//

import SwiftUI

struct LoginScreen: View {
    @State private var phoneNumber = ""
    @FocusState private var isInputActive: Bool
    
    // Limits input to 10 digits
    var isPhoneNumberValid: Bool {
        phoneNumber.count == 10
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            
            // 1. Top Bar (Back Button)
            Button(action: {
                // Back action
            }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 50, height: 50)
                    .background(Color(.systemGray6))
                    .clipShape(Circle())
            }
            .padding(.top, 60)
            
            // 2. Trust Icon (New Feature)
            Image(systemName: "cross.case.fill")
                .font(.system(size: 36))
                .foregroundColor(.red)
                .padding(.top, 30)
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
                Button(action: {
                    // Action to change country code
                }) {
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
                    .focused($isInputActive)
                    .frame(height: 60)
                    .padding(.horizontal, 16)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .onChange(of: phoneNumber) { _, newValue in
                        // Prevent entering more than 10 digits
                        if newValue.count > 10 {
                            phoneNumber = String(newValue.prefix(10))
                        }
                    }
            }
            .padding(.bottom, 32)
            
            // 5. Quick Logins (New Feature for Speed)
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
                        // Assuming you add a Google logo asset later, using a globe as placeholder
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
            
            // 6. Legal & Trust Disclaimer (New Feature)
            Text("By continuing, you agree to our Terms of Service and Privacy Policy.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 16)
            
            // 7. Dynamic Continue Button
            Button(action: {
                // Trigger OTP send
            }) {
                Text("Continue")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    // Changes color based on whether 10 digits are entered
                    .background(isPhoneNumberValid ? Color.primary : Color.primary.opacity(0.3))
                    .clipShape(Capsule())
            }
            .disabled(!isPhoneNumberValid)
            .padding(.bottom, 10)
            
        }
        .padding(.horizontal, 24)
        .onAppear {
            // Automatically pulls up the keyboard for instant typing
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isInputActive = true
            }
        }
    }
}

#Preview {
    LoginScreen()
}
