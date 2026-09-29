import Foundation

struct BookingLocation: Codable {
    let latitude: Double
    let longitude: Double
    let address: String
}

struct BookingRequest: Codable, Identifiable {
    var _id: String?
    var id: String { _id ?? UUID().uuidString }
    
    let patientId: String
    let patientName: String?
    let patientPhoneNumber: String?
    let pickupLocation: BookingLocation?
    let destinationLocation: BookingLocation?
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
    let createdAt: String?
    var driverId: String? = nil
    var acceptedAt: String? = nil
    var enRouteAt: String? = nil
    var arrivedAt: String? = nil
    var pickedUpAt: String? = nil
    var hospitalArrivalAt: String? = nil
    var completedAt: String? = nil
    var cancelledAt: String? = nil
    var cancellationReason: String? = nil
    var driverLatitude: Double? = nil
    var driverLongitude: Double? = nil
    var driverLocationUpdatedAt: String? = nil
    
    var driverName: String? = nil
    var driverVehicle: String? = nil
    var driverPhoneNumber: String? = nil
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
        pickupLatitude: Double,
        pickupLongitude: Double,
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
        
        guard UserDefaults.standard.string(forKey: "userId") != nil else {
            throw BookingError.missingAuthenticatedUser
        }

        let dict: [String: Any] = [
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
            "status": "searching",
            
            // Map flat fields to Node backend schema if needed
            "pickupLocation": [
                "latitude": pickupLatitude, "longitude": pickupLongitude, "address": pickupTitle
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

    func fetchMyBookings() async throws -> [BookingRequest] {
        try await NetworkManager.shared.request(path: "/bookings/mine", method: "GET")
    }

    func fetchBooking(bookingId: String) async throws -> BookingRequest {
        try await NetworkManager.shared.request(path: "/bookings/\(bookingId)", method: "GET")
    }

    func fetchActiveBooking() async throws -> BookingRequest? {
        try await NetworkManager.shared.request(path: "/bookings/active", method: "GET")
    }

    func cancelBooking(bookingId: String, reason: String = "Cancelled by patient") async throws -> BookingRequest {
        let body = try JSONSerialization.data(withJSONObject: ["reason": reason])
        return try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/cancel", method: "PUT", body: body)
    }

    func updateStatus(bookingId: String, status: String) async throws -> BookingRequest {
        let body = try JSONSerialization.data(withJSONObject: ["status": status])
        return try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/status", method: "PUT", body: body)
    }
    
    func updateLocation(bookingId: String, latitude: Double, longitude: Double) async throws {
        let dict: [String: Any] = ["latitude": latitude, "longitude": longitude]
        let body = try JSONSerialization.data(withJSONObject: dict)
        let _: [String: String] = try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/location", method: "PUT", body: body)
    }
}
