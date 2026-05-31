//
//  FirebaseManager.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation
import FirebaseFirestore

class FirebaseManager {
    static let shared = FirebaseManager()
    private let db = Firestore.firestore()
    
    private init() {} // Prevent multiple instances
    
    // Function to save the driver profile to Firestore
    func registerDriver(profile: DriverProfile) async throws {
        let driversCollection = db.collection("drivers")
        
        // This automatically converts the Codable struct to a Firestore document
        try driversCollection.addDocument(from: profile)
    }
}
