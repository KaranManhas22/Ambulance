//
//  FirebaseManager.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import Foundation
import FirebaseFirestore
import FirebaseAuth

struct BookingRequest: Codable, Identifiable {
    @DocumentID var id: String?
    let patientId: String
    let pickupTitle: String
    let dropOffTitle: String
    let dropOffLatitude: Double
    let dropOffLongitude: Double
    let ambulanceTier: String
    let includedEquipment: [String]
    let removedIncludedEquipment: [String]
    let addOns: [String]
    let estimatedFare: Double
    let routeDistanceMeters: Double?
    let expectedTravelTimeSeconds: Double?
    let status: String
    let createdAt: Date
    var driverId: String? = nil
    var acceptedAt: Date? = nil
    var driverLatitude: Double? = nil
    var driverLongitude: Double? = nil
    var driverLocationUpdatedAt: Date? = nil
}

enum BookingError: LocalizedError {
    case missingAuthenticatedUser

    var errorDescription: String? {
        switch self {
        case .missingAuthenticatedUser:
            return "Please log in again before booking an ambulance."
        }
    }
}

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

    func createBooking(
        pickupTitle: String,
        dropOffTitle: String,
        dropOffLatitude: Double,
        dropOffLongitude: Double,
        ambulanceTier: String,
        includedEquipment: [String],
        removedIncludedEquipment: [String],
        addOns: [String],
        estimatedFare: Double,
        routeDistanceMeters: Double?,
        expectedTravelTimeSeconds: Double?
    ) async throws -> String {
        guard let patientId = auth.currentUser?.uid else {
            throw BookingError.missingAuthenticatedUser
        }

        let booking = BookingRequest(
            patientId: patientId,
            pickupTitle: pickupTitle,
            dropOffTitle: dropOffTitle,
            dropOffLatitude: dropOffLatitude,
            dropOffLongitude: dropOffLongitude,
            ambulanceTier: ambulanceTier,
            includedEquipment: includedEquipment,
            removedIncludedEquipment: removedIncludedEquipment,
            addOns: addOns,
            estimatedFare: estimatedFare,
            routeDistanceMeters: routeDistanceMeters,
            expectedTravelTimeSeconds: expectedTravelTimeSeconds,
            status: "pending",
            createdAt: Date()
        )

        let document = try db.collection("bookings").addDocument(from: booking)
        return document.documentID
    }
}
