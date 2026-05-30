//
//  AuthManager.isNewUser.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 30/05/26.
//

import SwiftUI

struct RegistrationScreen: View {
    @State private var fullName = ""
    @State private var userRole = "Patient" // Default selection
    
    // Driver-specific fields
    @State private var vehicleNumber = ""
    @State private var ambulanceType = "Basic Life Support"
    let ambulanceTypes = ["Basic Life Support", "Advanced Life Support", "Transport Van"]
    
    // Form Validation
    var isFormValid: Bool {
        if fullName.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        if userRole == "Driver" && vehicleNumber.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        return true
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Complete Profile")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.primary)
                    
                    Text("Just a few details before we get started.")
                        .font(.system(size: 18))
                        .foregroundColor(.secondary)
                }
                .padding(.top, 40)
                .padding(.bottom, 16)
                
                // 1. Name Input
                VStack(alignment: .leading, spacing: 8) {
                    Text("FULL NAME")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.secondary)
                    
                    TextField("Enter your full name", text: $fullName)
                        .font(.system(size: 18, weight: .medium))
                        .frame(height: 60)
                        .padding(.horizontal, 16)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                
                // 2. Role Selector (The core decision)
                VStack(alignment: .leading, spacing: 8) {
                    Text("I AM A...")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 12) {
                        RoleSelectionButton(title: "Patient", icon: "person.fill", isSelected: userRole == "Patient") {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                userRole = "Patient"
                            }
                        }
                        
                        RoleSelectionButton(title: "Driver", icon: "cross.case.fill", isSelected: userRole == "Driver") {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                userRole = "Driver"
                            }
                        }
                    }
                }
                
                // 3. Conditional Driver Fields (Only shows if Driver is selected)
                if userRole == "Driver" {
                    VStack(alignment: .leading, spacing: 24) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("VEHICLE REGISTRATION NUMBER")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.secondary)
                            
                            TextField("e.g. PB 08 AB 1234", text: $vehicleNumber)
                                .font(.system(size: 18, weight: .medium))
                                .frame(height: 60)
                                .padding(.horizontal, 16)
                                .background(Color(.systemGray6))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("AMBULANCE TYPE")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.secondary)
                            
                            Menu {
                                ForEach(ambulanceTypes, id: \.self) { type in
                                    Button(type) { ambulanceType = type }
                                }
                            } label: {
                                HStack {
                                    Text(ambulanceType)
                                        .font(.system(size: 18, weight: .medium))
                                        .foregroundColor(.primary)
                                    Spacer()
                                    Image(systemName: "chevron.up.chevron.down")
                                        .foregroundColor(.secondary)
                                }
                                .frame(height: 60)
                                .padding(.horizontal, 16)
                                .background(Color(.systemGray6))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                        }
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                Spacer(minLength: 40)
                
                // 4. Submit Button
                Button(action: {
                    saveUserToFirestore()
                }) {
                    Text("Create Account")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(isFormValid ? Color.primary : Color.primary.opacity(0.3))
                        .clipShape(Capsule())
                }
                .disabled(!isFormValid)
                .padding(.bottom, 20)
                
            }
            .padding(.horizontal, 24)
        }
    }
    
    // MARK: - Save Logic
    private func saveUserToFirestore() {
        // Here you would call the DriverService or PatientService
        // created in the previous step, passing in the current Firebase UID
        print("Saving \(userRole) profile for \(fullName)...")
    }
}

// Custom sub-view for the modern role selection buttons
struct RoleSelectionButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 28))
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundColor(isSelected ? .white : .primary)
            .frame(maxWidth: .infinity)
            .frame(height: 120)
            .background(isSelected ? Color.primary : Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            // Adds a subtle border when not selected for better contrast
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isSelected ? Color.clear : Color(.systemGray4), lineWidth: 1)
            )
        }
    }
}

//#Preview {
//    RegistrationScreen()
//}
