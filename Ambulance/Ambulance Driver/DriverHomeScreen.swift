import SwiftUI
import CoreLocation

private struct DriverHeaderProfile: Decodable {
    let fullName: String
    let category: String
    let verificationStatus: String?
    let providerType: String?
    let operatorName: String?
}

private struct DriverAvailabilityResponse: Decodable {
    let isOnline: Bool
    let verificationStatus: String
}

struct DriverHomeScreen: View {
    @State private var isOnline = false
    @State private var showingProfile = false
    @State private var showingLogoutAlert = false
    @State private var showingNavigation = false
    @State private var showingRateCard = false
    @State private var latestSpeed: Double?
    @State private var headerProfile: DriverHeaderProfile?
    
    @StateObject private var socketService = SocketService.shared
    @State private var hiddenBookingIDs: Set<String> = []
    
    @State private var acceptingBookingID: String?
    @State private var activeBookingID: String?
    @State private var locationService = DriverLiveLocationService()
    @State private var driverAlert: DriverAlert?
    @State private var isUpdatingTrip = false
    @State private var isChangingAvailability = false
    @State private var updatingFacilityCode: String?
    @State private var isFinalizingFare = false
    @State private var showingPaymentMethods = false
    @State private var presentedDispatch: BookingRequest?

    init(previewOnline: Bool = false) {
        _isOnline = State(initialValue: previewOnline)
    }

    var visiblePendingBookings: [BookingRequest] {
        socketService.pendingBookings.filter { booking in
            guard let id = booking.id as String? else { return false }
            return !hiddenBookingIDs.contains(id)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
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
                    } else {
                        offlineGuidance
                    }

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
                configureDriverLocationUpdates()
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
                locationService.stop()
                locationService.onLocationUpdate = nil
            }
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-preview") { return }
            #endif
            headerProfile = try? await NetworkManager.shared.request(path: "/user/profile")
            await MainActor.run { configureDriverLocationUpdates() }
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
        .sheet(isPresented: $showingRateCard) {
            DriverRateCardView()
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
                    .fill(Color.secondary.opacity(0.25))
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
            .presentationBackground(AppTheme.surface)
            .presentationCornerRadius(24)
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
        .confirmationDialog("How was this trip paid?", isPresented: $showingPaymentMethods, titleVisibility: .visible) {
            Button("Cash received") { finalizeTrip(paymentMethod: "cash") }
            Button("Direct UPI received") { finalizeTrip(paymentMethod: "upi_direct") }
            Button("Not yet paid") { finalizeTrip(paymentMethod: "unpaid") }
            Button("Subsidized") { finalizeTrip(paymentMethod: "subsidized") }
            Button("Waived") { finalizeTrip(paymentMethod: "waived") }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var headerView: some View {
        HStack(spacing: 14) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 13))

            VStack(alignment: .leading, spacing: 2) {
                Text("RESQ Driver")
                    .font(.headline.weight(.semibold))
                Text(headerProfile?.fullName ?? "Emergency transport")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)

            Menu {
                Button("My profile", systemImage: "person.crop.circle") { showingProfile = true }
                Button("Provider rate card", systemImage: "indianrupeesign.circle") { showingRateCard = true }
                Button("Log out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    showingLogoutAlert = true
                }
            } label: {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 21))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(AppTheme.border))
            }
            .accessibilityLabel("Driver account menu")
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: isOnline ? "antenna.radiowaves.left.and.right" : "steeringwheel")
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(isOnline ? AppTheme.successText : AppTheme.accentText)
                    .frame(width: 48, height: 48)
                    .background((isOnline ? AppTheme.success : AppTheme.accent).opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 5) {
                    Text(headerProfile?.verificationStatus == "approved" ? (isOnline ? "Ready for requests" : "You’re offline") : "Verification required")
                        .font(.title2.weight(.semibold))
                    Text(headerProfile?.verificationStatus == "approved"
                         ? (isOnline ? "We’ll show eligible requests here as they arrive." : "Go online when you’re ready to receive ambulance requests.")
                         : "An administrator must approve your provider, vehicle, facilities, and rate card before you can go online.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 7) {
                Circle()
                    .fill(isOnline ? AppTheme.success : Color.secondary.opacity(0.5))
                    .frame(width: 8, height: 8)
                Text(isOnline ? "Online · Available" : "Offline · Not receiving requests")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(isOnline ? AppTheme.successText : .secondary)
            }

            Button(action: toggleAvailability) {
                HStack(spacing: 10) {
                    if isChangingAvailability { ProgressView().tint(.white) }
                    Image(systemName: isOnline ? "power" : "checkmark.shield.fill")
                    Text(socketService.activeBooking != nil ? "Active trip in progress" : (isOnline ? "Go Offline" : "Go Online"))
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(isOnline ? AppTheme.navy : AppTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(ScaleButtonStyle())
            .disabled(socketService.activeBooking != nil || isChangingAvailability || headerProfile?.verificationStatus != "approved")
        }
        .padding(20)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppTheme.border))
    }

    private var requestQueueSection: some View {
        DriverSectionCard(title: "Requests") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("New requests appear automatically")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(visiblePendingBookings.count) new")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(AppTheme.accentText)
                }

                if visiblePendingBookings.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.secondary)
                        Text("No requests right now")
                            .font(.subheadline.weight(.semibold))
                        Text("Keep this screen open while you’re available. New patient requests will appear here.")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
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

    private var offlineGuidance: some View {
        DriverSectionCard(title: "Before you go online") {
            VStack(spacing: 17) {
                guidanceRow("location", title: "Keep location enabled", detail: "Your position helps us find nearby requests.")
                guidanceRow("cross.case", title: "Check your ambulance", detail: "Confirm your equipment is ready for your service type.")
                guidanceRow("bell", title: "Stay available", detail: "New patient requests appear when you’re online.")
            }
        }
    }

    private func guidanceRow(_ icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(AppTheme.accentText)
                .frame(width: 36, height: 36)
                .background(AppTheme.accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func activeTripSection(_ booking: BookingRequest) -> some View {
        DriverSectionCard(title: "Current trip") {
            VStack(alignment: .leading, spacing: 16) {
                Label(driverStatusTitle(booking.status), systemImage: "cross.case.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(AppTheme.accentText)
                DriverRouteRow(dotColor: .blue, title: "Pickup", value: booking.pickupTitle)
                DriverRouteRow(dotColor: .red, title: "Hospital", value: booking.dropOffTitle)

                if let facilities = booking.requestedFacilities, !facilities.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Requested facilities").font(.subheadline.weight(.bold))
                        ForEach(facilities) { facility in
                            let active = booking.usedFacilities?.contains {
                                $0.facilityCode == facility.facilityCode && $0.stoppedAt == nil
                            } ?? false
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Label(facility.displayName, systemImage: facility.verified ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                                        .font(.subheadline.weight(.semibold))
                                    Text("Approved rate \((Double(facility.providerRatePaise) / 100).formatted(.currency(code: "INR").precision(.fractionLength(0))))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(active ? "Stop" : "Start") {
                                    updateFacility(booking, facility: facility, start: !active)
                                }
                                .buttonStyle(.bordered)
                                .disabled(updatingFacilityCode != nil || !["arrived", "picked_up", "heading_to_hospital"].contains(booking.status))
                            }
                        }
                    }
                    .padding(12)
                    .background(AppTheme.inset, in: RoundedRectangle(cornerRadius: 12))
                }

                Button {
                    showingNavigation = true
                } label: {
                    Label("Open live navigation", systemImage: "map.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(AppTheme.navy, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)

                if let next = nextDriverAction(for: booking.status) {
                    Button { advanceBooking(booking, to: next.status) } label: {
                        Label(next.label, systemImage: next.icon)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(AppTheme.success, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(ScaleButtonStyle())
                    .disabled(isUpdatingTrip)
                }

                if booking.status == "reached_hospital" {
                    Button { showingPaymentMethods = true } label: {
                        HStack {
                            if isFinalizingFare { ProgressView().tint(.white) }
                            Label("Finalize invoice & complete", systemImage: "doc.text.fill")
                        }
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(AppTheme.success, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(ScaleButtonStyle())
                    .disabled(isFinalizingFare)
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

    private func toggleAvailability() {
        guard !isChangingAvailability else { return }
        let requestedState = !isOnline
        if requestedState {
            guard let location = locationService.latestLocation,
                  Date().timeIntervalSince(location.timestamp) < 120 else {
                locationService.start()
                driverAlert = DriverAlert(
                    title: "Current location needed",
                    message: "Keep location enabled and try again in a moment so RESQ can send only nearby requests."
                )
                return
            }
        }
        isChangingAvailability = true
        Task {
            do {
                var payload: [String: Any] = ["isOnline": requestedState]
                if let location = locationService.latestLocation {
                    payload["latitude"] = location.coordinate.latitude
                    payload["longitude"] = location.coordinate.longitude
                }
                let body = try JSONSerialization.data(withJSONObject: payload)
                let response: DriverAvailabilityResponse = try await NetworkManager.shared.request(
                    path: "/driver/availability", method: "PUT", body: body
                )
                await MainActor.run {
                    isChangingAvailability = false
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                        isOnline = response.isOnline
                    }
                }
            } catch {
                await MainActor.run {
                    isChangingAvailability = false
                    driverAlert = DriverAlert(title: "Availability unavailable", message: error.localizedDescription)
                }
            }
        }
    }

    private func updateFacility(_ booking: BookingRequest, facility: BookingFacility, start: Bool) {
        guard updatingFacilityCode == nil else { return }
        updatingFacilityCode = facility.facilityCode
        Task {
            do {
                let updated: BookingRequest
                if start {
                    updated = try await BookingManager.shared.startFacility(bookingId: booking.id, facilityCode: facility.facilityCode)
                } else {
                    updated = try await BookingManager.shared.stopFacility(bookingId: booking.id, facilityCode: facility.facilityCode)
                }
                await MainActor.run {
                    updatingFacilityCode = nil
                    socketService.setActiveBooking(updated)
                }
            } catch {
                await MainActor.run {
                    updatingFacilityCode = nil
                    driverAlert = DriverAlert(title: "Facility update failed", message: error.localizedDescription)
                }
            }
        }
    }

    private func finalizeTrip(paymentMethod: String) {
        guard let booking = socketService.activeBooking, !isFinalizingFare else { return }
        isFinalizingFare = true
        Task {
            do {
                let finalized = try await BookingManager.shared.finalizeFare(bookingId: booking.id, paymentMethod: paymentMethod)
                let completed = try await BookingManager.shared.updateStatus(bookingId: finalized.id, status: "completed")
                await MainActor.run {
                    isFinalizingFare = false
                    socketService.setActiveBooking(completed)
                    showingNavigation = false
                    socketService.setActiveBooking(nil)
                    stopDriverLocationUpdates()
                    fetchInitialPendingBookings()
                }
            } catch {
                await MainActor.run {
                    isFinalizingFare = false
                    driverAlert = DriverAlert(title: "Invoice not finalized", message: error.localizedDescription)
                }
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
        activeBookingID = bookingId
        configureDriverLocationUpdates()
    }

    private func configureDriverLocationUpdates() {
        locationService.onLocationUpdate = { location in
            latestSpeed = location.speed >= 0 ? location.speed * 3.6 : nil
            if var booking = socketService.activeBooking, booking.id == activeBookingID {
                booking.driverLatitude = location.coordinate.latitude
                booking.driverLongitude = location.coordinate.longitude
                socketService.setActiveBooking(booking)
            }
            Task {
                if isOnline, locationService.shouldSendPresenceUpdate() {
                    try? await BookingManager.shared.updateDriverLocation(
                        latitude: location.coordinate.latitude,
                        longitude: location.coordinate.longitude
                    )
                }
                guard let bookingId = activeBookingID else { return }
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
        activeBookingID = nil
        if !isOnline { locationService.stop() }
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
    private(set) var latestLocation: CLLocation?
    private var lastPresenceUpdate: Date = .distantPast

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

    func shouldSendPresenceUpdate() -> Bool {
        guard Date().timeIntervalSince(lastPresenceUpdate) >= 20 else { return false }
        lastPresenceUpdate = Date()
        return true
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways else { return }
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        latestLocation = location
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
        (Double(booking.providerMaximumPayoutPaise ?? booking.displayFarePaise) / 100)
            .formatted(.currency(code: "INR").precision(.fractionLength(0)))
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
                        .fill(AppTheme.accent)
                        .frame(width: 8, height: 8)
                    Text("New transport request")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(AppTheme.accentText)
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(AppTheme.accent.opacity(0.08))
                .clipShape(Capsule())
                
                Spacer()
                
                Text(booking.ambulanceTier)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(AppTheme.accentText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(AppTheme.accent.opacity(0.08), in: Capsule())
            }

            Divider()
            
            HStack(spacing: 12) {
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(AppTheme.accentText)
                    .frame(width: 48, height: 48)
                    .background(AppTheme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 3) {
                    Text(booking.ambulanceTier)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.primary)
                    Text(booking.patientName.map { "Patient: \($0)" } ?? "Patient request")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 7) {
                    Image(systemName: "location.fill").foregroundStyle(.blue)
                    Text("PICKUP").foregroundStyle(.secondary)
                    Spacer()
                    Text(routeText).foregroundStyle(.secondary)
                }
                .font(.system(size: 11, weight: .bold))
                Text(booking.pickupTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                HStack(spacing: 7) {
                    Image(systemName: "cross.case.fill").foregroundStyle(.red)
                    Text("RECEIVING HOSPITAL")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.secondary)
                Text(booking.dropOffTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
            }

            if let facilities = booking.requestedFacilities, !facilities.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Text(facilities.map(\.displayName).joined(separator: " • "))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }

            HStack {
                Text("Locked maximum payout")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(fareText)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppTheme.successText)
            }
            .padding(.top, 12)
            .overlay(alignment: .top) { Divider() }

            HStack(spacing: 12) {
                Button(action: onDecline) {
                    Text("Dismiss")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(AppTheme.inset, in: RoundedRectangle(cornerRadius: 14))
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
                        Text(isAccepting ? "Accepting…" : "Accept request")
                    }
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(AppTheme.success)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(ScaleButtonStyle())
                .disabled(isAccepting)
            }
        }
        .padding(20)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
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
                .font(.headline)
            content
        }
        .padding(18)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppTheme.border))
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
