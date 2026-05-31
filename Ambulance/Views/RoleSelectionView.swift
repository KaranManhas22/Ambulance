//
//  SwitchScreen.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import SwiftUI
import FirebaseAuth

struct RoleSelectionView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var isLoggingIn = false
    @State private var errorMessage = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 30) {
                
                Text("Welcome to Ambulance App")
                    .font(.title)
                    .fontWeight(.bold)
                    .padding(.top, 40)
                
                // MARK: - Login Section
                VStack(spacing: 16) {
                    Text("Already have an account?")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    
                    TextField("Email Address", text: $email)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .textInputAutocapitalization(.none)
                        .keyboardType(.emailAddress)
                    
                    SecureField("Password", text: $password)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    
                    if !errorMessage.isEmpty {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                    
                    Button(action: loginUser) {
                        if isLoggingIn {
                            ProgressView().tint(.white)
                        } else {
                            Text("Log In")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .padding(.horizontal, 20)
                
                Divider()
                    .padding(.vertical, 20)
                
                // MARK: - New Registration Section
                Text("New to the app? Choose your role:")
                    .font(.headline)
                    .foregroundColor(.secondary)
                
                HStack(spacing: 20) {
                    NavigationLink(destination: Text("User Registration View Here")) { // Replace with User Registration
                        VStack {
                            Image(systemName: "person.fill")
                                .font(.system(size: 40))
                            Text("I need a Ride")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.secondary.opacity(0.1))
                        .cornerRadius(12)
                    }
                    
                    NavigationLink(destination: DriverRegistrationView()) { // Routes to your Driver Form
                        VStack {
                            Image(systemName: "cross.case.fill")
                                .font(.system(size: 40))
                            Text("I'm a Driver")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal, 20)
                
                Spacer()
            }
            .navigationBarHidden(true)
        }
    }
    
    // Standard Firebase Login
    private func loginUser() {
        guard !email.isEmpty, !password.isEmpty else {
            errorMessage = "Please enter email and password."
            return
        }
        
        isLoggingIn = true
        errorMessage = ""
        
        Auth.auth().signIn(withEmail: email, password: password) { result, error in
            isLoggingIn = false
            if let error = error {
                errorMessage = error.localizedDescription
            }
            // If successful, the AuthManager will automatically detect the state change
            // and the RootView will instantly swap to the Home Screen!
        }
    }
}

#Preview {
    RoleSelectionView()
}
