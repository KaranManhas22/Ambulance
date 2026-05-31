//
//  DriverProfile.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation
import FirebaseFirestore

struct DriverProfile: Codable, Identifiable {
    @DocumentID var id: String? // Firestore will automatically generate this ID
    var email: String
    var fullName: String
    var phoneNumber: String
    var licenseNumber: String
    var experienceYears: Int
    var vehicleRegistration: String
    var category: String
    var equipment: [String]
    var createdAt: Date
    
    // You might also want to add availability status and location later:
    // var isAvailable: Bool = false
    // var currentLocation: GeoPoint?
}
