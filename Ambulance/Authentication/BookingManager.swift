import Foundation

struct BookingLocation: Codable {
    let latitude: Double
    let longitude: Double
    let address: String
}

enum ProviderType: String, Codable, CaseIterable, Identifiable {
    case hospital
    case privateAmbulance = "private_ambulance"
    case medicalTransport = "medical_transport"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .hospital: return "Hospital ambulance"
        case .privateAmbulance: return "Private ambulance"
        case .medicalTransport: return "Assisted medical ride"
        }
    }
    var detail: String {
        switch self {
        case .hospital: return "Operated by a verified hospital provider."
        case .privateAmbulance: return "Operated by a verified ambulance service."
        case .medicalTransport: return "For stable, non-emergency patients only."
        }
    }
}

struct FareFacility: Codable, Identifiable, Hashable {
    var id: String { facilityCode }
    let facilityCode: String
    let displayName: String
    let platformMaximumPaise: Int
    let estimatedChargePaise: Int
    let chargeWhen: String
}

struct FareQuote: Codable, Identifiable {
    var id: String { quoteId }
    let quoteId: String
    let providerType: String
    let pricingRegion: String
    let pricingState: String
    let ambulanceCategory: String
    let pricingPolicyVersion: Int
    let pickupLocation: BookingLocation
    let destinationLocation: BookingLocation
    let distanceMeters: Double
    let baseFarePaise: Int
    let perKmRatePaise: Int
    let includedKm: Double
    let distanceFarePaise: Int
    let requestedFacilities: [FareFacility]
    let facilityFarePaise: Int
    let waitingChargePaise: Int
    let nightChargePaise: Int
    let additionalChargePaise: Int
    let grossFarePaise: Int
    let maximumPatientFarePaise: Int
    let patientPayablePaise: Int
    let subsidyPaise: Int
    let providerContractDiscountPaise: Int
    let providerMaximumPayoutPaise: Int
    let fareConditions: [String]
    let currency: String
    let expiresAt: Date
}

struct BookingFacility: Codable, Identifiable {
    var id: String { facilityCode }
    let facilityCode: String
    let displayName: String
    var available: Bool
    var verified: Bool
    var requested: Bool
    var used: Bool
    let chargeWhen: String
    var providerRatePaise: Int
    let platformMaximumPaise: Int
    let lockedMaximumChargePaise: Int
    var finalChargePaise: Int
}

struct UsedFacility: Codable, Identifiable {
    var id: String { "\(facilityCode)-\(startedAt)" }
    let facilityCode: String
    let displayName: String
    let startedAt: Date
    let stoppedAt: Date?
    let providerRatePaise: Int
    let finalChargePaise: Int
}

struct BookingInvoice: Codable {
    let invoiceNumber: String
    let issuedAt: Date
    let paymentMethod: String
    let baseFarePaise: Int
    let distanceFarePaise: Int
    let facilityFarePaise: Int
    let waitingChargePaise: Int
    let nightChargePaise: Int
    let grossFarePaise: Int
    let maximumPatientFarePaise: Int
    let patientPayablePaise: Int
    let subsidyPaise: Int
    let providerContractDiscountPaise: Int
    let providerPayoutPaise: Int
    let currency: String
}

struct InvoiceResponse: Codable {
    let bookingId: String
    let patientName: String?
    let driverName: String?
    let pickupTitle: String
    let dropOffTitle: String
    let requestedFacilities: [BookingFacility]
    let usedFacilities: [UsedFacility]
    let invoice: BookingInvoice
}

struct FareDisputeResponse: Codable, Identifiable {
    let id: String
    let bookingId: String
    let reasonCode: String
    let details: String
    let status: String

    enum CodingKeys: String, CodingKey {
        case id = "_id", bookingId, reasonCode, details, status
    }
}

private struct DriverLocationResponse: Decodable {
    let locationUpdatedAt: Date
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

    var providerType: String? = nil
    var pricingRegion: String? = nil
    var pricingPolicyVersion: Int? = nil
    var quoteId: String? = nil
    var distanceMeters: Double? = nil
    var baseFarePaise: Int? = nil
    var perKmRatePaise: Int? = nil
    var distanceFarePaise: Int? = nil
    var requestedFacilities: [BookingFacility]? = nil
    var usedFacilities: [UsedFacility]? = nil
    var grossFarePaise: Int? = nil
    var maximumPatientFarePaise: Int? = nil
    var patientPayablePaise: Int? = nil
    var subsidyPaise: Int? = nil
    var providerMaximumPayoutPaise: Int? = nil
    var fareStatus: String? = nil
    var invoice: BookingInvoice? = nil

    var displayFarePaise: Int {
        patientPayablePaise ?? Int((estimatedFare * 100).rounded())
    }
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

    func createFareQuote(
        pickupTitle: String,
        pickupLatitude: Double,
        pickupLongitude: Double,
        dropOffTitle: String,
        dropOffLatitude: Double,
        dropOffLongitude: Double,
        ambulanceTier: String,
        providerType: ProviderType,
        requestedFacilities: [String]
    ) async throws -> FareQuote {
        guard UserDefaults.standard.string(forKey: "userId") != nil else {
            throw BookingError.missingAuthenticatedUser
        }

        let dict: [String: Any] = [
            "region": "Jalandhar",
            "state": "Punjab",
            "ambulanceCategory": ambulanceTier,
            "providerType": providerType.rawValue,
            "emergency": providerType != .medicalTransport,
            "requestedFacilities": requestedFacilities,
            "pickupLocation": [
                "latitude": pickupLatitude, "longitude": pickupLongitude, "address": pickupTitle
            ],
            "destinationLocation": [
                "latitude": dropOffLatitude, "longitude": dropOffLongitude, "address": dropOffTitle
            ]
        ]
        let body = try JSONSerialization.data(withJSONObject: dict)
        return try await NetworkManager.shared.request(path: "/fares/quote", method: "POST", body: body)
    }

    func confirmBooking(quoteId: String) async throws -> BookingRequest {
        let body = try JSONSerialization.data(withJSONObject: ["quoteId": quoteId])
        return try await NetworkManager.shared.request(path: "/bookings", method: "POST", body: body)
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

    func updateDriverLocation(latitude: Double, longitude: Double) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["latitude": latitude, "longitude": longitude])
        let _: DriverLocationResponse = try await NetworkManager.shared.request(path: "/driver/location", method: "PUT", body: body)
    }

    func startFacility(bookingId: String, facilityCode: String) async throws -> BookingRequest {
        let body = try JSONSerialization.data(withJSONObject: ["facilityCode": facilityCode])
        return try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/facilities/start", method: "POST", body: body)
    }

    func stopFacility(bookingId: String, facilityCode: String) async throws -> BookingRequest {
        let body = try JSONSerialization.data(withJSONObject: ["facilityCode": facilityCode])
        return try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/facilities/stop", method: "POST", body: body)
    }

    func finalizeFare(bookingId: String, paymentMethod: String) async throws -> BookingRequest {
        let body = try JSONSerialization.data(withJSONObject: ["paymentMethod": paymentMethod])
        return try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/fare/finalize", method: "POST", body: body)
    }

    func fetchInvoice(bookingId: String) async throws -> InvoiceResponse {
        try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/invoice")
    }

    func disputeFare(bookingId: String, reasonCode: String, details: String) async throws -> FareDisputeResponse {
        let body = try JSONSerialization.data(withJSONObject: ["reasonCode": reasonCode, "details": details])
        return try await NetworkManager.shared.request(path: "/bookings/\(bookingId)/fare-dispute", method: "POST", body: body)
    }
}
