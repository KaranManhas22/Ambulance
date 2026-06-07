import SwiftUI
import CoreLocation
import FirebaseAuth
import FirebaseFirestore

struct DriverHomeScreen: View {
    @State private var isOnline = false
    @State private var showingLogoutAlert = false
    @State private var pendingBookings: [BookingRequest] = []
    @State private var hiddenBookingIDs: Set<String> = []
    @State private var bookingListener: ListenerRegistration?
    @State private var acceptingBookingID: String?
    @State private var activeBookingID: String?
    @State private var locationService = DriverLiveLocationService()
    @State private var driverAlert: DriverAlert?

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
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .onChange(of: isOnline) { _, newValue in
            if newValue {
                startPendingBookingListener()
            } else {
                stopPendingBookingListener()
            }
        }
        .onDisappear {
            stopPendingBookingListener()
            stopDriverLocationUpdates()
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

            Spacer()

            Button(action: {}) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.red)
                    .frame(width: 48, height: 48)
                    .background(Color(.secondarySystemGroupedBackground))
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
                    Text(isOnline ? "\(pendingBookings.count) pending request\(pendingBookings.count == 1 ? "" : "s") available. Accept one ride when ready." : "Go online to receive ambulance bookings")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Image(systemName: isOnline ? "checkmark.circle.fill" : "cross.case.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(isOnline ? .green : .white.opacity(0.9))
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
                    Image(systemName: isOnline ? "xmark.circle.fill" : "cross.case.fill")
                    Text(isOnline ? "Go Offline" : "Go Online")
                }
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(isOnline ? .black : .white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(isOnline ? Color.white : Color.red)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(22)
        .background(
            LinearGradient(
                colors: [Color.black, Color.red.opacity(0.88)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .red.opacity(0.16), radius: 18, y: 10)
    }

    private var requestQueueSection: some View {
        DriverSectionCard(title: "Pending Requests") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Choose one request to accept")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(pendingBookings.count)/10")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.red)
                }

                if pendingBookings.isEmpty {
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
                    ForEach(pendingBookings, id: \.id) { booking in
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

    private func startPendingBookingListener() {
        bookingListener?.remove()
        bookingListener = Firestore.firestore()
            .collection("bookings")
            .whereField("status", isEqualTo: "pending")
            .limit(to: 10)
            .addSnapshotListener { snapshot, error in
                if let error {
                    driverAlert = DriverAlert(title: "Request sync failed", message: error.localizedDescription)
                    return
                }

                let bookings = snapshot?.documents.compactMap { document in
                    try? document.data(as: BookingRequest.self)
                } ?? []

                withAnimation(.snappy) {
                    pendingBookings = bookings
                        .filter { booking in
                            guard let id = booking.id else { return false }
                            return !hiddenBookingIDs.contains(id)
                        }
                        .sorted { $0.createdAt < $1.createdAt }
                }
            }
    }

    private func stopPendingBookingListener() {
        bookingListener?.remove()
        bookingListener = nil
        pendingBookings = []
        acceptingBookingID = nil
    }

    private func hideBooking(_ booking: BookingRequest) {
        guard let id = booking.id else { return }
        hiddenBookingIDs.insert(id)
        withAnimation(.snappy) {
            pendingBookings.removeAll { $0.id == id }
        }
    }

    private func startDriverLocationUpdates(for bookingId: String) {
        locationService.onLocationUpdate = { location in
            Firestore.firestore()
                .collection("bookings")
                .document(bookingId)
                .updateData([
                    "driverLatitude": location.coordinate.latitude,
                    "driverLongitude": location.coordinate.longitude,
                    "driverLocationUpdatedAt": Timestamp(date: Date())
                ])
        }
        locationService.start()
    }

    private func stopDriverLocationUpdates() {
        locationService.stop()
        locationService.onLocationUpdate = nil
        activeBookingID = nil
    }

    private func acceptBooking(_ booking: BookingRequest) {
        guard let bookingId = booking.id else { return }
        guard let driverId = Auth.auth().currentUser?.uid else {
            driverAlert = DriverAlert(title: "Login required", message: "Please log in again before accepting a request.")
            return
        }

        acceptingBookingID = bookingId
        Firestore.firestore()
            .collection("bookings")
            .document(bookingId)
            .updateData([
                "status": "accepted",
                "driverId": driverId,
                "acceptedAt": Timestamp(date: Date())
            ]) { error in
                acceptingBookingID = nil

                if let error {
                    driverAlert = DriverAlert(title: "Accept failed", message: error.localizedDescription)
                    return
                }

                withAnimation(.snappy) {
                    pendingBookings.removeAll { $0.id == bookingId }
                    activeBookingID = bookingId
                }
                startDriverLocationUpdates(for: bookingId)

                driverAlert = DriverAlert(
                    title: "Request accepted",
                    message: "You accepted the ride to \(booking.dropOffTitle)."
                )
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

    private var fareText: String {
        "₹\(Int(booking.estimatedFare.rounded()))"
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
            HStack(spacing: 12) {
                Image(systemName: "cross.case.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.red)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(booking.ambulanceTier)
                        .font(.system(size: 17, weight: .bold))
                    Text(routeText)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Text(fareText)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.red)
            }

            VStack(alignment: .leading, spacing: 10) {
                DriverRouteRow(dotColor: .blue, title: "Pickup", value: booking.pickupTitle)
                DriverRouteRow(dotColor: .red, title: "Drop-off", value: booking.dropOffTitle)
            }

            if !booking.addOns.isEmpty {
                Text(booking.addOns.joined(separator: " • "))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            HStack(spacing: 12) {
                Button(action: onDecline) {
                    Text("Skip")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.red.opacity(0.1))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isAccepting)

                Button(action: onAccept) {
                    HStack(spacing: 8) {
                        if isAccepting {
                            ProgressView()
                                .tint(.white)
                        }
                        Text(isAccepting ? "Accepting" : "Accept")
                    }
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.black)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isAccepting)
            }
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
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
        .background(Color(.secondarySystemGroupedBackground))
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
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.12))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 24, weight: .bold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, y: 6)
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
