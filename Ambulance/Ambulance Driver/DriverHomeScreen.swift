import SwiftUI
import CoreLocation

struct DriverHomeScreen: View {
    @State private var isOnline = false
    @State private var showingProfile = false
    @State private var showingLogoutAlert = false
    
    @StateObject private var socketService = SocketService.shared
    @State private var hiddenBookingIDs: Set<String> = []
    
    @State private var acceptingBookingID: String?
    @State private var activeBookingID: String?
    @State private var locationService = DriverLiveLocationService()
    @State private var driverAlert: DriverAlert?

    var visiblePendingBookings: [BookingRequest] {
        socketService.pendingBookings.filter { booking in
            guard let id = booking.id as String? else { return false }
            return !hiddenBookingIDs.contains(id)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    headerView

                    statusCard

                    if isOnline {
                        requestQueueSection
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    summarySection

                    quickActionsSection

                    logoutButton

                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
            }
            .background(Color.appSystemGroupedBackground.ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .onChange(of: isOnline) { _, newValue in
            if newValue {
                socketService.connect()
                fetchInitialPendingBookings()
            } else {
                socketService.disconnect()
                stopDriverLocationUpdates()
            }
        }
        .onDisappear {
            socketService.disconnect()
            stopDriverLocationUpdates()
        }
        .fullScreenCover(isPresented: $showingProfile) {
            DriverProfileView()
        }
        .alert("Log Out", isPresented: $showingLogoutAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Log Out", role: .destructive) {
                AuthManager.shared.signOut()
            }
        } message: {
            Text("Are you sure you want to log out?")
        }
        .alert(item: $driverAlert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("OK"))
            )
        }
    }

    private var headerView: some View {
        HStack(spacing: 14) {
            Button(action: {
                showingProfile = true
            }) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Color.red.opacity(0.12))
                            .frame(width: 58, height: 58)
                        Image(systemName: "person.fill")
                            .font(.system(size: 25, weight: .bold))
                            .foregroundColor(.red)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Rajesh K.")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.primary)
                        HStack(spacing: 6) {
                            Text("ALS Partner")
                            Text("•")
                            Image(systemName: "star.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.orange)
                            Text("4.9")
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: {}) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.red)
                    .frame(width: 48, height: 48)
                    .background(Color.appSecondarySystemGroupedBackground)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(isOnline ? "Live request queue" : "You are offline")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundColor(.white)
                    Text(isOnline ? "\(visiblePendingBookings.count) pending request\(visiblePendingBookings.count == 1 ? "" : "s") available. Accept one ride when ready." : "Go online to receive ambulance bookings")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Image(systemName: isOnline ? "antenna.radiowaves.left.and.right" : "power")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(isOnline ? .green : .white.opacity(0.8))
                    .frame(width: 48, height: 48)
                    .background(Color.white.opacity(0.14))
                    .clipShape(Circle())
            }

            if isOnline {
                HStack(spacing: 10) {
                    DriverStatusPill(icon: "antenna.radiowaves.left.and.right", title: "Listening")
                    DriverStatusPill(icon: "bolt.heart.fill", title: "Emergency ready")
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            Button {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                    isOnline.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: isOnline ? "power" : "checkmark.shield.fill")
                    Text(isOnline ? "Go Offline" : "Go Online")
                }
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(isOnline ? .white : .black)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(isOnline ? Color.red : Color.white)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleButtonStyle())
        }
        .padding(22)
        .background(
            ZStack {
                if isOnline {
                    LinearGradient(
                        colors: [Color.black, Color.red.opacity(0.95)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                } else {
                    LinearGradient(
                        colors: [Color.black, Color.appSystemGray.opacity(0.8)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: isOnline ? .red.opacity(0.16) : .black.opacity(0.16), radius: 18, y: 10)
    }

    private var requestQueueSection: some View {
        DriverSectionCard(title: "Pending Requests") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Choose one request to accept")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(visiblePendingBookings.count)/10")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.red)
                }

                if visiblePendingBookings.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.secondary)
                        Text("Waiting for new bookings")
                            .font(.system(size: 15, weight: .bold))
                        Text("Pending patient requests will appear here automatically.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    ForEach(visiblePendingBookings, id: \.id) { booking in
                        DriverBookingRequestCard(
                            booking: booking,
                            isAccepting: acceptingBookingID == booking.id,
                            onDecline: { hideBooking(booking) },
                            onAccept: { acceptBooking(booking) }
                        )
                    }
                }
            }
        }
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today")
                .font(.system(size: 22, weight: .bold))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                DriverMetricCard(icon: "indianrupeesign", title: "Earnings", value: "₹4,200", color: .green)
                DriverMetricCard(icon: "waveform.path.ecg", title: "Rides", value: "4", color: .orange)
                DriverMetricCard(icon: "clock.fill", title: "Online", value: "6h 20m", color: .blue)
                DriverMetricCard(icon: "star.fill", title: "Rating", value: "4.9", color: .yellow)
            }
        }
    }

    private var quickActionsSection: some View {
        DriverSectionCard(title: "Quick Actions") {
            VStack(spacing: 12) {
                DriverActionRow(icon: "map.fill", title: "View assigned route", subtitle: "Open navigation and live trip map", color: .blue)
                DriverActionRow(icon: "stethoscope", title: "Equipment status", subtitle: "Check ambulance readiness", color: .red)
                DriverActionRow(icon: "phone.fill", title: "Contact support", subtitle: "Reach dispatch control", color: .green)
            }
        }
    }

    private var logoutButton: some View {
        Button(action: { showingLogoutAlert = true }) {
            HStack(spacing: 10) {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                Text("Log Out")
            }
            .font(.system(size: 16, weight: .bold))
            .foregroundColor(.red)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Color.red.opacity(0.1))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func fetchInitialPendingBookings() {
        Task {
            do {
                let bookings = try await BookingManager.shared.fetchPendingBookings()
                await MainActor.run {
                    socketService.pendingBookings = bookings
                }
            } catch {
                print("Failed to fetch pending bookings: \\(error)")
            }
        }
    }

    private func hideBooking(_ booking: BookingRequest) {
        guard let id = booking.id as String? else { return }
        hiddenBookingIDs.insert(id)
        withAnimation(.snappy) {
            socketService.pendingBookings.removeAll { $0.id == id }
        }
    }

    private func startDriverLocationUpdates(for bookingId: String) {
        locationService.onLocationUpdate = { location in
            Task {
                do {
                    try await BookingManager.shared.updateLocation(
                        bookingId: bookingId,
                        latitude: location.coordinate.latitude,
                        longitude: location.coordinate.longitude
                    )
                } catch {
                    print("Location update failed: \\(error)")
                }
            }
        }
        locationService.start()
    }

    private func stopDriverLocationUpdates() {
        locationService.stop()
        locationService.onLocationUpdate = nil
        activeBookingID = nil
    }

    private func acceptBooking(_ booking: BookingRequest) {
        guard let bookingId = booking.id as String? else { return }
        
        acceptingBookingID = bookingId
        
        Task {
            do {
                _ = try await BookingManager.shared.acceptBooking(bookingId: bookingId)
                
                await MainActor.run {
                    acceptingBookingID = nil
                    withAnimation(.snappy) {
                        socketService.pendingBookings.removeAll { $0.id == bookingId }
                        activeBookingID = bookingId
                    }
                    startDriverLocationUpdates(for: bookingId)
                    
                    driverAlert = DriverAlert(
                        title: "Request accepted",
                        message: "You accepted the ride to \\(booking.dropOffTitle)."
                    )
                }
            } catch {
                await MainActor.run {
                    acceptingBookingID = nil
                    driverAlert = DriverAlert(title: "Accept failed", message: error.localizedDescription)
                }
            }
        }
    }
}

private final class DriverLiveLocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    var onLocationUpdate: ((CLLocation) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 8
    }

    func start() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.startUpdatingLocation()
        case .denied, .restricted:
            break
        @unknown default:
            break
        }
    }

    func stop() {
        manager.stopUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways else { return }
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        onLocationUpdate?(location)
    }
}

private struct DriverAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

private struct DriverBookingRequestCard: View {
    let booking: BookingRequest
    let isAccepting: Bool
    let onDecline: () -> Void
    let onAccept: () -> Void
    
    @State private var isPulsingBorder = false

    private var fareText: String {
        "₹\\(Int(booking.estimatedFare.rounded()))"
    }

    private var routeText: String {
        guard let meters = booking.routeDistanceMeters else { return booking.ambulanceTier }
        let kilometers = meters / 1000
        if let seconds = booking.expectedTravelTimeSeconds {
            let minutes = max(1, Int((seconds / 60).rounded()))
            return String(format: "%.1f km • %d min", kilometers, minutes)
        }
        return String(format: "%.1f km", kilometers)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Urgent Header
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                        .opacity(isPulsingBorder ? 0.3 : 1)
                    Text("EMERGENCY REQUEST")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.red)
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(Color.red.opacity(0.1))
                .clipShape(Capsule())
                
                Spacer()
                
                Text(fareText)
                    .font(.system(size: 20, weight: .black))
                    .foregroundColor(.red)
            }
            
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.12))
                        .frame(width: 46, height: 46)
                    Image(systemName: "cross.case.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.red)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(booking.ambulanceTier)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.primary)
                    Text(routeText)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 10) {
                DriverRouteRow(dotColor: .blue, title: "Pickup", value: booking.pickupTitle)
                DriverRouteRow(dotColor: .red, title: "Drop-off", value: booking.dropOffTitle)
            }

            if !booking.addOns.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Text(booking.addOns.joined(separator: " • "))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }

            HStack(spacing: 12) {
                Button(action: onDecline) {
                    Text("Decline")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Color.appSystemGray)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.appSystemGray6)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleButtonStyle())
                .disabled(isAccepting)

                Button(action: onAccept) {
                    HStack(spacing: 8) {
                        if isAccepting {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                        }
                        Text(isAccepting ? "Accepting" : "Accept Ride")
                    }
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        LinearGradient(
                            colors: [Color.black, Color.red.opacity(0.95)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: Color.red.opacity(0.15), radius: 8, y: 4)
                }
                .buttonStyle(ScaleButtonStyle())
                .disabled(isAccepting)
            }
        }
        .padding(16)
        .background(Color.appSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.red.opacity(isPulsingBorder ? 0.35 : 0.15), lineWidth: 1.5)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 12, y: 6)
        .onAppear {
            withAnimation(Animation.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                isPulsingBorder = true
            }
        }
    }
}

private struct DriverStatusPill: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
            Text(title)
                .font(.system(size: 12, weight: .bold))
        }
        .foregroundColor(.white)
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Color.white.opacity(0.16))
        .clipShape(Capsule())
    }
}

private struct DriverSectionCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 20, weight: .bold))
            content
        }
        .padding(18)
        .background(Color.appSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, y: 6)
    }
}

private struct DriverMetricCard: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.12))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 24, weight: .black))
                    .foregroundColor(.primary)
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(color.opacity(0.15), lineWidth: 1.5)
        )
        .shadow(color: color.opacity(0.06), radius: 10, y: 5)
    }
}

private struct DriverRouteRow: View {
    let dotColor: Color
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(dotColor)
                .frame(width: 12, height: 12)
                .background(Circle().fill(dotColor.opacity(0.14)).frame(width: 24, height: 24))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.primary)
            }

            Spacer()
        }
    }
}

private struct DriverActionRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.12))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    DriverHomeScreen()
}
