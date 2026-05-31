//
//  patientProfile.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation
import FirebaseFirestore

struct UserProfile: Codable, Identifiable {
    @DocumentID var id: String? // Firebase Auth UID
    var fullName: String
    var email: String
    var phoneNumber: String
    var emergencyContact: String
    var bloodGroup: String
    var medicalNotes: String
    var createdAt: Date
}
