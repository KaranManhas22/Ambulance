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
                        .frame(height: min(isSearchingDestination || !completions.isEmpty ? 480 : 365, max(240, geometry.size.height * 0.64)))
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
        .environment(\.colorScheme, socketService.activeBooking == nil ? colorScheme : .dark)
        .onMapCameraChange(frequency: .continuous) { _ in
            guard isChoosingOnMap, dropOffQuery != "Locating..." else { return }
            dropOffQuery = "Locating..."
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            visibleRegion = context.region
            guard isChoosingOnMap else { return }
            reverseGeocode(coordinate: context.region.center)
        }
        .ignoresSafeArea()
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
                        Text("Emergency transport")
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
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
            .shadow(color: .black.opacity(0.08), radius: 12, y: 5)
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
                    Text("Choose your care")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text("Select the support your patient needs")
                        .font(.system(size: 12, weight: .medium))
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
                                .foregroundStyle(.red)
                                .frame(width: 38, height: 38)
                                .background(Color.red.opacity(0.1), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text("DESTINATION")
                                    .font(.system(size: 9, weight: .bold))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)
                                Text(dropOff.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .lineLimit(1)
                                if let route {
                                    Text(String(format: "%.1f km · %d min route", route.distance / 1000, max(1, Int(ceil(route.expectedTravelTime / 60)))))
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(Color.red.opacity(0.055))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.red.opacity(0.12)))
                        .padding(.horizontal, 20)
                    }

                    HStack {
                        Text("Ambulance type")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                        Spacer()
                        Text("Swipe to compare")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, -10)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(AmbulanceTier.allCases, id: \.self) { tier in
                                Button {
                                        withAnimation(.snappy) {
                                            selectedTier = tier
                                            selectedAddons.removeAll()
                                            removedIncludedEquipment.removeAll()
                                        }
                                } label: {
                                    TierCardView(tier: tier, isSelected: selectedTier == tier)
                                    }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(tier.rawValue), \(tier.fullName), \(formatINR(tier.basePrice))")
                                .accessibilityAddTraits(selectedTier == tier ? .isSelected : [])
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    // 2. Included Facilities
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Included Facilities")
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
                    ForEach(Array(groupedAddons.enumerated()), id: \.element.category) { index, group in
                        if index > 0 {
                            Divider().padding(.horizontal, 20)
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.category)
                                .font(.subheadline)
                                .foregroundColor(.red)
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
                .padding(.bottom, 24)
            }
            
            // Bottom Booking Bar
            VStack(spacing: 12) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Estimated Fare")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.secondary)
                        Text(formatINR(totalFare))
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .foregroundColor(.primary)
                            .contentTransition(.numericText())
                    }
                    
                    Spacer()
                    
                    Text("Fare estimate before dispatch")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Button(action: bookAmbulance) {
                    HStack(spacing: 10) {
                        if isBooking { ProgressView().tint(.white) }
                        Text(isBooking ? "Booking..." : "Book Now")
                        Image(systemName: "arrow.right")
                    }
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        LinearGradient(colors: canBook ? [Color(red: 1, green: 0.12, blue: 0.36), Color.red] : [Color.gray.opacity(0.35)], startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 18)
                    )
                    .shadow(color: canBook ? Color.red.opacity(0.23) : .clear, radius: 12, y: 5)
                }
                .disabled(!canBook)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(
                Rectangle()
                    .fill(Color.appSystemBackground)
                    .shadow(color: Color.black.opacity(0.08), radius: 15, y: -5)
            )
            .animation(.snappy, value: totalFare)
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

    private func bookAmbulance() {
        guard !isBooking else { return }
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

        isBooking = true

        Task {
            do {
                let booking = try await BookingManager.shared.createBooking(
                    pickupTitle: pickupTitle,
                    pickupLatitude: pickupCoordinate.latitude,
                    pickupLongitude: pickupCoordinate.longitude,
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
                    onBookingCreated(booking.id)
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
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(isSelected ? .red : .primary.opacity(0.7))
                    .frame(width: 44, height: 44)
                    .background(isSelected ? Color.red.opacity(0.12) : Color.gray.opacity(0.1))
                    .clipShape(Circle())
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.red)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            
            Spacer()
            
            VStack(alignment: .leading, spacing: 4) {
                Text(tier.rawValue)
                    .font(.title2.weight(.heavy))
                    .foregroundColor(isSelected ? .red : .primary)
                
                Text(tier.fullName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(isSelected ? .red.opacity(0.8) : .secondary)
            }
            
            Text(tier.description)
                .font(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            
            Spacer()
            
            Text("Base: \(formatINR(tier.basePrice))")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
        }
        .padding(16)
        .frame(width: 205)
        .frame(minHeight: 245)
        .background(Color.appSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(isSelected ? Color.red : Color.black.opacity(0.05), lineWidth: isSelected ? 2 : 1)
        )
        .shadow(color: isSelected ? Color.red.opacity(0.2) : Color.black.opacity(0.05), radius: 15, y: 8)
        .scaleEffect(isSelected ? 1.02 : 1.0)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: isSelected)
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
                Image(systemName: isIncluded ? "checkmark.circle.fill" : "minus.circle.fill")
                    .foregroundColor(isIncluded ? .green : .red.opacity(0.7))
                    .font(.system(size: 16, weight: .semibold))

                Text(title)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(isIncluded ? .primary : .secondary)
                    .strikethrough(!isIncluded, color: .secondary.opacity(0.6))

                if !isIncluded {
                    Text("-\(formatINR(credit))")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.red)
                }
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
                
                Text("+\(formatINR(addon.price))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(isSelected ? .primary : .secondary.opacity(0.7))
                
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
