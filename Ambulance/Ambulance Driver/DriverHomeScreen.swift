import SwiftUI
import CoreLocation

private struct DriverHeaderProfile: Decodable {
    let fullName: String
    let category: String
}

struct DriverHomeScreen: View {
    @State private var isOnline = false
    @State private var showingProfile = false
    @State private var showingLogoutAlert = false
    @State private var showingNavigation = false
    @State private var latestSpeed: Double?
    @State private var headerProfile: DriverHeaderProfile?
    
    @StateObject private var socketService = SocketService.shared
    @State private var hiddenBookingIDs: Set<String> = []
    
    @State private var acceptingBookingID: String?
    @State private var activeBookingID: String?
    @State private var locationService = DriverLiveLocationService()
    @State private var driverAlert: DriverAlert?
    @State private var isUpdatingTrip = false
    @State private var presentedDispatch: BookingRequest?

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
                        Group {
                            if let activeBooking = socketService.activeBooking {
                                activeTripSection(activeBooking)
                            } else {
                                requestQueueSection
                            }
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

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
                presentedDispatch = nil
                socketService.disconnect()
                stopDriverLocationUpdates()
            }
        }
        .onChange(of: socketService.pendingBookings.count) { _, _ in
            if isOnline, socketService.activeBooking == nil, presentedDispatch == nil {
                presentedDispatch = visiblePendingBookings.first
            }
        }
        .onDisappear {
            if !AuthManager.shared.isAuthenticated {
                socketService.disconnect()
                stopDriverLocationUpdates()
            }
        }
        .task {
            headerProfile = try? await NetworkManager.shared.request(path: "/user/profile")
            if let booking = try? await BookingManager.shared.fetchActiveBooking() {
                await MainActor.run {
                    isOnline = true
                    activeBookingID = booking.id
                    socketService.setActiveBooking(booking)
                    startDriverLocationUpdates(for: booking.id)
                }
            }
        }
        .fullScreenCover(isPresented: $showingProfile) {
            DriverProfileView()
        }
        .fullScreenCover(isPresented: $showingNavigation) {
            if let booking = socketService.activeBooking {
                DriverNavigationView(
                    booking: booking,
                    speed: latestSpeed,
                    isUpdating: isUpdatingTrip,
                    errorMessage: driverAlert?.message,
                    onDismissError: { driverAlert = nil },
                    onClose: { showingNavigation = false },
                    onAdvance: { status in advanceBooking(booking, to: status) }
                )
            }
        }
        .sheet(item: $presentedDispatch) { booking in
            VStack(spacing: 18) {
                Capsule()
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 48, height: 5)
                    .padding(.top, 12)

                ScrollView(showsIndicators: false) {
                    DriverBookingRequestCard(
                        booking: booking,
                        isAccepting: acceptingBookingID == booking.id,
                        onDecline: {
                            hideBooking(booking)
                            presentedDispatch = nil
                        },
                        onAccept: {
                            acceptBooking(booking)
                            presentedDispatch = nil
                        }
                    )
                    .padding(.horizontal, 18)
                }
                Spacer(minLength: 0)
            }
            .presentationDetents([.height(490), .large])
            .presentationBackground(Color(red: 0.025, green: 0.045, blue: 0.09))
            .presentationCornerRadius(30)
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
                        Text(headerProfile?.fullName ?? "Ambulance driver")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.primary)
                        Text(headerProfile.map { "\($0.category) partner" } ?? "Emergency response partner")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Image(systemName: isOnline ? "dot.radiowaves.left.and.right" : "moon.zzz.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(isOnline ? .green : .secondary)
                .frame(width: 48, height: 48)
                .background(Color.appSecondarySystemGroupedBackground)
                .clipShape(Circle())
                .accessibilityLabel(isOnline ? "Online" : "Offline")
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
                    Text(socketService.activeBooking != nil ? "Active trip in progress" : (isOnline ? "Go Offline" : "Go Online"))
                }
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(isOnline ? .white : .black)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(isOnline ? Color.red : Color.white)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleButtonStyle())
            .disabled(socketService.activeBooking != nil)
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

    private func activeTripSection(_ booking: BookingRequest) -> some View {
        DriverSectionCard(title: "Active Emergency") {
            VStack(alignment: .leading, spacing: 16) {
                Label(driverStatusTitle(booking.status), systemImage: "cross.case.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.red)
                DriverRouteRow(dotColor: .blue, title: "Pickup", value: booking.pickupTitle)
                DriverRouteRow(dotColor: .red, title: "Hospital", value: booking.dropOffTitle)

                Button {
                    showingNavigation = true
                } label: {
                    Label("Open live navigation", systemImage: "map.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Color(red: 0.06, green: 0.10, blue: 0.20), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)

                if let next = nextDriverAction(for: booking.status) {
                    Button { advanceBooking(booking, to: next.status) } label: {
                        Label(next.label, systemImage: next.icon)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(Color.red.gradient)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleButtonStyle())
                    .disabled(isUpdatingTrip)
                }
            }
        }
    }

    private func driverStatusTitle(_ status: String) -> String {
        switch status {
        case "accepted": return "Request accepted"
        case "en_route": return "Navigating to patient"
        case "arrived": return "Waiting at pickup"
        case "picked_up": return "Patient is on board"
        case "heading_to_hospital": return "Navigating to hospital"
        case "reached_hospital": return "At the hospital"
        default: return "Trip in progress"
        }
    }

    private func nextDriverAction(for status: String) -> (status: String, label: String, icon: String)? {
        switch status {
        case "accepted": return ("en_route", "Start toward patient", "location.fill")
        case "en_route": return ("arrived", "I've arrived", "mappin.and.ellipse")
        case "arrived": return ("picked_up", "Patient picked up", "person.fill.checkmark")
        case "picked_up": return ("heading_to_hospital", "Start toward hospital", "cross.case.fill")
        case "heading_to_hospital": return ("reached_hospital", "Reached hospital", "building.2.fill")
        case "reached_hospital": return ("completed", "Complete trip", "checkmark.circle.fill")
        default: return nil
        }
    }

    private func advanceBooking(_ booking: BookingRequest, to status: String) {
        guard !isUpdatingTrip else { return }
        isUpdatingTrip = true
        Task {
            defer { isUpdatingTrip = false }
            do {
                let updated = try await BookingManager.shared.updateStatus(bookingId: booking.id, status: status)
                await MainActor.run {
                    if status == "completed" {
                        showingNavigation = false
                        socketService.setActiveBooking(nil)
                        stopDriverLocationUpdates()
                        fetchInitialPendingBookings()
                    } else {
                        socketService.setActiveBooking(updated)
                    }
                }
            } catch {
                await MainActor.run { driverAlert = DriverAlert(title: "Could not update trip", message: error.localizedDescription) }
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
                    if isOnline, socketService.activeBooking == nil, presentedDispatch == nil {
                        presentedDispatch = visiblePendingBookings.first
                    }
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
            latestSpeed = location.speed >= 0 ? location.speed * 3.6 : nil
            if var booking = socketService.activeBooking, booking.id == bookingId {
                booking.driverLatitude = location.coordinate.latitude
                booking.driverLongitude = location.coordinate.longitude
                socketService.setActiveBooking(booking)
            }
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
                let acceptedBooking = try await BookingManager.shared.acceptBooking(bookingId: bookingId)
                
                await MainActor.run {
                    acceptingBookingID = nil
                    withAnimation(.snappy) {
                        socketService.pendingBookings.removeAll { $0.id == bookingId }
                        activeBookingID = bookingId
                    }
                    startDriverLocationUpdates(for: bookingId)
                    socketService.setActiveBooking(acceptedBooking)
                    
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
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                        .opacity(isPulsingBorder ? 0.3 : 1)
                    Text("URGENT DISPATCH CALL")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(red: 1, green: 0.32, blue: 0.43))
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(Color.red.opacity(0.1))
                .clipShape(Capsule())
                
                Spacer()
                
                Text(booking.ambulanceTier)
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.red.opacity(0.22), in: Capsule())
            }

            Rectangle().fill(Color.white.opacity(0.11)).frame(height: 1)
            
            HStack(spacing: 12) {
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Color(red: 1, green: 0.32, blue: 0.43))
                    .frame(width: 48, height: 48)
                    .background(Color.red.opacity(0.16), in: RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 3) {
                    Text(booking.ambulanceTier)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                    Text(booking.patientName.map { "Patient: \($0)" } ?? "Patient request")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.76))
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 7) {
                    Image(systemName: "location.fill").foregroundStyle(.blue)
                    Text("PICKUP").foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    Text(routeText).foregroundStyle(.white.opacity(0.7))
                }
                .font(.system(size: 11, weight: .bold))
                Text(booking.pickupTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                HStack(spacing: 7) {
                    Image(systemName: "cross.case.fill").foregroundStyle(.red)
                    Text("RECEIVING HOSPITAL")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white.opacity(0.6))
                Text(booking.dropOffTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
            }

            if !booking.addOns.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.7))
                    Text(booking.addOns.joined(separator: " • "))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white.opacity(0.7))
                        .lineLimit(2)
                }
            }

            HStack {
                Text("Estimated fare")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Text(fareText)
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 0, green: 0.78, blue: 0.58))
            }
            .padding(.top, 12)
            .overlay(alignment: .top) { Color.white.opacity(0.11).frame(height: 1) }

            HStack(spacing: 12) {
                Button(action: onDecline) {
                    Text("Dismiss")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white.opacity(0.09))
                        .clipShape(RoundedRectangle(cornerRadius: 17))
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
                        Text(isAccepting ? "Accepting" : "Accept Dispatch")
                    }
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0, green: 0.76, blue: 0.54), Color(red: 0, green: 0.55, blue: 0.52)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 17))
                    .shadow(color: Color.green.opacity(0.18), radius: 8, y: 4)
                }
                .buttonStyle(ScaleButtonStyle())
                .disabled(isAccepting)
            }
        }
        .padding(20)
        .background(Color(red: 0.06, green: 0.10, blue: 0.19))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.red.opacity(isPulsingBorder ? 0.9 : 0.42), lineWidth: 2)
        )
        .shadow(color: Color.red.opacity(0.13), radius: 18, y: 8)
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
