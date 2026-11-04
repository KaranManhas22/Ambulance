//
//  DriverProfile.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation

struct DriverServiceRegion: Codable {
    var region: String
    var state: String
}

struct DriverAvailableFacility: Codable, Identifiable {
    var id: String { facilityCode }
    var facilityCode: String
    var available: Bool
    var verified: Bool
    var evidenceUrls: [String]
}

struct DriverInsurance: Codable {
    var policyNumber: String
    var provider: String
    var expiresAt: Date?
    var documentUrl: String
}

struct DriverMedicalStaff: Codable, Identifiable {
    var id: String { "\(fullName)-\(registrationNumber)" }
    var fullName: String
    var role: String
    var registrationNumber: String
    var documentUrl: String
}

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
    var providerType: String?
    var operatorName: String?
    var serviceRegion: DriverServiceRegion?
    var vehicleCategory: String?
    var vehicleRegistrationDocumentUrls: [String]?
    var insurance: DriverInsurance?
    var equipmentPhotographUrls: [String]?
    var medicalStaffDetails: [DriverMedicalStaff]?
    var availableFacilities: [DriverAvailableFacility]?
    var verificationStatus: String?
    var maximumServiceRadiusKm: Double?
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case email, fullName, phoneNumber, licenseNumber, experienceYears, vehicleRegistration, category, equipment
        case providerType, operatorName, serviceRegion, vehicleCategory, vehicleRegistrationDocumentUrls
        case insurance, equipmentPhotographUrls, medicalStaffDetails, availableFacilities
        case verificationStatus, maximumServiceRadiusKm, createdAt
    }
    
    // You might also want to add availability status and location later:
    // var isAvailable: Bool = false
    // var currentLocation: GeoPoint?
}
