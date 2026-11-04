import Foundation
import Combine
import SocketIO

class SocketService: ObservableObject {
    static let shared = SocketService()
    
    private var manager: SocketManager
    private var socket: SocketIOClient
    
    @Published var activeBooking: BookingRequest?
    @Published var pendingBookings: [BookingRequest] = []
    @Published var isConnected = false
    
    private init() {
        let url = AppConfiguration.serviceURL
        manager = SocketManager(socketURL: url, config: [.log(false), .compress])
        socket = manager.defaultSocket
        setupHandlers()
    }
    
    func connect() {
        guard UserDefaults.standard.string(forKey: "userRole") != nil,
              UserDefaults.standard.string(forKey: "userId") != nil,
              let token = NetworkManager.shared.authToken else { return }
        guard socket.status != .connected && socket.status != .connecting else { return }
        socket.connect(withPayload: ["token": token])
    }

    func disconnect() {
        socket.disconnect()
    }

    private func setupHandlers() {
        socket.on(clientEvent: .connect) { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard UserDefaults.standard.string(forKey: "userRole") != nil,
                  UserDefaults.standard.string(forKey: "userId") != nil else { return }
            self?.isConnected = true
            self?.socket.emit("join")
            if let bookingId = self?.activeBooking?.id {
                self?.socket.emit("joinBooking", bookingId)
            }
            self?.restoreActiveBooking()
        }
        
        socket.on(clientEvent: .disconnect) { [weak self] (data: [Any], ack: SocketAckEmitter) in
            self?.isConnected = false
        }

        // Driver Events
        socket.on("newBooking") { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard let self = self, let dict = data.first as? [String: Any],
                  let jsonData = try? JSONSerialization.data(withJSONObject: dict),
                  let booking = try? JSONDecoder().decode(BookingRequest.self, from: jsonData) else { return }
            
            DispatchQueue.main.async {
                self.pendingBookings.append(booking)
                if UserDefaults.standard.string(forKey: "userRole") == "driver" {
                    ActivityNotificationService.shared.notify(
                        title: "New ambulance request",
                        body: "Pickup at \(booking.pickupTitle) · \(booking.ambulanceTier)",
                        bookingID: booking.id,
                        activity: "new-request"
                    )
                }
            }
        }
        
        socket.on("bookingRemoved") { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard let self = self, let bookingId = data.first as? String else { return }
            
            DispatchQueue.main.async {
                self.pendingBookings.removeAll { $0.id == bookingId || $0._id == bookingId }
            }
        }
        
        // Patient Events
        socket.on("bookingAccepted") { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard let self = self, let dict = data.first as? [String: Any] else { return }
            
            DispatchQueue.main.async {
                if var booking = self.activeBooking {
                    booking.status = "accepted"
                    // Extract driver details if provided
                    if let driverDict = dict["driver"] as? [String: Any] {
                        booking.driverName = driverDict["fullName"] as? String
                        booking.driverVehicle = driverDict["vehicleRegistration"] as? String
                        booking.driverPhoneNumber = driverDict["phoneNumber"] as? String
                    }
                    self.activeBooking = booking
                    self.socket.emit("joinBooking", booking.id)
                    if UserDefaults.standard.string(forKey: "userRole") == "user" {
                        let driverName = booking.driverName ?? "A driver"
                        ActivityNotificationService.shared.notify(
                            title: "Ambulance assigned",
                            body: "\(driverName) accepted your request and is preparing to respond.",
                            bookingID: booking.id,
                            activity: "accepted"
                        )
                    }
                }
            }
        }

        socket.on("bookingStatusUpdated") { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard let self, let booking = self.decodeBooking(from: data.first) else { return }
            DispatchQueue.main.async {
                if booking.status == "completed" {
                    self.activeBooking = booking
                } else {
                    var updated = booking
                    updated.driverName = booking.driverName ?? self.activeBooking?.driverName
                    updated.driverVehicle = booking.driverVehicle ?? self.activeBooking?.driverVehicle
                    updated.driverPhoneNumber = booking.driverPhoneNumber ?? self.activeBooking?.driverPhoneNumber
                    self.activeBooking = updated
                }
                if UserDefaults.standard.string(forKey: "userRole") == "user",
                   let message = self.patientNotification(for: booking.status) {
                    ActivityNotificationService.shared.notify(
                        title: message.title,
                        body: message.body,
                        bookingID: booking.id,
                        activity: booking.status
                    )
                }
            }
        }

        socket.on("bookingCancelled") { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard let self else { return }
            let booking = self.decodeBooking(from: data.first)
            DispatchQueue.main.async {
                self.activeBooking = nil
                if UserDefaults.standard.string(forKey: "userRole") == "driver",
                   let booking {
                    ActivityNotificationService.shared.notify(
                        title: "Request cancelled",
                        body: "The patient cancelled the pickup at \(booking.pickupTitle).",
                        bookingID: booking.id,
                        activity: "cancelled"
                    )
                }
            }
        }
        
        socket.on("driverLocationUpdate") { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard let self = self, let dict = data.first as? [String: Any],
                  let lat = dict["latitude"] as? Double,
                  let lon = dict["longitude"] as? Double else { return }
            
            DispatchQueue.main.async {
                if var booking = self.activeBooking {
                    booking.driverLatitude = lat
                    booking.driverLongitude = lon
                    booking.driverLocationUpdatedAt = dict["timestamp"] as? String
                    self.activeBooking = booking
                }
            }
        }

        socket.on("fareFinalized") { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard let self, let booking = self.decodeBooking(from: data.first) else { return }
            DispatchQueue.main.async {
                self.activeBooking = booking
                if UserDefaults.standard.string(forKey: "userRole") == "user" {
                    ActivityNotificationService.shared.notify(
                        title: "Invoice ready",
                        body: "Your final RESQ invoice is now available.",
                        bookingID: booking.id,
                        activity: "invoice"
                    )
                }
            }
        }
    }
    
    func setActiveBooking(_ booking: BookingRequest?) {
        self.activeBooking = booking
        if let booking { socket.emit("joinBooking", booking.id) }
    }

    func restoreActiveBooking() {
        guard let userId = UserDefaults.standard.string(forKey: "userId") else { return }
        Task {
            do {
                let booking = try await BookingManager.shared.fetchActiveBooking()
                await MainActor.run {
                    guard UserDefaults.standard.string(forKey: "userId") == userId else { return }
                    guard let booking else {
                        self.activeBooking = nil
                        return
                    }
                    guard booking.patientId == userId || booking.driverId == userId else { return }
                    self.activeBooking = booking
                    self.socket.emit("joinBooking", booking.id)
                }
            } catch {
                // Keep the local trip visible while the network reconnects.
            }
        }
    }

    private func decodeBooking(from value: Any?) -> BookingRequest? {
        guard let dictionary = value as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: dictionary) else { return nil }
        return try? JSONDecoder().decode(BookingRequest.self, from: data)
    }

    private func patientNotification(for status: String) -> (title: String, body: String)? {
        switch status {
        case "en_route":
            return ("Ambulance is on the way", "Your driver has started toward the pickup location.")
        case "arrived":
            return ("Ambulance has arrived", "Your driver is waiting at the pickup location.")
        case "picked_up":
            return ("Patient picked up", "The trip to the hospital has started.")
        case "heading_to_hospital":
            return ("Heading to the hospital", "Your ambulance is now travelling to the destination.")
        case "reached_hospital":
            return ("Hospital reached", "Your ambulance has arrived at the destination.")
        case "completed":
            return ("Trip completed", "The ambulance journey has been completed.")
        default:
            return nil
        }
    }
}
