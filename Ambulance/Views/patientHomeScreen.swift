import SwiftUI
import CoreLocation
import MapKit

class LocationPermissionRequester: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    var onPermissionGranted: (() -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 25
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            onPermissionGranted?()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let freshness = -location.timestamp.timeIntervalSinceNow
        if freshness < 20 {
            // Handle fresh location update
        }
    }
}

class DropOffSearchService: NSObject, MKLocalSearchCompleterDelegate {
    private var completer = MKLocalSearchCompleter()
    private var pendingUpdate: DispatchWorkItem?

    override init() {
        super.init()
        completer.delegate = self
    }

    func updateQuery(_ query: String, region: MKCoordinateRegion?) {
        pendingUpdate?.cancel()
        let work = DispatchWorkItem { [weak self] in
            if let region = region {
                self?.completer.region = region
            }
            self?.completer.queryFragment = query.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        pendingUpdate = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }
}

struct RideBookingView: View {
    @State private var dropOffQuery: String = ""
    @State private var isChoosingOnMap: Bool = false
    @State private var lastReverseGeocodeAt: Date?

    func reverseGeocode(coordinate: CLLocationCoordinate2D) {
        if let last = lastReverseGeocodeAt, Date().timeIntervalSince(last) < 0.5 { return }
        lastReverseGeocodeAt = Date()

        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        // Reverse geocode logic here
    }

    func updateDropOffQuery(_ query: String) {
        dropOffQuery = query
        if isChoosingOnMap { return }
        // Additional search issuing logic
    }

    @State private var isLoadingRoute = false
    @State private var searchMessage: String = ""

    func fetchRoute() {
        Task {
            await MainActor.run {
                isLoadingRoute = true
            }
            do {
                // directions.calculate() happens off main thread
                let directions = MKDirections(request: MKDirections.Request())
                _ = try await directions.calculate()
                await MainActor.run {
                    isLoadingRoute = false
                    searchMessage = ""
                }
            } catch {
                await MainActor.run {
                    isLoadingRoute = false
                    searchMessage = "Failed to fetch route"
                }
            }
        }
    }

    @State private var trackingRoute: MKRoute?
    @State private var trackingRouteKey: String?

    var body: some View {
        Map()
            .onMapCameraChange(frequency: .continuous) { _ in
                guard dropOffQuery != "Locating..." else { return }
                dropOffQuery = "Locating..."
            }
            .task(id: trackingRouteKey) {
                await MainActor.run {
                    trackingRoute = nil
                }
                if let key = trackingRouteKey {
                    // fetch route for key asynchronously
                    let fetchedRoute = MKRoute() // placeholder for fetched route
                    await MainActor.run {
                        trackingRoute = fetchedRoute
                    }
                }
            }
    }

    var floatingButton: some View {
        Button(action: {}) {
            Image(systemName: "plus")
                .contentShape(Rectangle())
        }
    }
}
