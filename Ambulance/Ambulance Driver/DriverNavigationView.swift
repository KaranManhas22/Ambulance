import SwiftUI
import MapKit
import CoreLocation

struct DriverNavigationView: View {
    let booking: BookingRequest
    let speed: Double?
    let isUpdating: Bool
    let errorMessage: String?
    let onDismissError: () -> Void
    let onClose: () -> Void
    let onAdvance: (String) -> Void

    @ObservedObject private var socketService = SocketService.shared
    @Environment(\.openURL) private var openURL
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var route: MKRoute?

    private let navy = Color(red: 0.055, green: 0.085, blue: 0.16)
    private let green = Color(red: 0, green: 0.75, blue: 0.56)
    private let red = Color(red: 1, green: 0.13, blue: 0.29)

    private var trip: BookingRequest { socketService.activeBooking ?? booking }
    private var isHeadingToHospital: Bool { ["picked_up", "heading_to_hospital", "reached_hospital"].contains(trip.status) }

    private var destination: CLLocationCoordinate2D? {
        if isHeadingToHospital {
            return CLLocationCoordinate2D(latitude: trip.dropOffLatitude, longitude: trip.dropOffLongitude)
        }
        guard let pickup = trip.pickupLocation,
              abs(pickup.latitude) > 0.0001 || abs(pickup.longitude) > 0.0001 else { return nil }
        return CLLocationCoordinate2D(latitude: pickup.latitude, longitude: pickup.longitude)
    }

    private var currentCoordinate: CLLocationCoordinate2D? {
        guard let latitude = trip.driverLatitude, let longitude = trip.driverLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    private var routeKey: String {
        "\(trip.status):\(Int((trip.driverLatitude ?? 0) * 1000)):\(Int((trip.driverLongitude ?? 0) * 1000))"
    }

    var body: some View {
        ZStack(alignment: .top) {
            Map(position: $cameraPosition) {
                if let destination {
                    Marker(isHeadingToHospital ? "Hospital" : "Patient pickup", coordinate: destination)
                        .tint(red)
                }
                if let currentCoordinate {
                    Marker("Ambulance", systemImage: "cross.case.fill", coordinate: currentCoordinate)
                        .tint(green)
                }
                if let route {
                    MapPolyline(route)
                        .stroke(.blue, lineWidth: 7)
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .environment(\.colorScheme, .dark)
            .ignoresSafeArea()

            VStack(spacing: 12) {
                HStack {
                    Button(action: onClose) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .background(navy, in: Circle())
                    }
                    .accessibilityLabel("Back to driver home")

                    Spacer()

                    Text(isHeadingToHospital ? "TO HOSPITAL" : "TO PICKUP")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .tracking(1)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 42)
                        .background(navy, in: Capsule())
                }

                HStack(spacing: 15) {
                    Image(systemName: "arrow.turn.up.right")
                        .font(.system(size: 23, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 62, height: 62)
                        .background(.blue, in: RoundedRectangle(cornerRadius: 17))

                    VStack(alignment: .leading, spacing: 5) {
                        Text(isHeadingToHospital ? "HOSPITAL ROUTE" : "PICKUP ROUTE")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(.blue)
                        Text(nextInstruction)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Text(route == nil ? "Waiting for a GPS route" : "Open Maps for turn-by-turn directions")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.64))
                    }
                    Spacer(minLength: 0)
                }
                .padding(15)
                .background(navy, in: RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.12)))
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPanel
        }
        .task(id: routeKey) { await updateRoute() }
        .alert("Could not update trip", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { onDismissError() } }
        )) {
            Button("OK", role: .cancel, action: onDismissError)
        } message: {
            Text(errorMessage ?? "Please try again.")
        }
    }

    private var bottomPanel: some View {
        VStack(alignment: .leading, spacing: 15) {
            Capsule()
                .fill(Color.white.opacity(0.23))
                .frame(width: 50, height: 5)
                .frame(maxWidth: .infinity)

            HStack(spacing: 9) {
                metric("SPEED", value: speed.map { String(format: "%.0f km/h", $0) } ?? "—", tint: green)
                metric("DISTANCE", value: route.map { String(format: "%.1f km", $0.distance / 1000) } ?? "—", tint: .white)
                metric("ETA", value: route.map { "\(max(1, Int(ceil($0.expectedTravelTime / 60)))) min" } ?? "—", tint: red)
            }

            Text(isHeadingToHospital ? trip.dropOffTitle : trip.pickupTitle)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.78))
                .lineLimit(2)

            HStack(spacing: 10) {
                if let phone = callablePhone {
                    Button {
                        if let url = URL(string: "tel:\(phone)") { openURL(url) }
                    } label: {
                        Label("Call patient", systemImage: "phone.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(NavigationActionStyle())
                }

                Button(action: openDirections) {
                    Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(NavigationActionStyle())
                .disabled(destination == nil)
            }

            if let next = nextAction {
                Button { onAdvance(next.status) } label: {
                    Label(isUpdating ? "Updating trip…" : next.label, systemImage: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(LinearGradient(colors: [green, Color(red: 0, green: 0.55, blue: 0.53)], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 17))
                }
                .buttonStyle(.plain)
                .disabled(isUpdating)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 13)
        .padding(.bottom, 14)
        .background(navy, in: UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30))
        .foregroundStyle(.white)
    }

    private func metric(_ label: String, value: String, tint: Color) -> some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.56))
            Text(value)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(tint)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 73)
        .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 17))
    }

    private var nextInstruction: String {
        route?.steps.first(where: { !$0.instructions.isEmpty && $0.distance > 1 })?.instructions
            ?? (isHeadingToHospital ? "Head toward the hospital" : "Head toward patient pickup")
    }

    private var callablePhone: String? {
        guard let phone = trip.patientPhoneNumber else { return nil }
        let cleaned = phone.filter { $0.isNumber || $0 == "+" }
        return cleaned.count >= 7 ? cleaned : nil
    }

    private var nextAction: (status: String, label: String)? {
        switch trip.status {
        case "accepted": return ("en_route", "Start toward patient")
        case "en_route": return ("arrived", "Confirm arrival at pickup")
        case "arrived": return ("picked_up", "Confirm patient pickup")
        case "picked_up": return ("heading_to_hospital", "Start hospital trip")
        case "heading_to_hospital": return ("reached_hospital", "Confirm arrival at hospital")
        case "reached_hospital": return ("completed", "Complete trip")
        default: return nil
        }
    }

    private func openDirections() {
        guard let destination else { return }
        let item = MKMapItem(location: CLLocation(latitude: destination.latitude, longitude: destination.longitude), address: nil)
        item.name = isHeadingToHospital ? trip.dropOffTitle : "Patient pickup"
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }

    private func updateRoute() async {
        route = nil
        guard let currentCoordinate, let destination else { return }
        let request = MKDirections.Request()
        request.source = MKMapItem(location: CLLocation(latitude: currentCoordinate.latitude, longitude: currentCoordinate.longitude), address: nil)
        request.destination = MKMapItem(location: CLLocation(latitude: destination.latitude, longitude: destination.longitude), address: nil)
        request.transportType = .automobile

        guard let fetched = try? await MKDirections(request: request).calculate().routes.first,
              !Task.isCancelled else { return }
        route = fetched
        withAnimation(.easeInOut(duration: 0.4)) {
            cameraPosition = .region(MKCoordinateRegion(fetched.polyline.boundingMapRect))
        }
    }
}

private struct NavigationActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
            .frame(height: 52)
            .background(Color.white.opacity(configuration.isPressed ? 0.17 : 0.10), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.11)))
    }
}
