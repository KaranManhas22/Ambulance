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
        let url = URL(string: "https://ambulance.deployhub.in")!
        manager = SocketManager(socketURL: url, config: [.log(false), .compress])
        socket = manager.defaultSocket
        setupHandlers()
    }
    
    func connect() {
        guard let role = UserDefaults.standard.string(forKey: "userRole"),
              let userId = UserDefaults.standard.string(forKey: "userId") else { return }
              
        socket.connect()
        
        socket.on(clientEvent: .connect) { [weak self] (data: [Any], ack: SocketAckEmitter) in
            self?.isConnected = true
            self?.socket.emit("join", role, userId)
        }
        
        socket.on(clientEvent: .disconnect) { [weak self] (data: [Any], ack: SocketAckEmitter) in
            self?.isConnected = false
        }
    }
    
    func disconnect() {
        socket.disconnect()
    }
    
    private func setupHandlers() {
        // Driver Events
        socket.on("newBooking") { [weak self] (data: [Any], ack: SocketAckEmitter) in
            guard let self = self, let dict = data.first as? [String: Any],
                  let jsonData = try? JSONSerialization.data(withJSONObject: dict),
                  let booking = try? JSONDecoder().decode(BookingRequest.self, from: jsonData) else { return }
            
            DispatchQueue.main.async {
                self.pendingBookings.append(booking)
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
                    }
                    self.activeBooking = booking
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
                    self.activeBooking = booking
                }
            }
        }
    }
    
    func setActiveBooking(_ booking: BookingRequest?) {
        self.activeBooking = booking
    }
}
