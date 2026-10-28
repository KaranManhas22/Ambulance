import SwiftUI
import Combine
import CoreLocation
import UIKit

struct DriverDashboardView: View {
    @StateObject private var socketService = DemoSocketService.shared
    @State private var isOnline = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.accentColor.opacity(0.15))
                            .frame(width: 48, height: 48)
                            .overlay(
                                Image(systemName: "waveform.path.ecg")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundColor(.accentColor)
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text("RESQ Driver")
                                .font(.title2)
                                .fontWeight(.semibold)
                            Text("Emergency transport")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 20)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Today")
                            .font(.headline)
                            .padding(.horizontal, 20)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            metricCard(icon: "indianrupeesign", title: "Earnings", value: "₹0")
                            metricCard(icon: "waveform.path.ecg", title: "Rides", value: "0")
                            metricCard(icon: "clock.fill", title: "Online", value: "0h 00m")
                            metricCard(icon: "star.fill", title: "Rating", value: "–")
                        }
                        .padding(.horizontal, 20)
                    }

                    VStack(spacing: 16) {
                        HStack {
                            Text(isOnline ? "ONLINE" : "OFFLINE")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(isOnline ? .green : .red)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .stroke(isOnline ? Color.green : Color.red, lineWidth: 1.5)
                                )
                            Spacer()
                        }

                        Text(isOnline ? "You are currently available to receive ride requests." : "You are not available to receive ride requests.")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color(.systemBackground))
                            )
                            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 3)
                    )
                    .padding(.horizontal, 20)

                    Button {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { isOnline.toggle() }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: isOnline ? "antenna.radiowaves.left.and.right" : "steeringwheel")
                            Text(isOnline ? "Go Offline" : "Go Online")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(isOnline ? Color(red: 0.07, green: 0.11, blue: 0.20) : Color.red)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)

                    if isOnline {
                        HStack(spacing: 10) {
                            Image(systemName: "dot.radiowaves.left.and.right")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.green)
                            Text("Live updates enabled")
                                .font(.footnote.weight(.semibold))
                            Spacer()
                            Button {
                                // quick action placeholder
                            } label: {
                                Label("Open navigation", systemImage: "map.fill")
                                    .labelStyle(.titleAndIcon)
                                    .font(.footnote.weight(.bold))
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(12)
                        .background(Color.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.green.opacity(0.2)))
                        .padding(.horizontal, 20)
                        .transition(.opacity)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Requests")
                                .font(.headline)
                            Spacer()
                            if isOnline {
                                Text("Live")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.green)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.green.opacity(0.12), in: Capsule())
                            }
                        }
                        .padding(.horizontal, 20)

                        if isOnline {
                            VStack(spacing: 12) {
                                // Sample demo requests to showcase styling
                                DriverBookingRequestCard(booking: DemoBooking(dropOffTitle: "City General Hospital", pickUpCoordinate: CLLocation(latitude: 12.9716, longitude: 77.5946), dropOffCoordinate: CLLocation(latitude: 12.985, longitude: 77.605), tier: "BLS"))
                                DriverBookingRequestCard(booking: DemoBooking(dropOffTitle: "St. Mary’s Medical Center", pickUpCoordinate: CLLocation(latitude: 12.9716, longitude: 77.5946), dropOffCoordinate: CLLocation(latitude: 12.965, longitude: 77.62), tier: "ALS"))
                            }
                            .padding(.horizontal, 20)
                            .transition(.move(edge: .top).combined(with: .opacity))
                        } else {
                            VStack(spacing: 10) {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundColor(.secondary)
                                Text("No requests right now")
                                    .font(.subheadline.weight(.semibold))
                                Text("Go online to receive ambulance requests.")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(24)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Color(.systemBackground))
                                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.08)))
                            )
                            .padding(.horizontal, 20)
                            .transition(.opacity)
                        }
                    }
                }
                .padding(.vertical)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .onChange(of: isOnline) { newValue in
            if newValue {
                if !socketService.isConnected {
                    socketService.connect()
                }
            } else {
                if socketService.isConnected {
                    socketService.disconnect()
                }
            }
        }
        .onDisappear {
            if !DemoAuthManager.shared.isAuthenticated, socketService.isConnected {
                socketService.disconnect()
            }
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
                return
            }
            #endif
            guard DemoAuthManager.shared.isAuthenticated else { return }
            do {
                _ = try await DemoProfileService.shared.fetchProfile()
                _ = try await DemoBookingService.shared.fetchActiveBooking()
            } catch {
                print("Failed to fetch profile or booking: \(error)")
            }
        }
    }

    func startDriverLocationUpdates(for manager: CLLocationManager) {
        // Adjusted for power savings
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 12
        manager.startUpdatingLocation()
    }

    func acceptBooking(_ booking: DemoBooking) {
        let driverAlert = "You accepted the ride to \(booking.dropOffTitle)."
        DemoAlertManager.shared.showAlert(title: "Ride Accepted", message: driverAlert)
        // Additional booking acceptance implementation...
    }

    @ViewBuilder
    private func metricCard(icon: String, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.accentColor)
                .frame(width: 32, height: 32)
                .background(Color.accentColor.opacity(0.12))
                .clipShape(Circle())
            Text(value)
                .font(.system(size: 22, weight: .black))
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemGray6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

struct DriverBookingRequestCard: View {
    let booking: DemoBooking

    private var tierColor: Color {
        switch booking.tier.uppercased() {
        case "ALS": return .orange
        case "ICU": return .purple
        case "NEONATAL": return .pink
        default: return .blue
        }
    }

    var routeText: String {
        guard let start = booking.pickUpCoordinate,
              let end = booking.dropOffCoordinate else {
            return "Route duration unavailable"
        }
        let distance = start.distance(from: end)
        let speed: Double = 15.0 // meters per second assumed average
        let seconds = distance / speed
        let minutes = Int(ceil(seconds / 60))
        return "\(minutes) min drive"
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(booking.tier.uppercased())
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(tierColor.opacity(0.12), in: Capsule())
                Spacer()
                Text(routeText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(booking.dropOffTitle)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "location.fill").foregroundStyle(.blue)
                    Text("Pickup")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Current location")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                HStack(spacing: 8) {
                    Image(systemName: "cross.case.fill").foregroundStyle(.red)
                    Text("Hospital")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(booking.dropOffTitle)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
            }

            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.06)).frame(height: 6)
                Capsule().fill(Color.accentColor).frame(width: 80, height: 6)
            }
            .padding(.top, 4)

            HStack(spacing: 24) {
                Button {
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                } label: {
                    Label("Accept", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .buttonStyle(ScaleOnPressButtonStyle())
                .contentShape(Rectangle())

                Button {
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                } label: {
                    Label("Decline", systemImage: "xmark.circle.fill")
                }
                .buttonStyle(.bordered)
                .buttonStyle(ScaleOnPressButtonStyle())
                .contentShape(Rectangle())
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 5, x: 0, y: 5)
        )
        .padding(.horizontal)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
            } label: {
                Label("Accept", systemImage: "checkmark")
            }
            .tint(.green)

            Button(role: .destructive) {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
            } label: {
                Label("Decline", systemImage: "xmark")
            }
        }
    }
}

// Dummy models and services for context - do not modify below
struct DemoBooking {
    var dropOffTitle: String
    var pickUpCoordinate: CLLocation?
    var dropOffCoordinate: CLLocation?
    var tier: String // e.g., "BLS", "ALS", "ICU"
}

class DemoSocketService: ObservableObject {
    static let shared = DemoSocketService()
    @Published var isConnected = false

    func connect() {
        isConnected = true
    }

    func disconnect() {
        isConnected = false
    }
}

class DemoAuthManager {
    static let shared = DemoAuthManager()
    var isAuthenticated: Bool = true
}

class DemoProfileService {
    static let shared = DemoProfileService()
    func fetchProfile() async throws -> Void { }
}

class DemoBookingService {
    static let shared = DemoBookingService()
    func fetchActiveBooking() async throws -> Void { }
}

class DemoAlertManager {
    static let shared = DemoAlertManager()
    func showAlert(title: String, message: String) { }
}

struct ScaleOnPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
