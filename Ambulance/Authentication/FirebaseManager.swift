//
//  FirebaseManager.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation
import FirebaseFirestore
import FirebaseAuth

class FirebaseManager {
    static let shared = FirebaseManager()
    private let db = Firestore.firestore()
    private let auth = Auth.auth()
    
    private init() {}
    
    /// Creates a login credential and saves the driver profile under the matching User ID
    func registerDriver(profile: DriverProfile, password: String) async throws {
        // 1. Create the user credentials in Firebase Authentication
        let authResult = try await auth.createUser(withEmail: profile.email, password: password)
        let uid = authResult.user.uid
        
        // 2. Map the profile data to the 'driverRegistration' collection using the UID as the Document ID
        let driverDocumentRef = db.collection("driverRegistration").document(uid)
        
        // This automatically saves the Codable struct fields into the document
        try driverDocumentRef.setData(from: profile)
        // Force the router to update now that we know the document is saved
        await AuthManager.shared.fetchUserRole(uid: uid)
    }
    
    /// Creates a login credential and saves the PATIENT profile under the "users" collection
    func registerPatient(profile: UserProfile, password: String) async throws {
            // 1. Create the user credentials in Firebase Authentication
            let authResult = try await auth.createUser(withEmail: profile.email, password: password)
            let uid = authResult.user.uid
            
            // 2. Save profile data to the 'users' collection
            let userDocumentRef = db.collection("patientRegistration").document(uid)
            try userDocumentRef.setData(from: profile)
            // Force the router to update now that we know the document is saved
            await AuthManager.shared.fetchUserRole(uid: uid)
        }
}
