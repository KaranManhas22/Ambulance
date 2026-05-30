//
//  AuthManager.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 30/05/26.
//
import Foundation
import Combine
import FirebaseAuth
import FirebaseFirestore

@MainActor
class AuthManager: ObservableObject {
    @Published var verificationId: String?
    @Published var isAuthenticated = false
    @Published var isNewUser = false
    
    // 1. Send the OTP to the user's phone
    func sendOTP(to phoneNumber: String) async throws {
        // Firebase automatically handles the reCAPTCHA verification in the background
        let id = try await PhoneAuthProvider.provider().verifyPhoneNumber(phoneNumber, uiDelegate: nil)
        self.verificationId = id
    }
    
    // 2. Verify the code they typed in
    func verifyOTP(code: String) async throws {
        guard let verificationId = verificationId else { return }
        
        let credential = PhoneAuthProvider.provider().credential(
            withVerificationID: verificationId,
            verificationCode: code
        )
        
        // Sign in with the credential
        let authResult = try await Auth.auth().signIn(with: credential)
        let uid = authResult.user.uid
        
        // 3. Check if user exists in Firestore
        try await checkUserExists(uid: uid)
    }
    
    // 4. The Routing Logic: Does this user exist?
    private func checkUserExists(uid: String) async throws {
        let db = Firestore.firestore()
        
        // Check both collections (Users and Drivers)
        let patientDoc = try await db.collection("patients").document(uid).getDocument()
        let driverDoc = try await db.collection("drivers").document(uid).getDocument()
        
        if patientDoc.exists || driverDoc.exists {
            // User exists! Send them straight to the Map / Dashboard
            self.isNewUser = false
            self.isAuthenticated = true
        } else {
            // Brand new user! Route them to the Registration Screen
            self.isNewUser = true
            self.isAuthenticated = false
        }
    }
}
