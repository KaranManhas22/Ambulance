//
//  HomeScreen.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 30/05/26.
//

import SwiftUI
import MapKit
import CoreLocation

struct DropOffLocation: Identifiable {
    let id = UUID()
    let title: String
    let coordinate: CLLocationCoordinate2D
}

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

struct RideBookingView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var cameraPosition: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var isSheetPresented = true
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
            BottomSheetContentView(
                dropOffQuery: $dropOffQuery,
                selectedDropOffTitle: selectedDropOff?.title,
                isChoosingOnMap: $isChoosingOnMap,
                completions: completions,
                onQueryChanged: updateDropOffQuery,
                onCompletionSelected: selectCompletion,
                onClearDropOff: clearDropOff,
                onConfirmMapLocation: confirmMapLocation
            )
            .presentationDetents([.height(300), .large])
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
            print("Proceed to Ambulance Selection")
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

#Preview {
    RideBookingView()
}
