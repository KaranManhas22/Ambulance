import SwiftUI
import MapKit
import CoreLocation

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
        case .bls: return 50.0
        case .als: return 120.0
        case .icu: return 250.0
        case .neonatal: return 200.0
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
        case "First Aid Kit", "BP Monitor", "SpO₂ Monitor", "Emergency Medicines": return 5
        case "Oxygen Cylinder", "Stretcher", "Cardiac Monitor", "Neonatal Monitor", "Temperature Control": return 10
        case "Defibrillator", "Syringe Pumps", "Infant Incubator": return 15
        case "Ventilator", "Advanced Ventilator", "Multi-Parameter Monitor", "ICU Bed", "Pediatric Ventilator": return 20
        default: return 5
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
    @Environment(\.dismiss) private var dismiss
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
                    AmbulanceSelectionSheetView(onBack: {
                        withAnimation(.spring()) {
                            currentStep = .location
                            sheetDetent = .height(300) // Shrink sheet back down
                        }
                    })
                }
            }
            .presentationDetents([.height(300), .large], selection: $sheetDetent)
            .presentationBackgroundInteraction(.enabled(upThrough: .height(300)))
            .presentationBackground(.regularMaterial)
            .presentationCornerRadius(30)
            .interactiveDismissDisabled()
        }
    }

    private var mapView: some View {
        Map(position: $cameraPosition) {
            UserAnnotation()

            if let selectedDropOff, !isChoosingOnMap {
                Marker(selectedDropOff.title, coordinate: selectedDropOff.coordinate)
                    .tint(.red)
            }

            if let route, !isChoosingOnMap {
                MapPolyline(route)
                    .stroke(.blue, lineWidth: 5)
            }
        }
        .onMapCameraChange(frequency: .continuous) { context in
            visibleRegion = context.region
            if isChoosingOnMap && dropOffQuery != "Locating..." {
                dropOffQuery = "Locating..."
            }
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            guard isChoosingOnMap else { return }
            reverseGeocode(coordinate: context.region.center)
        }
        .onTapGesture {
            startChoosingOnMap()
        }
        .ignoresSafeArea()
    }

    private var overlayControls: some View {
        VStack {
            HStack {
                floatingButton(systemName: "chevron.left", color: .primary) {
                    dismiss()
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 60)
            .offset(y: hasAppeared ? 0 : -18)
            .opacity(hasAppeared ? 1 : 0)

            Spacer()

            HStack {
                Spacer()
                floatingButton(systemName: "location.fill", color: .blue) {
                    withAnimation(.easeInOut(duration: 0.45)) {
                        cameraPosition = .userLocation(fallback: .automatic)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 330)
            .offset(y: hasAppeared ? 0 : 18)
            .opacity(hasAppeared ? 1 : 0)
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.85), value: hasAppeared)
    }

    private func floatingButton(systemName: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(color)
                .frame(width: 50, height: 50)
                .background(.regularMaterial)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    private func startChoosingOnMap() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            isChoosingOnMap = true
            route = nil
            currentStep = .location // Reset to location step if they interact with map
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
        VStack(alignment: .leading, spacing: 20) {
            Text("Where to?")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 20)
                .padding(.top, 24)

            inputFields

            if !completions.isEmpty {
                completionList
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
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
            .animation(.snappy, value: isChoosingOnMap)
            .animation(.snappy, value: selectedDropOffTitle)
        }
        .animation(.snappy, value: completions.count)
    }

    private var inputFields: some View {
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 2, height: 40)
                .padding(.leading, 39)

            VStack(spacing: 8) {
                PickupField()

                DropOffInputField(
                    text: $dropOffQuery,
                    selectedTitle: selectedDropOffTitle,
                    onTextChanged: onQueryChanged,
                    onClear: onClearDropOff
                )
            }
            .padding(.horizontal, 20)
        }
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
        (selectedDropOffTitle == nil && !isChoosingOnMap) ? Color.gray.opacity(0.5) : .black
    }

    private func primaryButtonAction() {
        if isChoosingOnMap {
            onConfirmMapLocation()
        } else {
            onProceedToAmbulance() // Trigger the transition
        }
    }
}

struct PickupField: View {
    var body: some View {
        HStack(spacing: 16) {
            Circle()
                .fill(.blue)
                .frame(width: 12, height: 12)
                .background(Circle().fill(.blue.opacity(0.2)).frame(width: 24, height: 24))

            VStack(alignment: .leading, spacing: 4) {
                Text("Pickup")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                Text("Current Location")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(Color.secondary.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct DropOffInputField: View {
    @Binding var text: String
    let selectedTitle: String?
    let onTextChanged: (String) -> Void
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 4)
                .fill(.black)
                .frame(width: 12, height: 12)
                .background(Circle().fill(.black.opacity(0.1)).frame(width: 24, height: 24))

            VStack(alignment: .leading, spacing: 4) {
                Text("Drop-off")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                TextField("Search hospital or address", text: $text)
                    .font(.system(size: 16, weight: selectedTitle == nil ? .regular : .semibold))
                    .foregroundColor(.primary)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)
                    .onChange(of: text) { _, newValue in
                        onTextChanged(newValue)
                    }
            }

            if !text.isEmpty {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Color.secondary.opacity(0.5))
                        .font(.system(size: 18))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(Color.secondary.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Ambulance Selection Sheet (Integrated)
struct AmbulanceSelectionSheetView: View {
    let onBack: () -> Void
    
    @State private var selectedTier: AmbulanceTier = .bls
    @State private var selectedAddons: Set<EquipmentAddon> = []
    @State private var removedIncludedEquipment: Set<String> = []
    
    let availableAddons = [
        EquipmentAddon(name: "ECG Monitor", icon: "waveform.path.ecg", category: "Monitoring", price: 20.0),
        EquipmentAddon(name: "Blood Glucose Monitor", icon: "drop.fill", category: "Monitoring", price: 10.0),
        EquipmentAddon(name: "BiPAP/CPAP", icon: "lungs.fill", category: "Respiratory", price: 40.0),
        EquipmentAddon(name: "Nebulizer", icon: "wind", category: "Respiratory", price: 15.0),
        EquipmentAddon(name: "Trauma Kit", icon: "cross.case.fill", category: "Emergency", price: 30.0),
        EquipmentAddon(name: "Spine Board", icon: "figure.walk", category: "Emergency", price: 25.0)
    ]
    
    var totalFare: Double {
        let removedEquipmentCredit = removedIncludedEquipment.reduce(0) { total, item in
            total + selectedTier.includedEquipmentCredit(for: item)
        }
        return max(0, selectedTier.basePrice - removedEquipmentCredit) + selectedAddons.reduce(0) { $0 + $1.price }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with Back Button
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.primary)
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
                        
                        ForEach(Dictionary(grouping: availableAddons, by: { $0.category }).keys.sorted(), id: \.self) { category in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(category)
                                    .font(.subheadline)
                                    .foregroundColor(.blue)
                                    .fontWeight(.semibold)
                                
                                ForEach(availableAddons.filter { $0.category == category }) { addon in
                                    AddonRow(addon: addon, isSelected: selectedAddons.contains(addon)) {
                                        if selectedAddons.contains(addon) {
                                            selectedAddons.remove(addon)
                                        } else {
                                            selectedAddons.insert(addon)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 10)
                        }
                    }
                }
                .padding(.bottom, 100)
            }
            
            // Bottom Booking Bar
            VStack {
                Divider()
                HStack {
                    VStack(alignment: .leading) {
                        Text("Estimated Fare")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Text("$\(totalFare, specifier: "%.2f")")
                            .font(.title2)
                            .fontWeight(.bold)
                    }
                    
                    Spacer()
                    
                    Button(action: { print("Booking Confirmed!") }) {
                        Text("Book Now")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .padding(.vertical, 16)
                            .padding(.horizontal, 32)
                            .background(Color.blue) // Changed to standard blue to match your existing UI
                            .cornerRadius(12)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .background(.regularMaterial)
        }
    }
}

// MARK: - Ambulance UI Helpers
struct TierCardView: View {
    let tier: AmbulanceTier
    let isSelected: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tier.rawValue)
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(isSelected ? .white : .primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.white)
                }
            }
            
            Text(tier.fullName)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(isSelected ? .white.opacity(0.9) : .secondary)
            
            Text(tier.description)
                .font(.caption2)
                .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            
            Spacer()
            
            Text("Base: $\(tier.basePrice, specifier: "%.0f")")
                .font(.subheadline)
                .fontWeight(.bold)
                .foregroundColor(isSelected ? .white : .primary)
        }
        .padding()
        .frame(width: 160, height: 160)
        .background(isSelected ? Color.blue : Color.secondary.opacity(0.1))
        .cornerRadius(16)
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
                    Text("-$\(credit, specifier: "%.0f")")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)
                }
            }
            .padding(.vertical, 8)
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
                
                Text("+$\(addon.price, specifier: "%.0f")")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundColor(isSelected ? .green : .gray)
            }
            .padding()
            .background(isSelected ? Color.blue.opacity(0.1) : Color.secondary.opacity(0.1))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct FlowLayout: View {
    let items: [String]
    let content: (String) -> AnyView
    
    init(items: [String], @ViewBuilder content: @escaping (String) -> some View) {
        self.items = items
        self.content = { item in AnyView(content(item)) }
    }
    
    var body: some View {
        var width = CGFloat.zero
        var height = CGFloat.zero
        
        return GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                ForEach(items, id: \.self) { item in
                    content(item)
                        .padding([.horizontal, .vertical], 4)
                        .alignmentGuide(.leading, computeValue: { d in
                            if (abs(width - d.width) > geometry.size.width) {
                                width = 0
                                height -= d.height
                            }
                            let result = width
                            if item == items.last! {
                                width = 0
                            } else {
                                width -= d.width
                            }
                            return result
                        })
                        .alignmentGuide(.top, computeValue: {d in
                            let result = height
                            if item == items.last! {
                                height = 0
                            }
                            return result
                        })
                }
            }
        }
        .frame(minHeight: 100)
    }
}
//
//#Preview {
//    RideBookingView()
//}
