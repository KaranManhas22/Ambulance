import SwiftUI
import MapKit
import CoreLocation

private let indianRupeeFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.currencyCode = "INR"
    formatter.currencySymbol = "₹"
    formatter.maximumFractionDigits = 0
    return formatter
}()

private func formatINR(_ amount: Double) -> String {
    indianRupeeFormatter.string(from: NSNumber(value: amount)) ?? "₹\(Int(amount.rounded()))"
}

// MARK: - Data Models
enum BookingStep {
    case location
    case ambulance
}

enum AmbulanceTier: String, CaseIterable {
    case bls = "BLS"
    case als = "ALS"
    case icu = "ICU"
    case neonatal = "Neonatal"
    
    var fullName: String {
        switch self {
        case .bls: return "Basic Life Support"
        case .als: return "Advanced Life Support"
        case .icu: return "Intensive Care Unit"
        case .neonatal: return "Pediatric/Neonatal"
        }
    }
    
    var description: String {
        switch self {
        case .bls: return "For non-critical patients."
        case .als: return "For critical patients & emergencies."
        case .icu: return "A moving Intensive Care Unit."
        case .neonatal: return "Specialized for newborns & children."
        }
    }
    
    var basePrice: Double {
        switch self {
        case .bls: return 1500
        case .als: return 3500
        case .icu: return 7000
        case .neonatal: return 6000
        }
    }
    
    var includedEquipment: [String] {
        switch self {
        case .bls: return ["Oxygen Cylinder", "Stretcher", "First Aid Kit", "BP Monitor", "SpO₂ Monitor"]
        case .als: return ["Cardiac Monitor", "Defibrillator", "Ventilator", "Oxygen Cylinder", "Emergency Medicines"]
        case .icu: return ["Advanced Ventilator", "Multi-Parameter Monitor", "Defibrillator", "Syringe Pumps", "ICU Bed"]
        case .neonatal: return ["Infant Incubator", "Pediatric Ventilator", "Neonatal Monitor", "Temperature Control"]
        }
    }

    func includedEquipmentCredit(for item: String) -> Double {
        switch item {
        case "First Aid Kit", "BP Monitor", "SpO₂ Monitor", "Emergency Medicines": return 100
        case "Oxygen Cylinder", "Stretcher", "Cardiac Monitor", "Neonatal Monitor", "Temperature Control": return 250
        case "Defibrillator", "Syringe Pumps", "Infant Incubator": return 400
        case "Ventilator", "Advanced Ventilator", "Multi-Parameter Monitor", "ICU Bed", "Pediatric Ventilator": return 600
        default: return 100
        }
    }
}

struct EquipmentAddon: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let icon: String
    let category: String
    let price: Double
}

struct DropOffLocation: Identifiable {
    let id = UUID()
    let title: String
    let coordinate: CLLocationCoordinate2D
}

struct BookingAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let isSuccess: Bool
    let bookingId: String?

    init(title: String, message: String, isSuccess: Bool, bookingId: String? = nil) {
        self.title = title
        self.message = message
        self.isSuccess = isSuccess
        self.bookingId = bookingId
    }
}

// MARK: - Services
final class LocationPermissionRequester: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    func requestAccessIfNeeded() {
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

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways else { return }
        manager.startUpdatingLocation()
    }
}

final class DropOffSearchService: NSObject, MKLocalSearchCompleterDelegate {
    private let completer = MKLocalSearchCompleter()
    var onResultsChanged: (([MKLocalSearchCompletion]) -> Void)?

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func updateQuery(_ query: String, region: MKCoordinateRegion?) {
        if let region {
            completer.region = region
        }
        completer.queryFragment = query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func clear() {
        completer.queryFragment = ""
        onResultsChanged?([])
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = Array(completer.results.prefix(5))
        DispatchQueue.main.async { [weak self] in
            self?.onResultsChanged?(results)
        }
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: any Error) {
        DispatchQueue.main.async { [weak self] in
            self?.onResultsChanged?([])
        }
    }
}

// MARK: - Main View
struct RideBookingView: View {
    @State private var cameraPosition: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var isSheetPresented = true
    @State private var sheetDetent: PresentationDetent = .height(300) // Controls sheet height dynamically
    
    @State private var currentStep: BookingStep = .location // Tracks which UI to show in sheet
    
    @State private var dropOffQuery = ""
    @State private var completions: [MKLocalSearchCompletion] = []
    @State private var selectedDropOff: DropOffLocation?
    @State private var route: MKRoute?
    @State private var isChoosingOnMap = false
    @State private var hasAppeared = false
    @State private var reverseGeocodeTask: Task<Void, Never>?
    @State private var locationService = LocationPermissionRequester()
    @State private var searchService = DropOffSearchService()
    @StateObject private var socketService = SocketService.shared
    
    // NEW: Logout State
    @State private var showingLogoutAlert = false
    @State private var showingProfile = false

    var body: some View {
        ZStack {
            mapView

            if isChoosingOnMap {
                CenterDropOffPin()
                    .offset(y: -22)
                    .transition(.scale.combined(with: .opacity))
                    .allowsHitTesting(false)
            }

            overlayControls

            if let activeBooking = socketService.activeBooking {
                if activeBooking.status == "accepted" {
                    acceptedRideOverlay(for: activeBooking)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    bookingStatusOverlay(for: activeBooking)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .onAppear {
            guard !hasAppeared else { return }
            hasAppeared = true
            locationService.requestAccessIfNeeded()
            searchService.onResultsChanged = { results in
                withAnimation(.snappy) {
                    completions = results
                }
            }
            socketService.connect()
        }
        .onDisappear {
            socketService.disconnect()
        }
        .sheet(isPresented: $isSheetPresented) {
            Group {
                if currentStep == .location {
                    BottomSheetContentView(
                        dropOffQuery: $dropOffQuery,
                        selectedDropOffTitle: selectedDropOff?.title,
                        isChoosingOnMap: $isChoosingOnMap,
                        completions: completions,
                        onQueryChanged: updateDropOffQuery,
                        onCompletionSelected: selectCompletion,
                        onClearDropOff: clearDropOff,
                        onConfirmMapLocation: confirmMapLocation,
                        onProceedToAmbulance: {
                            withAnimation(.spring()) {
                                currentStep = .ambulance
                                sheetDetent = .large // Auto-expand sheet
                            }
                        }
                    )
                } else {
                    AmbulanceSelectionSheetView(
                        dropOff: selectedDropOff,
                        route: route,
                        onBack: {
                            withAnimation(.spring()) {
                                currentStep = .location
                                sheetDetent = .height(300) // Shrink sheet back down
                            }
                        },
                        onBookingCreated: { bookingId in
                            startBookingStatusListener(bookingId: bookingId)
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
                                currentStep = .location
                                sheetDetent = .height(300)
                                isSheetPresented = false
                                isChoosingOnMap = false
                            }
                            dropOffQuery = ""
                            completions = []
                            searchService.clear()
                        }
                    )
                }
            }
            .presentationDetents([.height(300), .large], selection: $sheetDetent)
            .presentationBackgroundInteraction(.enabled(upThrough: .height(300)))
            .presentationBackground(.regularMaterial)
            .presentationCornerRadius(30)
            .interactiveDismissDisabled()
        }
        // MARK: - Patient Logout Alert
        .navigationBarBackButtonHidden(true)
        .navigationBarHidden(true)
        .fullScreenCover(isPresented: $showingProfile) {
            PatientProfileView()
        }
        .alert("Log Out", isPresented: $showingLogoutAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Log Out", role: .destructive) {
                // Instantly signs out and triggers RootView to return to Login Screen
                AuthManager.shared.signOut()
            }
        } message: {
            Text("Are you sure you want to log out?")
        }
    }

    private var mapView: some View {
        Map(position: $cameraPosition) {
            UserAnnotation()

            if let selectedDropOff, !isChoosingOnMap {
                Marker(selectedDropOff.title, coordinate: selectedDropOff.coordinate)
                    .tint(socketService.activeBooking?.status == "accepted" ? .black : .red)
            }

            if let activeBooking = socketService.activeBooking, activeBooking.status == "accepted", let ambulanceCoordinate = ambulanceCoordinate(for: activeBooking) {
                Marker("Ambulance", systemImage: "cross.case.fill", coordinate: ambulanceCoordinate)
                    .tint(.red)
            }

            if let route, !isChoosingOnMap {
                MapPolyline(route)
                    .stroke(socketService.activeBooking?.status == "accepted" ? .red : .blue, lineWidth: socketService.activeBooking?.status == "accepted" ? 6 : 5)
            }
        }
        .onMapCameraChange(frequency: .continuous) { _ in
            guard isChoosingOnMap, dropOffQuery != "Locating..." else { return }
            dropOffQuery = "Locating..."
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            visibleRegion = context.region
            guard isChoosingOnMap else { return }
            reverseGeocode(coordinate: context.region.center)
        }
        .onTapGesture {
            startChoosingOnMap()
        }
        .ignoresSafeArea()
    }

    private var overlayControls: some View {
        GeometryReader { proxy in
            let topPadding = max(proxy.safeAreaInsets.top + 12, 58)
            let bottomPadding = max(proxy.safeAreaInsets.bottom + 330, 330)

            ZStack {
                HStack {
                    floatingButton(systemName: "person.crop.circle.fill", color: .blue) {
                        showingProfile = true
                    }
                        .accessibilityLabel("Patient profile")

                    Spacer()

                    floatingButton(systemName: "rectangle.portrait.and.arrow.right", color: .red) {
                        showingLogoutAlert = true
                    }
                    .accessibilityLabel("Log out")
                }
                .padding(.horizontal, 20)
                .padding(.top, topPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .offset(y: hasAppeared ? 0 : -18)
                .opacity(hasAppeared ? 1 : 0)

                HStack {
                    Spacer()
                    floatingButton(systemName: "location.fill", color: .blue) {
                        withAnimation(.easeInOut(duration: 0.45)) {
                            cameraPosition = .userLocation(fallback: .automatic)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, bottomPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .offset(y: hasAppeared ? 0 : 18)
                .opacity(hasAppeared ? 1 : 0)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.85), value: hasAppeared)
    }

    private func ambulanceCoordinate(for booking: BookingRequest) -> CLLocationCoordinate2D? {
        if let latitude = booking.driverLatitude,
           let longitude = booking.driverLongitude {
            return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }

        guard let route else { return selectedDropOff?.coordinate }
        let pointCount = route.polyline.pointCount
        guard pointCount > 0 else { return selectedDropOff?.coordinate }
        let index = min(max(pointCount / 8, 0), pointCount - 1)
        return route.polyline.points()[index].coordinate
    }

    private func hasLiveDriverLocation(_ booking: BookingRequest) -> Bool {
        booking.driverLatitude != nil && booking.driverLongitude != nil
    }

    private func acceptedRideOverlay(for booking: BookingRequest) -> some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(alignment: .leading, spacing: 18) {
                Capsule()
                    .fill(Color.secondary.opacity(0.28))
                    .frame(width: 52, height: 5)
                    .frame(maxWidth: .infinity)

                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Color.red.opacity(0.12))
                            .frame(width: 58, height: 58)
                        Image(systemName: "cross.case.fill")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.red)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your ambulance is coming")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.primary)
                        Text(hasLiveDriverLocation(booking) ? "Live location active • arriving in \(etaText(for: booking))" : "Waiting for driver GPS • arriving in \(etaText(for: booking))")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Text(booking.ambulanceTier)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.red)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(Color.red.opacity(0.1))
                        .clipShape(Capsule())
                }

                HStack(spacing: 10) {
                    TrackingMetric(title: "ETA", value: etaText(for: booking), icon: "clock.fill")
                    TrackingMetric(title: "Distance", value: distanceText(for: booking), icon: "road.lanes")
                }

                VStack(alignment: .leading, spacing: 12) {
                    TrackingRouteRow(color: .blue, title: "Pickup", value: booking.pickupTitle)
                    TrackingRouteRow(color: .red, title: "Drop-off", value: booking.dropOffTitle)
                }

                HStack(spacing: 12) {
                    Button(action: {}) {
                        Label("Call Driver", systemImage: "phone.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(Color.black)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button(action: focusTrackingRoute) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.blue)
                            .frame(width: 54, height: 54)
                            .background(Color.blue.opacity(0.12))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 24)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 18, y: -4)
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
    }

    private func bookingStatusOverlay(for booking: BookingRequest) -> some View {
        VStack {
            HStack(spacing: 12) {
                Image(systemName: booking.status == "accepted" ? "checkmark.seal.fill" : "clock.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(booking.status == "accepted" ? .green : .orange)
                    .frame(width: 40, height: 40)
                    .background((booking.status == "accepted" ? Color.green : Color.orange).opacity(0.12))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(booking.status == "accepted" ? "Driver accepted" : "Finding a driver")
                        .font(.system(size: 16, weight: .bold))
                    Text(booking.status == "accepted" ? "Your ambulance is assigned for \(booking.dropOffTitle)." : "Nearby drivers can see your request now.")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }

                Spacer()
            }
            .padding(14)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
            .padding(.horizontal, 20)
            .padding(.top, 116)

            Spacer()
        }
        .allowsHitTesting(false)
    }

    private func etaText(for booking: BookingRequest) -> String {
        guard let seconds = booking.expectedTravelTimeSeconds else { return "8 min" }
        let minutes = max(2, Int((seconds / 60).rounded()))
        return "\(minutes) min"
    }

    private func distanceText(for booking: BookingRequest) -> String {
        guard let meters = booking.routeDistanceMeters else { return "Nearby" }
        return String(format: "%.1f km", meters / 1000)
    }

    private func focusTrackingRoute() {
        guard let route else {
            withAnimation(.easeInOut(duration: 0.45)) {
                cameraPosition = .userLocation(fallback: .automatic)
            }
            return
        }

        withAnimation(.easeInOut(duration: 0.55)) {
            cameraPosition = .region(MKCoordinateRegion(route.polyline.boundingMapRect))
        }
    }

    private func floatingButton(systemName: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(color)
                .frame(width: 52, height: 52)
                .background(
                    Circle()
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.6), .white.opacity(0.15)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                )
                .shadow(color: Color.black.opacity(0.08), radius: 10, y: 4)
        }
        .buttonStyle(ScaleButtonStyle())
    }

    // ... [Rest of the Map logic remains completely identical] ...

    private func startChoosingOnMap() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            isChoosingOnMap = true
            route = nil
            currentStep = .location
            sheetDetent = .height(300)
        }

        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)

        if let center = visibleRegion?.center {
            reverseGeocode(coordinate: center)
        }
    }

    private func confirmMapLocation() {
        guard let center = visibleRegion?.center else { return }
        selectDropOff(title: dropOffQuery, coordinate: center)
    }

    private func reverseGeocode(coordinate: CLLocationCoordinate2D) {
        reverseGeocodeTask?.cancel()
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        reverseGeocodeTask = Task {
            guard let request = MKReverseGeocodingRequest(location: location),
                  let mapItem = try? await request.mapItems.first,
                  !Task.isCancelled else {
                await MainActor.run {
                    if dropOffQuery == "Locating..." {
                        dropOffQuery = "Selected Location"
                    }
                }
                return
            }

            await MainActor.run {
                withAnimation(.snappy) {
                    dropOffQuery = mapItem.name ?? "Selected Location"
                }
            }
        }
    }

    private func updateDropOffQuery(_ query: String) {
        selectedDropOff = nil
        route = nil
        isChoosingOnMap = false
        dropOffQuery = query

        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            searchService.clear()
        } else {
            searchService.updateQuery(query, region: visibleRegion)
        }
    }

    private func selectCompletion(_ completion: MKLocalSearchCompletion) {
        dropOffQuery = completion.title
        completions = []
        searchService.clear()

        Task {
            let request = MKLocalSearch.Request(completion: completion)
            do {
                let response = try await MKLocalSearch(request: request).start()
                guard let item = response.mapItems.first else { return }
                await MainActor.run {
                    selectDropOff(title: item.name ?? completion.title, coordinate: item.location.coordinate)
                }
            } catch {
                await MainActor.run { completions = [] }
            }
        }
    }

    private func selectDropOff(title: String, coordinate: CLLocationCoordinate2D) {
        selectedDropOff = DropOffLocation(title: title, coordinate: coordinate)
        dropOffQuery = title
        isChoosingOnMap = false
        completions = []
        searchService.clear()
        fetchRoute()
    }

    private func clearDropOff() {
        selectedDropOff = nil
        route = nil
        isChoosingOnMap = false
        dropOffQuery = ""
        completions = []
        searchService.clear()
        withAnimation(.easeInOut(duration: 0.45)) {
            cameraPosition = .userLocation(fallback: .automatic)
        }
    }

    private func startBookingStatusListener(bookingId: String) {
        // SocketService automatically listens for updates based on joined room
        // We just manually fetch and set it as active if needed, or the server will broadcast to us.
        // Actually, creating a booking now returns the object in AmbulanceSelectionSheetView!
        // We will just let the sheet view set it.
    }

    private func fetchRoute() {
        guard let selectedDropOff else { return }

        let request = MKDirections.Request()
        request.source = MKMapItem.forCurrentLocation()
        request.destination = MKMapItem(
            location: CLLocation(
                latitude: selectedDropOff.coordinate.latitude,
                longitude: selectedDropOff.coordinate.longitude
            ),
            address: nil
        )
        request.transportType = .automobile

        Task {
            let directions = MKDirections(request: request)
            do {
                let response = try await directions.calculate()
                guard let fetchedRoute = response.routes.first else { return }
                await MainActor.run {
                    withAnimation(.easeInOut(duration: 0.65)) {
                        route = fetchedRoute
                        cameraPosition = .region(MKCoordinateRegion(fetchedRoute.polyline.boundingMapRect))
                    }
                }
            } catch {
                print("Failed to calculate route path: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Subviews

private struct TrackingMetric: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.red)
                .frame(width: 34, height: 34)
                .background(Color.red.opacity(0.1))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.primary)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.appSecondarySystemBackground.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct TrackingRouteRow: View {
    let color: Color
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(color)
                .frame(width: 11, height: 11)
                .background(Circle().fill(color.opacity(0.14)).frame(width: 24, height: 24))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
            }

            Spacer()
        }
    }
}

struct CenterDropOffPin: View {
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(.white, .black)
                .shadow(color: .black.opacity(0.3), radius: 10, y: 5)

            Circle()
                .fill(.black.opacity(0.2))
                .frame(width: 16, height: 6)
                .blur(radius: 2)
                .offset(y: -4)
        }
        .symbolEffect(.bounce, value: UUID())
    }
}

struct BottomSheetContentView: View {
    @Binding var dropOffQuery: String
    let selectedDropOffTitle: String?
    @Binding var isChoosingOnMap: Bool
    let completions: [MKLocalSearchCompletion]
    let onQueryChanged: (String) -> Void
    let onCompletionSelected: (MKLocalSearchCompletion) -> Void
    let onClearDropOff: () -> Void
    let onConfirmMapLocation: () -> Void
    let onProceedToAmbulance: () -> Void // NEW Action

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            destinationHeader

            inputFields

            if !completions.isEmpty {
                completionList
                    .frame(maxHeight: 220)
                    .padding(.top, -6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            Spacer()

            Button(action: primaryButtonAction) {
                Text(isChoosingOnMap ? "Set Map Location" : "Confirm Ride")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(primaryButtonColor)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(selectedDropOffTitle == nil && !isChoosingOnMap)
            .padding(.top, 4)
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
            .animation(.snappy, value: isChoosingOnMap)
            .animation(.snappy, value: selectedDropOffTitle)
        }
        .padding(.bottom, 8)
        .animation(.snappy, value: completions.count)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private var destinationHeader: some View {
        HStack(spacing: 12) {
            Image(systemName: "mappin.and.ellipse")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.red)
                .frame(width: 42, height: 42)
                .background(Color.red.opacity(0.1))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text("Set destination")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.primary)
                Text("Choose hospital or address")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }

    private var inputFields: some View {
        HStack(spacing: 0) {
            // Left route pin connection visuals
            VStack(spacing: 4) {
                Circle()
                    .fill(.blue)
                    .frame(width: 10, height: 10)
                    .background(Circle().fill(.blue.opacity(0.25)).frame(width: 20, height: 20))
                
                // Dotted route line
                VStack(spacing: 4) {
                    ForEach(0..<4) { _ in
                        Circle()
                            .fill(Color.secondary.opacity(0.4))
                            .frame(width: 3, height: 3)
                    }
                }
                .frame(height: 32)
                
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.red)
            }
            .frame(width: 40)
            
            VStack(spacing: 12) {
                // Pickup Info Card
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pickup")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.secondary)
                        Text("Current Location")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.primary)
                    }
                    Spacer()
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(Color.appSystemGray6)
                .cornerRadius(12)
                
                // Dropoff search field
                HStack(spacing: 10) {
                    TextField("Search hospital or address", text: $dropOffQuery)
                        .font(.system(size: 15, weight: selectedDropOffTitle == nil ? .medium : .bold))
                        .foregroundColor(.primary)
                        .appTextInputAutocapitalization(.words)
                        .disableAutocorrection(true)
                        .onChange(of: dropOffQuery) { _, newValue in
                            onQueryChanged(newValue)
                        }
                    
                    if !dropOffQuery.isEmpty {
                        Button(action: onClearDropOff) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(Color.secondary.opacity(0.6))
                                .font(.system(size: 18))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(Color.appSystemGray6)
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(selectedDropOffTitle != nil ? Color.red.opacity(0.4) : Color.clear, lineWidth: 1.5)
                )
            }
        }
        .padding(.horizontal, 20)
    }

    private var completionList: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(completions, id: \.self) { completion in
                    Button {
                        onCompletionSelected(completion)
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.title3)
                                .foregroundColor(.black)
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(completion.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(.primary)
                                    .lineLimit(1)

                                if !completion.subtitle.isEmpty {
                                    Text(completion.subtitle)
                                        .font(.system(size: 13))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                            }

                            Spacer()
                        }
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if completion != completions.last {
                        Divider()
                            .padding(.leading, 40)
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var primaryButtonColor: Color {
        (selectedDropOffTitle == nil && !isChoosingOnMap) ? Color.gray.opacity(0.5) : .blue
    }

    private func primaryButtonAction() {
        if isChoosingOnMap {
            onConfirmMapLocation()
        } else {
            onProceedToAmbulance() // Trigger the transition
        }
    }
}

// Removed redundant old inputs view models

// MARK: - Ambulance Selection Sheet (Integrated)
struct AmbulanceSelectionSheetView: View {
    let dropOff: DropOffLocation?
    let route: MKRoute?
    let onBack: () -> Void
    let onBookingCreated: (String) -> Void
    
    @State private var selectedTier: AmbulanceTier = .bls
    @State private var selectedAddons: Set<EquipmentAddon> = []
    @State private var removedIncludedEquipment: Set<String> = []
    @State private var isBooking = false
    @State private var bookingAlert: BookingAlert?
    
    let availableAddons = [
        EquipmentAddon(name: "ECG Monitor", icon: "waveform.path.ecg", category: "Monitoring", price: 500),
        EquipmentAddon(name: "Blood Glucose Monitor", icon: "drop.fill", category: "Monitoring", price: 200),
        EquipmentAddon(name: "BiPAP/CPAP", icon: "lungs.fill", category: "Respiratory", price: 1200),
        EquipmentAddon(name: "Nebulizer", icon: "wind", category: "Respiratory", price: 300),
        EquipmentAddon(name: "Trauma Kit", icon: "cross.case.fill", category: "Emergency", price: 800),
        EquipmentAddon(name: "Spine Board", icon: "figure.walk", category: "Emergency", price: 600)
    ]

    private var groupedAddons: [(category: String, addons: [EquipmentAddon])] {
        Dictionary(grouping: availableAddons, by: { $0.category })
            .map { (category: $0.key, addons: $0.value) }
            .sorted { $0.category < $1.category }
    }
    
    var totalFare: Double {
        let removedEquipmentCredit = removedIncludedEquipment.reduce(0) { total, item in
            total + selectedTier.includedEquipmentCredit(for: item)
        }
        return max(0, selectedTier.basePrice - removedEquipmentCredit) + selectedAddons.reduce(0) { $0 + $1.price }
    }

    private var canBook: Bool {
        dropOff != nil && !isBooking
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with Back Button
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.primary)
                        .contentShape(Rectangle())
                        .padding(.vertical, 6)
                }
                Text("Select Ambulance")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.leading, 8)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 16)
            
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    
                    // 1. Tier Selection
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(AmbulanceTier.allCases, id: \.self) { tier in
                                TierCardView(tier: tier, isSelected: selectedTier == tier)
                                    .onTapGesture {
                                        withAnimation(.snappy) {
                                            selectedTier = tier
                                            selectedAddons.removeAll()
                                            removedIncludedEquipment.removeAll()
                                        }
                                    }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    
                    // 2. Included Facilities
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Included Facilities")
                                .font(.headline)
                            Spacer()
                            Text("Tap to remove")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 20)
                        
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 155), spacing: 10, alignment: .leading)],
                            alignment: .leading,
                            spacing: 10
                        ) {
                            ForEach(selectedTier.includedEquipment, id: \.self) { item in
                                IncludedFacilityChip(
                                    title: item,
                                    credit: selectedTier.includedEquipmentCredit(for: item),
                                    isIncluded: !removedIncludedEquipment.contains(item)
                                ) {
                                    withAnimation(.snappy) {
                                        if removedIncludedEquipment.contains(item) {
                                            removedIncludedEquipment.remove(item)
                                        } else {
                                            removedIncludedEquipment.insert(item)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                    }
                    
                    // 3. Add-ons
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Add-on Equipment")
                            .font(.headline)
                            .padding(.horizontal, 20)
                        
                        ForEach(groupedAddons, id: \.category) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(group.category)
                                    .font(.subheadline)
                                    .foregroundColor(.blue)
                                    .fontWeight(.semibold)
                                
                                ForEach(group.addons) { addon in
                                    AddonRow(addon: addon, isSelected: selectedAddons.contains(addon)) {
                                        withAnimation(.snappy) {
                                            if selectedAddons.contains(addon) {
                                                selectedAddons.remove(addon)
                                            } else {
                                                selectedAddons.insert(addon)
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 10)
                        }
                    }
                }
                .padding(.bottom, 140)
            }
            
            // Bottom Booking Bar
            VStack {
                Divider()
                HStack {
                    VStack(alignment: .leading) {
                        Text("Estimated Fare")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Text(formatINR(totalFare))
                            .font(.title2)
                            .fontWeight(.bold)
                            .contentTransition(.numericText())
                    }
                    
                    Spacer()
                    
                    Button(action: bookAmbulance) {
                        HStack(spacing: 8) {
                            if isBooking {
                                ProgressView()
                                    .tint(.white)
                            }
                            Text(isBooking ? "Booking" : "Book Now")
                                .font(.headline)
                                .fontWeight(.bold)
                        }
                        .foregroundColor(.white)
                        .padding(.vertical, 16)
                        .padding(.horizontal, 32)
                        .background(canBook ? Color.blue : Color.gray.opacity(0.55))
                        .cornerRadius(12)
                    }
                    .disabled(!canBook)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .background(.regularMaterial)
            .animation(.snappy, value: totalFare)
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .alert(item: $bookingAlert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("OK")) {
                    if alert.isSuccess, let bookingId = alert.bookingId {
                        onBookingCreated(bookingId)
                    }
                }
            )
        }
    }

    private func bookAmbulance() {
        guard let dropOff else {
            bookingAlert = BookingAlert(
                title: "Choose destination",
                message: "Please select a hospital or drop-off location before booking.",
                isSuccess: false
            )
            return
        }

        isBooking = true

        Task {
            do {
                let booking = try await BookingManager.shared.createBooking(
                    pickupTitle: "Current Location",
                    dropOffTitle: dropOff.title,
                    dropOffLatitude: dropOff.coordinate.latitude,
                    dropOffLongitude: dropOff.coordinate.longitude,
                    ambulanceTier: selectedTier.rawValue,
                    includedEquipment: selectedTier.includedEquipment.filter { !removedIncludedEquipment.contains($0) },
                    removedIncludedEquipment: Array(removedIncludedEquipment).sorted(),
                    addOns: selectedAddons.map(\.name).sorted(),
                    estimatedFare: totalFare,
                    routeDistanceMeters: route?.distance,
                    expectedTravelTimeSeconds: route?.expectedTravelTime
                )

                await MainActor.run {
                    isBooking = false
                    // Set the active booking so overlays can update immediately
                    SocketService.shared.setActiveBooking(booking)
                    bookingAlert = BookingAlert(
                        title: "Booking requested",
                        message: "Your ambulance request has been sent to nearby drivers.",
                        isSuccess: true,
                        bookingId: booking.id ?? booking._id ?? ""
                    )
                }
            } catch {
                await MainActor.run {
                    isBooking = false
                    bookingAlert = BookingAlert(
                        title: "Booking failed",
                        message: error.localizedDescription,
                        isSuccess: false
                    )
                }
            }
        }
    }
}

// MARK: - Ambulance UI Helpers
struct TierCardView: View {
    let tier: AmbulanceTier
    let isSelected: Bool
    
    private var iconName: String {
        switch tier {
        case .bls: return "cross.case.fill"
        case .als: return "heart.text.square.fill"
        case .icu: return "waveform.path.ecg"
        case .neonatal: return "figure.and.child.holdinghands"
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: iconName)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(isSelected ? .white : .red)
                    .frame(width: 40, height: 40)
                    .background(isSelected ? Color.white.opacity(0.2) : Color.red.opacity(0.08))
                    .clipShape(Circle())
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            
            Spacer()
            
            VStack(alignment: .leading, spacing: 2) {
                Text(tier.rawValue)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(isSelected ? .white : .primary)
                
                Text(tier.fullName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(isSelected ? .white.opacity(0.85) : .secondary)
            }
            
            Text(tier.description)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(isSelected ? .white.opacity(0.7) : .secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            
            Spacer()
            
            Text("Base: \(formatINR(tier.basePrice))")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(isSelected ? .white : .primary)
        }
        .padding(14)
        .frame(width: 154, height: 164)
        .background(
            ZStack {
                if isSelected {
                    LinearGradient(
                        colors: [Color.red.opacity(0.95), Color.red],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                } else {
                    Color.appSecondarySystemGroupedBackground
                }
            }
        )
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(isSelected ? Color.clear : Color.black.opacity(0.06), lineWidth: 1.5)
        )
        .shadow(color: isSelected ? Color.red.opacity(0.18) : Color.black.opacity(0.04), radius: 12, y: 6)
        .scaleEffect(isSelected ? 1.02 : 1.0)
        .animation(.snappy(duration: 0.2), value: isSelected)
    }
}

struct IncludedFacilityChip: View {
    let title: String
    let credit: Double
    let isIncluded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: isIncluded ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundColor(isIncluded ? .green : .secondary)
                    .font(.system(size: 15, weight: .semibold))

                Text(title)
                    .font(.subheadline)
                    .foregroundColor(isIncluded ? .primary : .secondary)
                    .strikethrough(!isIncluded)

                if !isIncluded {
                    Text("-\(formatINR(credit))")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(isIncluded ? Color.secondary.opacity(0.15) : Color.green.opacity(0.12))
            .clipShape(Capsule())
            .overlay {
                Capsule()
                    .stroke(isIncluded ? Color.clear : Color.green.opacity(0.35), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isIncluded ? "Remove \(title)" : "Add \(title)")
    }
}

struct AddonRow: View {
    let addon: EquipmentAddon
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: addon.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .blue : .secondary)
                    .frame(width: 30)
                
                Text(addon.name)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("+\(formatINR(addon.price))")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Image(systemName: isSelected ? "checkmark.square" : "square")
                    .font(.title3)
                    .foregroundColor(isSelected ? .green : .gray)
            }
            .padding()
            .background(isSelected ? Color.appSecondarySystemBackground : Color.appSystemGray6)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    RideBookingView()
}

