//
//  patientProfile.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation

struct UserProfile: Codable, Identifiable {
    var id: String?
    var fullName: String
    var email: String
    var phoneNumber: String
    var emergencyContact: String
    var bloodGroup: String
    var medicalNotes: String
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case fullName, email, phoneNumber, emergencyContact, bloodGroup, medicalNotes, createdAt
    }
}
