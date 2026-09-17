//
//  patientProfile.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation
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
}
