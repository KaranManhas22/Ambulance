//
//  DriverProfile.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation

struct DriverProfile: Codable, Identifiable {
    var id: String?
    var email: String
    var fullName: String
    var phoneNumber: String
    var licenseNumber: String
    var experienceYears: Int
    var vehicleRegistration: String
    var category: String
    var equipment: [String]
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case email, fullName, phoneNumber, licenseNumber, experienceYears, vehicleRegistration, category, equipment, createdAt
    }
    
    // You might also want to add availability status and location later:
    // var isAvailable: Bool = false
    // var currentLocation: GeoPoint?
}
