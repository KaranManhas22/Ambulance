#if DEBUG
import SwiftUI
import MapKit

/// Read-only sample screens for simulator visual checks; excluded from Release builds.
struct DebugDesignPreview: View {
    private let pickup = CLLocationCoordinate2D(latitude: 31.326, longitude: 75.577)
    private let destination = CLLocationCoordinate2D(latitude: 31.350, longitude: 75.570)
    private var screen: String {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "--ui-preview"), arguments.indices.contains(index + 1) else { return "home" }
        return arguments[index + 1]
    }

    var body: some View {
        GeometryReader { geometry in
            if screen == "login" {
                NavigationStack { LoginScreen() }
            } else if screen == "role-selection" {
                RegistrationRoleSheet(onPatient: {}, onDriver: {})
                    .allowsHitTesting(false)
            } else if screen == "patient-registration" {
                NavigationStack { UserRegistrationView() }
                    .allowsHitTesting(false)
            } else if screen == "driver-registration" {
                NavigationStack { DriverRegistrationView() }
                    .allowsHitTesting(false)
            } else if screen == "driver-home" {
                DriverHomeScreen()
                    .allowsHitTesting(false)
            } else if screen == "driver-online" {
                DriverHomeScreen(previewOnline: true)
                    .allowsHitTesting(false)
            } else if screen == "driver" {
                DriverNavigationView(booking: sampleBooking, speed: nil, isUpdating: false,
                                     errorMessage: nil, onDismissError: {}, onClose: {}, onAdvance: { _ in })
            } else if screen == "care" {
                AmbulanceSelectionSheetView(
                    dropOff: DropOffLocation(title: "Sacred Heart Hospital", coordinate: destination),
                    route: nil, pickupCoordinate: pickup, pickupTitle: "Wali Road, Jalandhar",
                    onBack: {}, onBookingCreated: { _ in }
                )
                .allowsHitTesting(false)
            } else {
                Map(initialPosition: .region(MKCoordinateRegion(center: pickup, span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)))) {
                    Marker("Pickup", coordinate: pickup).tint(AppTheme.accent)
                    Marker("Hospital", coordinate: destination).tint(.blue)
                }
                .mapStyle(.standard(elevation: .flat, emphasis: .muted))
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if screen == "home" {
                        PatientDestinationPanel(
                            query: "Sacred Heart Hospital", pickupTitle: "Wali Road, Jalandhar",
                            selectedDestination: "Sacred Heart Hospital", isChoosingOnMap: false,
                            isResolving: false, locationMessage: nil, locationDenied: false,
                            routeSummary: "4.8 km · 12 min estimated journey", searchMessage: nil,
                            completions: [], onQueryChanged: { _ in }, onSelect: { _ in },
                            onFocusChanged: { _ in }, onChooseMap: {}, onConfirm: {},
                            onContinue: {}, onLocationHelp: {}
                        )
                        .frame(height: min(395, geometry.size.height * 0.64))
                    } else {
                        EmergencyTrackingPanel(
                            booking: sampleBooking, isConnected: true,
                            liveETA: screen == "tracking" ? 240 : nil,
                            liveDistance: screen == "tracking" ? 1200 : nil,
                            isCancelling: false, onCancel: {}, onRecenter: {}, onDone: {}
                        )
                        .frame(height: min(470, geometry.size.height * 0.6))
                    }
                }
                .safeAreaInset(edge: .top) {
                    Label("RESQ · Design preview", systemImage: "waveform.path.ecg")
                        .font(.headline)
                        .padding(14)
                        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                        .padding(.top, 8)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            Text("SAMPLE DATA")
                .font(.system(size: 8, weight: .bold))
                .padding(5)
                .background(.regularMaterial, in: Capsule())
                .padding(.trailing, 10)
        }
    }

    private var sampleBooking: BookingRequest {
        let status = screen == "search" ? "searching" : (screen == "complete" ? "completed" : "en_route")
        let data: [String: Any] = [
            "_id": "preview-booking", "patientId": "preview-patient",
            "pickupTitle": "Wali Road, Jalandhar", "dropOffTitle": "Sacred Heart Hospital",
            "dropOffLatitude": destination.latitude, "dropOffLongitude": destination.longitude,
            "ambulanceTier": "BLS", "includedEquipment": [], "removedIncludedEquipment": [], "addOns": [],
            "estimatedFare": 1500, "status": status,
            "createdAt": ISO8601DateFormatter().string(from: Date().addingTimeInterval(-24)),
            "driverName": "Preview driver", "driverVehicle": "Demo ambulance",
            "driverPhoneNumber": "+910000000000", "driverLatitude": 31.330, "driverLongitude": 75.576
        ]
        return try! JSONDecoder().decode(BookingRequest.self, from: JSONSerialization.data(withJSONObject: data))
    }
}
#endif
