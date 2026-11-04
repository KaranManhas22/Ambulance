import SwiftUI
import MapKit
import CoreLocation
import Combine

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

private func formatPaise(_ paise: Int) -> String {
    formatINR(Double(paise) / 100)
}

private func facilityCode(for name: String) -> String {
    switch name.lowercased() {
    case "oxygen": return "oxygen"
    case "trained attendant": return "trained_attendant"
    case "paramedic": return "paramedic"
    case "ventilator": return "ventilator"
    case "cardiac monitor": return "cardiac_monitor"
    case "wheelchair support": return "wheelchair_support"
    default: return "other_approved_equipment"
    }
}

// MARK: - Data Models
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
    
    var includedEquipment: [String] {
        switch self {
        case .bls: return ["Oxygen", "Wheelchair support", "Trained attendant"]
        case .als: return ["Oxygen", "Paramedic", "Cardiac monitor", "Ventilator"]
        case .icu: return ["Paramedic", "Ventilator", "Cardiac monitor", "Oxygen"]
        case .neonatal: return ["Paramedic", "Oxygen", "Cardiac monitor", "Other approved equipment"]
        }
    }
}

struct EquipmentAddon: Identifiable, Hashable {
    let id = UUID()
    let facilityCode: String
    let name: String
    let icon: String
    let category: String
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
final class LocationPermissionRequester: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published private(set) var coordinate: CLLocationCoordinate2D?
    @Published private(set) var address = "Current location"
    @Published private(set) var isDenied = false
    @Published private(set) var locationMessage: String? = "Finding your pickup location…"
    private var lastGeocodedLocation: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        coordinate = manager.location?.coordinate
    }

    func requestAccessIfNeeded() {
        isDenied = manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.startUpdatingLocation()
        case .denied, .restricted:
            coordinate = nil
            locationMessage = "Enable location in Settings to use your pickup point."
        @unknown default:
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        isDenied = manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted
        if isDenied {
            coordinate = nil
            locationMessage = "Enable location in Settings to use your pickup point."
        }
        guard manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways else { return }
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last, location.horizontalAccuracy >= 0,
              abs(location.timestamp.timeIntervalSinceNow) < 60 else { return }
        coordinate = location.coordinate
        locationMessage = nil
        if let lastGeocodedLocation, location.distance(from: lastGeocodedLocation) < 100 { return }
        lastGeocodedLocation = location
        Task {
            guard let request = MKReverseGeocodingRequest(location: location),
                  let item = try? await request.mapItems.first else { return }
            address = item.name ?? "Current location"
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        locationMessage = isDenied ? "Enable location in Settings to use your pickup point." : "Pickup location unavailable. Tap to try again."
    }
}

final class DropOffSearchService: NSObject, MKLocalSearchCompleterDelegate {
    private let completer = MKLocalSearchCompleter()
    var onResultsChanged: (([MKLocalSearchCompletion]) -> Void)?
    var onError: ((String) -> Void)?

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
            self?.onError?("Search is unavailable. Check your connection or choose a destination on the map.")
        }
    }
}

// MARK: - Main View
struct RideBookingView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    @State private var cameraPosition: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var showingCareSelection = false
    @State private var isSearchingDestination = false
    @State private var isResolvingDestination = false
    @State private var isLoadingRoute = false
    @State private var searchMessage: String?
    @State private var actionError: String?
    @State private var isCancelling = false
    @State private var destinationTask: Task<Void, Never>?
    @State private var routeTask: Task<Void, Never>?
    
    @State private var dropOffQuery = ""
    @State private var completions: [MKLocalSearchCompletion] = []
    @State private var selectedDropOff: DropOffLocation?
    @State private var route: MKRoute?
    @State private var trackingRoute: MKRoute?
    @State private var isChoosingOnMap = false
    @State private var hasAppeared = false
    @State private var reverseGeocodeTask: Task<Void, Never>?
    @StateObject private var locationService = LocationPermissionRequester()
    @State private var searchService = DropOffSearchService()
    @StateObject private var socketService = SocketService.shared
    
    // NEW: Logout State
    @State private var showingLogoutAlert = false
    @State private var showingProfile = false
    @State private var showingBookingHistory = false
    @State private var showingCancellationReasons = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                mapView
                if isChoosingOnMap {
                    CenterDropOffPin()
                        .offset(y: -22)
                        .allowsHitTesting(false)
                }
                if !isSearchingDestination { overlayControls }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Group {
                    if let booking = socketService.activeBooking {
                        EmergencyTrackingPanel(
                            booking: booking,
                            isConnected: socketService.isConnected,
                            liveETA: trackingRoute?.expectedTravelTime,
                            liveDistance: trackingRoute?.distance,
                            isCancelling: isCancelling,
                            onCancel: { showingCancellationReasons = true },
                            onRecenter: focusTrackingRoute,
                            onDone: {
                                socketService.setActiveBooking(nil)
                                clearDropOff()
                            }
                        )
                        .frame(height: min(470, max(220, geometry.size.height * 0.60)))
                    } else {
                        PatientDestinationPanel(
                            query: dropOffQuery,
                            pickupTitle: locationService.address,
                            selectedDestination: selectedDropOff?.title,
                            isChoosingOnMap: isChoosingOnMap,
                            isResolving: isResolvingDestination,
                            locationMessage: locationService.locationMessage,
                            locationDenied: locationService.isDenied,
                            routeSummary: routeSummary,
                            searchMessage: searchMessage,
                            completions: completions,
                            onQueryChanged: updateDropOffQuery,
                            onSelect: selectCompletion,
                            onFocusChanged: { isSearchingDestination = $0 },
                            onChooseMap: startChoosingOnMap,
                            onConfirm: confirmMapLocation,
                            onContinue: { showingCareSelection = true },
                            onLocationHelp: {
                                if locationService.isDenied,
                                   let url = URL(string: UIApplication.openSettingsURLString) {
                                    openURL(url)
                                } else {
                                    locationService.requestAccessIfNeeded()
                                }
                            }
                        )
                        .frame(height: min(isSearchingDestination || !completions.isEmpty ? 480 : 395, max(240, geometry.size.height * 0.64)))
                    }
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .task(id: trackingRouteKey) { await updateTrackingRoute() }
        .onAppear {
            if !hasAppeared {
                hasAppeared = true
                locationService.requestAccessIfNeeded()
                searchService.onResultsChanged = { results in
                    completions = results
                    searchMessage = results.isEmpty && !dropOffQuery.isEmpty && selectedDropOff == nil && !isChoosingOnMap
                        ? "No matching places yet. Try a street, city, or hospital name." : nil
                }
                searchService.onError = { message in searchMessage = message }
            }
            socketService.connect()
            socketService.restoreActiveBooking()
        }
        .onDisappear {
            routeTask?.cancel()
            destinationTask?.cancel()
            if !AuthManager.shared.isAuthenticated { socketService.disconnect() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                locationService.requestAccessIfNeeded()
                socketService.connect()
            }
        }
        .onChange(of: socketService.activeBooking?.id) { _, bookingID in
            if bookingID != nil {
                showingCareSelection = false
                isSearchingDestination = false
            }
        }
        .sheet(isPresented: $showingCareSelection) {
            AmbulanceSelectionSheetView(
                dropOff: selectedDropOff,
                route: route,
                pickupCoordinate: locationService.coordinate,
                pickupTitle: locationService.address,
                onBack: { showingCareSelection = false },
                onBookingCreated: { _ in
                    showingCareSelection = false
                    isChoosingOnMap = false
                    completions = []
                    searchService.clear()
                    focusTrackingRoute()
                }
            )
            .presentationDetents([.large])
            .presentationBackground(Color.appSystemBackground)
            .presentationCornerRadius(30)
        }
        .fullScreenCover(isPresented: $showingProfile) { PatientProfileView() }
        .fullScreenCover(isPresented: $showingBookingHistory) { BookingHistoryView() }
        .alert("Log out?", isPresented: $showingLogoutAlert) {
            Button("Stay signed in", role: .cancel) {}
            Button("Log out", role: .destructive) { AuthManager.shared.signOut() }
        } message: {
            Text("You can sign back in to see your bookings.")
        }
        .alert("Couldn't complete that action", isPresented: Binding(
            get: { actionError != nil },
            set: { if !$0 { actionError = nil } }
        )) {
            Button("OK", role: .cancel) { actionError = nil }
        } message: {
            Text(actionError ?? "")
        }
        .confirmationDialog("Why are you cancelling?", isPresented: $showingCancellationReasons, titleVisibility: .visible) {
            ForEach(["Booked accidentally", "Ambulance taking too long", "Found another ambulance", "Emergency resolved"], id: \.self) { reason in
                Button(reason, role: .destructive) { cancelActiveBooking(reason: reason) }
            }
            Button("Keep booking", role: .cancel) {}
        }
    }

    private var routeSummary: String? {
        if isLoadingRoute { return "Calculating your route…" }
        guard let route else { return nil }
        return String(format: "%.1f km · %d min estimated journey", route.distance / 1000, max(1, Int(ceil(route.expectedTravelTime / 60))))
    }

    private var mapView: some View {
        Map(position: $cameraPosition) {
            UserAnnotation()

            if let destination = activeDestination, !isChoosingOnMap {
                Marker(destination.title, coordinate: destination.coordinate)
                    .tint(socketService.activeBooking?.status == "accepted" ? .black : .red)
            }

            if let activeBooking = socketService.activeBooking,
               activeBooking.status != "searching",
               let ambulanceCoordinate = ambulanceCoordinate(for: activeBooking) {
                Marker("Ambulance", systemImage: "cross.case.fill", coordinate: ambulanceCoordinate)
                    .tint(.red)
            }

            if let activeBooking = socketService.activeBooking,
               activeBooking.status == "searching",
               let pickup = pickupCoordinate(for: activeBooking) {
                Annotation("Pickup", coordinate: pickup) {
                    SearchingMapPin()
                }
            }

            if let activeRoute = socketService.activeBooking == nil ? route : trackingRoute, !isChoosingOnMap {
                MapPolyline(activeRoute)
                    .stroke(.blue, lineWidth: 6)
            }
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, colorScheme)
        .onMapCameraChange(frequency: .continuous) { _ in
            guard isChoosingOnMap, dropOffQuery != "Locating..." else { return }
            dropOffQuery = "Locating..."
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            visibleRegion = context.region
            guard isChoosingOnMap else { return }
            reverseGeocode(coordinate: context.region.center)
        }
        .ignoresSafeArea(edges: .top)
    }

    private var overlayControls: some View {
        VStack {
            HStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(AppTheme.primaryGradient, in: RoundedRectangle(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(socketService.activeBooking == nil ? "RESQ" : (socketService.activeBooking?.status == "searching" ? "Finding a driver" : "Your ambulance"))
                            .font(.headline)
                            .lineLimit(1)
                        Text("Patient transport")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 4)
                Button { showingBookingHistory = true } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Booking history")
                Menu {
                    Button("My profile", systemImage: "person.crop.circle") { showingProfile = true }
                    Button("Booking history", systemImage: "clock.arrow.circlepath") { showingBookingHistory = true }
                    Divider()
                    Button("Log out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { showingLogoutAlert = true }
                } label: {
                    Image(systemName: "person.crop.circle")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Account menu")
            }
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(.primary)
            .padding(10)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.border))
            .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
            .padding(.top, 10)
            Spacer(minLength: 8)
            HStack {
                Spacer()
                floatingButton(systemName: "location.fill", color: .blue) {
                    if socketService.activeBooking != nil {
                        focusTrackingRoute()
                    } else {
                        cameraPosition = .userLocation(fallback: .automatic)
                    }
                }
                .accessibilityLabel("Recenter map")
            }
            .padding(.bottom, 14)
        }
        .frame(maxWidth: 740)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
    }

    private func ambulanceCoordinate(for booking: BookingRequest) -> CLLocationCoordinate2D? {
        if let latitude = booking.driverLatitude,
           let longitude = booking.driverLongitude {
            return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }

        return nil
    }

    private var activeDestination: DropOffLocation? {
        if let booking = socketService.activeBooking {
            return DropOffLocation(
                title: booking.dropOffTitle,
                coordinate: CLLocationCoordinate2D(latitude: booking.dropOffLatitude, longitude: booking.dropOffLongitude)
            )
        }
        return selectedDropOff
    }

    private func pickupCoordinate(for booking: BookingRequest) -> CLLocationCoordinate2D? {
        if let pickup = booking.pickupLocation,
           abs(pickup.latitude) > 0.0001 || abs(pickup.longitude) > 0.0001 {
            return CLLocationCoordinate2D(latitude: pickup.latitude, longitude: pickup.longitude)
        }
        return locationService.coordinate
    }

    private var trackingRouteKey: String {
        guard let booking = socketService.activeBooking else { return "idle" }
        return "\(booking.id):\(booking.status):\(Int((booking.driverLatitude ?? 0) * 1000)):\(Int((booking.driverLongitude ?? 0) * 1000))"
    }

    private func updateTrackingRoute() async {
        trackingRoute = nil
        guard let booking = socketService.activeBooking,
              let latitude = booking.driverLatitude,
              let longitude = booking.driverLongitude,
              ["accepted", "en_route", "picked_up", "heading_to_hospital"].contains(booking.status) else { return }

        let destination: CLLocationCoordinate2D
        if ["picked_up", "heading_to_hospital"].contains(booking.status) {
            destination = CLLocationCoordinate2D(latitude: booking.dropOffLatitude, longitude: booking.dropOffLongitude)
        } else {
            guard let pickup = pickupCoordinate(for: booking) else { return }
            destination = pickup
        }

        let request = MKDirections.Request()
        request.source = MKMapItem(location: CLLocation(latitude: latitude, longitude: longitude), address: nil)
        request.destination = MKMapItem(location: CLLocation(latitude: destination.latitude, longitude: destination.longitude), address: nil)
        request.transportType = .automobile
        guard let fetchedRoute = try? await MKDirections(request: request).calculate().routes.first,
              !Task.isCancelled else { return }
        trackingRoute = fetchedRoute
    }



    private func cancelActiveBooking(reason: String) {
        guard let bookingId = socketService.activeBooking?.id, !isCancelling else { return }
        isCancelling = true
        Task {
            defer { isCancelling = false }
            do {
                _ = try await BookingManager.shared.cancelBooking(bookingId: bookingId, reason: reason)
                if socketService.activeBooking?.id == bookingId {
                    socketService.setActiveBooking(nil)
                    clearDropOff()
                }
            } catch {
                actionError = error.localizedDescription
            }
        }
    }



    private func focusTrackingRoute() {
        guard let route = trackingRoute ?? route else {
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
                        .fill(.regularMaterial)
                )
                .overlay(
                    Circle()
                        .stroke(LinearGradient(colors: [.white.opacity(0.8), .white.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 15, y: 8)
                .shadow(color: color.opacity(0.15), radius: 20, y: 10)
        }
        .buttonStyle(ScaleButtonStyle())
    }



    private func startChoosingOnMap() {
        destinationTask?.cancel()
        routeTask?.cancel()
        searchService.clear()
        searchMessage = nil
        isResolvingDestination = false
        isLoadingRoute = false
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            isChoosingOnMap = true
            selectedDropOff = nil
            route = nil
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
        destinationTask?.cancel()
        routeTask?.cancel()
        reverseGeocodeTask?.cancel()
        isResolvingDestination = false
        isLoadingRoute = false
        searchMessage = nil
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
        destinationTask?.cancel()
        reverseGeocodeTask?.cancel()
        dropOffQuery = completion.title
        completions = []
        searchService.clear()
        searchMessage = nil
        isResolvingDestination = true

        destinationTask = Task {
            let request = MKLocalSearch.Request(completion: completion)
            do {
                let response = try await MKLocalSearch(request: request).start()
                guard !Task.isCancelled else { return }
                guard let item = response.mapItems.first else {
                    isResolvingDestination = false
                    searchMessage = "That destination couldn't be found. Try another result."
                    return
                }
                await MainActor.run {
                    isResolvingDestination = false
                    selectDropOff(title: item.name ?? completion.title, coordinate: item.location.coordinate)
                }
            } catch {
                guard !Task.isCancelled else { return }
                isResolvingDestination = false
                searchMessage = "Couldn't load this destination. Check your connection and try again."
            }
        }
    }

    private func selectDropOff(title: String, coordinate: CLLocationCoordinate2D) {
        reverseGeocodeTask?.cancel()
        searchMessage = nil
        selectedDropOff = DropOffLocation(title: title, coordinate: coordinate)
        dropOffQuery = title
        isChoosingOnMap = false
        completions = []
        searchService.clear()
        fetchRoute()
    }

    private func clearDropOff() {
        destinationTask?.cancel()
        routeTask?.cancel()
        reverseGeocodeTask?.cancel()
        searchMessage = nil
        isLoadingRoute = false
        isResolvingDestination = false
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



    private func fetchRoute() {
        guard let selectedDropOff else { return }
        routeTask?.cancel()
        isLoadingRoute = true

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

        routeTask = Task {
            let directions = MKDirections(request: request)
            do {
                let response = try await directions.calculate()
                guard !Task.isCancelled else { return }
                isLoadingRoute = false
                guard let fetchedRoute = response.routes.first else { return }
                await MainActor.run {
                    withAnimation(.easeInOut(duration: 0.65)) {
                        route = fetchedRoute
                        cameraPosition = .region(MKCoordinateRegion(fetchedRoute.polyline.boundingMapRect))
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                isLoadingRoute = false
                searchMessage = "Route preview unavailable. Your selected destination is saved."
            }
        }
    }
}

// MARK: - Subviews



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
    }
}



// Removed redundant old inputs view models

// MARK: - Ambulance Selection Sheet (Integrated)
struct AmbulanceSelectionSheetView: View {
    let dropOff: DropOffLocation?
    let route: MKRoute?
    let pickupCoordinate: CLLocationCoordinate2D?
    let pickupTitle: String
    let onBack: () -> Void
    let onBookingCreated: (String) -> Void
    
    @State private var selectedTier: AmbulanceTier = .bls
    @State private var selectedProviderType: ProviderType = .privateAmbulance
    @State private var selectedAddons: Set<EquipmentAddon> = []
    @State private var removedIncludedEquipment: Set<String> = []
    @State private var isBooking = false
    @State private var isRequestingQuote = false
    @State private var currentQuote: FareQuote?
    @State private var bookingAlert: BookingAlert?
    
    let availableAddons = [
        EquipmentAddon(facilityCode: "oxygen", name: "Oxygen", icon: "wind", category: "Respiratory"),
        EquipmentAddon(facilityCode: "ventilator", name: "Ventilator", icon: "lungs.fill", category: "Respiratory"),
        EquipmentAddon(facilityCode: "cardiac_monitor", name: "Cardiac monitor", icon: "waveform.path.ecg", category: "Monitoring"),
        EquipmentAddon(facilityCode: "trained_attendant", name: "Trained attendant", icon: "person.badge.shield.checkmark", category: "Medical staff"),
        EquipmentAddon(facilityCode: "paramedic", name: "Paramedic", icon: "cross.case.fill", category: "Medical staff"),
        EquipmentAddon(facilityCode: "wheelchair_support", name: "Wheelchair support", icon: "figure.roll", category: "Mobility"),
        EquipmentAddon(facilityCode: "other_approved_equipment", name: "Other approved equipment", icon: "shippingbox.fill", category: "Specialized")
    ]

    private var groupedAddons: [(category: String, addons: [EquipmentAddon])] {
        Dictionary(grouping: availableAddons, by: { $0.category })
            .map { (category: $0.key, addons: $0.value) }
            .sorted { $0.category < $1.category }
    }
    
    private var requestedFacilityCodes: [String] {
        let suggested = selectedTier.includedEquipment
            .filter { !removedIncludedEquipment.contains($0) }
            .map { facilityCode(for: $0) }
        return Array(Set(suggested + selectedAddons.map(\.facilityCode))).sorted()
    }

    private var canBook: Bool {
        dropOff != nil && !isBooking && !isRequestingQuote
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Button(action: onBack) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.primary)
                        .frame(width: 42, height: 42)
                        .background(Color.appSecondarySystemBackground, in: Circle())
                }
                .disabled(isBooking)
                .accessibilityLabel("Back to destination")

                VStack(alignment: .leading, spacing: 2) {
                    Text("Select an ambulance")
                        .font(.title2.weight(.semibold))
                    Text("Compare care options and estimated fares")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 14)
            
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let dropOff {
                        HStack(spacing: 12) {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(AppTheme.accent)
                                .frame(width: 38, height: 38)
                                .background(AppTheme.accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Destination")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(dropOff.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .lineLimit(2)
                                if let route {
                                    Text(String(format: "%.1f km · %d min route", route.distance / 1000, max(1, Int(ceil(route.expectedTravelTime / 60)))))
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(AppTheme.inset.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.border))
                        .padding(.horizontal, 20)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Verified provider type")
                                .font(.headline)
                            Spacer()
                            Label("RESQ verified", systemImage: "checkmark.seal.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.successText)
                        }
                        Picker("Provider type", selection: $selectedProviderType) {
                            ForEach(ProviderType.allCases) { provider in
                                Text(provider.title).tag(provider)
                            }
                        }
                        .pickerStyle(.menu)
                        .onChange(of: selectedProviderType) { _, provider in
                            if provider == .medicalTransport { selectedTier = .bls }
                            currentQuote = nil
                        }
                        Text(selectedProviderType.detail)
                            .font(.footnote)
                            .foregroundStyle(selectedProviderType == .medicalTransport ? AppTheme.accentText : .secondary)
                    }
                    .padding(16)
                    .background(AppTheme.inset.opacity(0.65), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.border))
                    .padding(.horizontal, 20)

                    HStack {
                        Text("Ambulance type")
                            .font(.headline)
                        Spacer()
                        Text("4 options")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, -10)

                    VStack(spacing: 10) {
                        ForEach(AmbulanceTier.allCases, id: \.self) { tier in
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    selectedTier = tier
                                    selectedAddons.removeAll()
                                    removedIncludedEquipment.removeAll()
                                    currentQuote = nil
                                }
                            } label: {
                                TierCardView(tier: tier, isSelected: selectedTier == tier)
                            }
                            .buttonStyle(.plain)
                            .disabled(selectedProviderType == .medicalTransport && tier != .bls)
                            .opacity(selectedProviderType == .medicalTransport && tier != .bls ? 0.45 : 1)
                            .accessibilityLabel("\(tier.rawValue), \(tier.fullName)")
                            .accessibilityAddTraits(selectedTier == tier ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    // 2. Included Facilities
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Included equipment")
                                .font(.headline)
                            Spacer()
                            Text("Customize included care")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 20)
                        
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 145), spacing: 10, alignment: .leading)],
                            alignment: .leading,
                            spacing: 10
                        ) {
                            ForEach(selectedTier.includedEquipment, id: \.self) { item in
                                IncludedFacilityChip(
                                    title: item,
                                    isIncluded: !removedIncludedEquipment.contains(item)
                                ) {
                                    withAnimation(.snappy) {
                                        if removedIncludedEquipment.contains(item) {
                                            removedIncludedEquipment.remove(item)
                                        } else {
                                            removedIncludedEquipment.insert(item)
                                        }
                                        currentQuote = nil
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                    }
                    
                    // 3. Add-ons
                    ForEach(Array(groupedAddons.enumerated()), id: \.element.category) { index, group in
                        if index > 0 {
                            Divider().padding(.horizontal, 20)
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.category)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .fontWeight(.semibold)
                            ForEach(group.addons) { addon in
                                AddonRow(addon: addon, isSelected: selectedAddons.contains(addon)) {
                                    withAnimation(.snappy) {
                                        if selectedAddons.contains(addon) {
                                            selectedAddons.remove(addon)
                                        } else {
                                            selectedAddons.insert(addon)
                                        }
                                        currentQuote = nil
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)
                    }
                }
                .padding(.bottom, 24)
            }
            
            // Bottom Booking Bar
            VStack(spacing: 12) {
                if let currentQuote {
                    FareQuoteSummaryView(quote: currentQuote)
                }

                Button {
                    if currentQuote == nil {
                        requestQuote()
                    } else {
                        confirmQuotedBooking()
                    }
                } label: {
                    HStack(spacing: 10) {
                        if isBooking || isRequestingQuote { ProgressView().tint(.white) }
                        Text(buttonTitle)
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        canBook ? AppTheme.accent : Color.gray.opacity(0.35),
                        in: RoundedRectangle(cornerRadius: 14)
                    )
                }
                .disabled(!canBook)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(
                Rectangle()
                    .fill(Color.appSystemBackground)
                    .overlay(alignment: .top) { Divider() }
            )
            .animation(.snappy, value: currentQuote?.quoteId)
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .interactiveDismissDisabled(isBooking)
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

    private var buttonTitle: String {
        if isRequestingQuote { return "Calculating secure quote…" }
        if isBooking { return "Confirming request…" }
        if let quote = currentQuote, quote.expiresAt <= Date() { return "Quote expired · Refresh" }
        return currentQuote == nil ? "Review itemized fare" : "Confirm ambulance request"
    }

    private func requestQuote() {
        guard !isRequestingQuote else { return }
        guard let dropOff else {
            bookingAlert = BookingAlert(
                title: "Choose destination",
                message: "Please select a hospital or drop-off location before booking.",
                isSuccess: false
            )
            return
        }

        guard let pickupCoordinate else {
            bookingAlert = BookingAlert(
                title: "Pickup location unavailable",
                message: "Allow location access and wait for your current position before requesting an ambulance.",
                isSuccess: false
            )
            return
        }

        isRequestingQuote = true

        Task {
            do {
                let quote = try await BookingManager.shared.createFareQuote(
                    pickupTitle: pickupTitle,
                    pickupLatitude: pickupCoordinate.latitude,
                    pickupLongitude: pickupCoordinate.longitude,
                    dropOffTitle: dropOff.title,
                    dropOffLatitude: dropOff.coordinate.latitude,
                    dropOffLongitude: dropOff.coordinate.longitude,
                    ambulanceTier: selectedTier.rawValue,
                    providerType: selectedProviderType,
                    requestedFacilities: requestedFacilityCodes
                )

                await MainActor.run {
                    isRequestingQuote = false
                    currentQuote = quote
                }
            } catch {
                await MainActor.run {
                    isRequestingQuote = false
                    bookingAlert = BookingAlert(
                        title: "Quote unavailable",
                        message: error.localizedDescription,
                        isSuccess: false
                    )
                }
            }
        }
    }

    private func confirmQuotedBooking() {
        guard let quote = currentQuote else { requestQuote(); return }
        guard quote.expiresAt > Date() else {
            currentQuote = nil
            requestQuote()
            return
        }
        guard !isBooking else { return }
        isBooking = true
        Task {
            do {
                let booking = try await BookingManager.shared.confirmBooking(quoteId: quote.quoteId)
                await MainActor.run {
                    isBooking = false
                    SocketService.shared.setActiveBooking(booking)
                    onBookingCreated(booking.id)
                }
            } catch {
                await MainActor.run {
                    isBooking = false
                    currentQuote = nil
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

private struct FareQuoteSummaryView: View {
    let quote: FareQuote

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("Backend quote · Policy v\(quote.pricingPolicyVersion)", systemImage: "checkmark.shield.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.successText)
                Spacer()
                TimelineView<PeriodicTimelineSchedule, Text>(.periodic(from: Date(), by: 1.0)) { context in
                    let seconds = max(0, Int(quote.expiresAt.timeIntervalSince(context.date)))
                    Text(seconds > 0 ? "\(seconds / 60):\(String(format: "%02d", seconds % 60))" : "Expired")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundColor(seconds > 60 ? .secondary : .red)
                }
            }
            fareRow("Base fare", quote.baseFarePaise)
            fareRow(String(format: "Distance · %.1f km", quote.distanceMeters / 1000), quote.distanceFarePaise)
            fareRow("Requested facilities", quote.facilityFarePaise)
            if quote.nightChargePaise > 0 { fareRow("Night charge", quote.nightChargePaise) }
            Divider()
            fareRow("Estimated gross fare", quote.grossFarePaise, emphasized: true)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Maximum payable")
                        .font(.caption.weight(.semibold))
                    Text("Necessary care is never removed to meet the cap.")
                        .font(.caption2)
                }
                Spacer()
                Text(formatPaise(quote.patientPayablePaise)).font(.title3.weight(.bold))
            }
            .foregroundStyle(AppTheme.accentText)
            .padding(10)
            .background(AppTheme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            if quote.subsidyPaise > 0 {
                Label("Verified assistance covers \(formatPaise(quote.subsidyPaise)).", systemImage: "heart.circle.fill")
                    .font(.caption).foregroundStyle(AppTheme.successText)
            }
            Text("Used facilities are finalized at the provider’s approved rate. Waiting or documented toll conditions may apply.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func fareRow(_ title: String, _ amount: Int, emphasized: Bool = false) -> some View {
        HStack {
            Text(title).foregroundColor(emphasized ? .primary : .secondary)
            Spacer()
            Text(formatPaise(amount)).fontWeight(emphasized ? .bold : .medium)
        }
        .font(.subheadline)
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
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: iconName)
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(isSelected ? AppTheme.accent : .secondary)
                .frame(width: 46, height: 46)
                .background(isSelected ? AppTheme.accent.opacity(0.08) : AppTheme.inset, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(tier.rawValue).font(.headline)
                    Spacer(minLength: 6)
                    Text("Server priced")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.successText)
                }
                Text(tier.fullName).font(.subheadline).foregroundStyle(.secondary)
                if isSelected {
                    Text(tier.description)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 3)
                }
            }
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundStyle(isSelected ? AppTheme.accent : Color.secondary.opacity(0.4))
                .padding(.top, 2)
        }
        .foregroundStyle(.primary)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelected ? AppTheme.accent.opacity(0.025) : AppTheme.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(isSelected ? AppTheme.accent : AppTheme.border, lineWidth: isSelected ? 1.5 : 1))
    }
}

struct IncludedFacilityChip: View {
    let title: String
    let isIncluded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: isIncluded ? "checkmark.circle.fill" : "minus.circle.fill")
                    .foregroundColor(isIncluded ? .green : .red.opacity(0.7))
                    .font(.system(size: 16, weight: .semibold))

                Text(title)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(isIncluded ? .primary : .secondary)
                    .strikethrough(!isIncluded, color: .secondary.opacity(0.6))

                Text(isIncluded ? "Requested" : "Not requested")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(isIncluded ? AppTheme.successText : .secondary)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .background(isIncluded ? Color(uiColor: .systemGray6) : Color.red.opacity(0.08))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isIncluded ? Color.clear : Color.red.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isIncluded ? "Remove \(title)" : "Add \(title)")
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isIncluded)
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
                    .frame(width: 32, height: 32)
                    .background(isSelected ? Color.blue.opacity(0.15) : Color.clear)
                    .clipShape(Circle())
                
                Text(addon.name)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(isSelected ? .primary : .secondary)
                
                Spacer()
                
                Text(isSelected ? "Requested" : "Add")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(isSelected ? AppTheme.successText : .secondary)
                
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundColor(isSelected ? .blue : .gray.opacity(0.4))
            }
            .padding(14)
            .background(isSelected ? Color.blue.opacity(0.06) : Color(uiColor: .systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? Color.blue.opacity(0.3) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }
}

#Preview {
    RideBookingView()
}
