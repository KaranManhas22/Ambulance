import Foundation

struct BookingRequest: Codable, Identifiable {
    var _id: String?
    var id: String { _id ?? UUID().uuidString }
    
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
    var status: String
    let createdAt: Date?
    var driverId: String? = nil
    var acceptedAt: Date? = nil
    var driverLatitude: Double? = nil
    var driverLongitude: Double? = nil
    var driverLocationUpdatedAt: Date? = nil
    
    var driverName: String? = nil
    var driverVehicle: String? = nil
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

final class BookingManager {
    static let shared = BookingManager()
    private init() {}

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
    ) async throws -> BookingRequest {
        
        guard let userId = UserDefaults.standard.string(forKey: "userId") else {
            throw BookingError.missingAuthenticatedUser
        }

        let dict: [String: Any] = [
            "patientId": userId,
            "pickupTitle": pickupTitle,
            "dropOffTitle": dropOffTitle,
            "dropOffLatitude": dropOffLatitude,
            "dropOffLongitude": dropOffLongitude,
            "ambulanceTier": ambulanceTier,
            "includedEquipment": includedEquipment,
            "removedIncludedEquipment": removedIncludedEquipment,
            "addOns": addOns,
            "estimatedFare": estimatedFare,
            "routeDistanceMeters": routeDistanceMeters ?? 0,
            "expectedTravelTimeSeconds": expectedTravelTimeSeconds ?? 0,
            "status": "pending",
            
            // Map flat fields to Node backend schema if needed
            "pickupLocation": [
                "latitude": 0, "longitude": 0, "address": pickupTitle
            ],
            "destinationLocation": [
                "latitude": dropOffLatitude, "longitude": dropOffLongitude, "address": dropOffTitle
            ],
            "emergencyType": ambulanceTier,
            "notes": "Add-ons: \(addOns.joined(separator: ", "))"
        ]
        
        let body = try JSONSerialization.data(withJSONObject: dict)
        
        // POST to Node backend
        let response: BookingRequest = try await NetworkManager.shared.request(path: "/bookings", method: "POST", body: body)
        return response
    }
    
    func acceptBooking(bookingId: String) async throws -> BookingRequest {
        let response: BookingRequest = try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/accept", method: "PUT")
        return response
    }
    
    func fetchPendingBookings() async throws -> [BookingRequest] {
        let response: [BookingRequest] = try await NetworkManager.shared.request(path: "/bookings", method: "GET")
        return response
    }
    
    func updateLocation(bookingId: String, latitude: Double, longitude: Double) async throws {
        let dict: [String: Any] = ["latitude": latitude, "longitude": longitude]
        let body = try JSONSerialization.data(withJSONObject: dict)
        let _: [String: String] = try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/location", method: "PUT", body: body)
    }
}
