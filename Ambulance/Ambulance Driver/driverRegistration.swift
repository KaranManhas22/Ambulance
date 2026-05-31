import SwiftUI
import Foundation

// Defines the tiers of ambulances
enum AmbulanceCategory: String, CaseIterable {
    case bls = "BLS (Basic Life Support)"
    case als = "ALS (Advanced Life Support)"
    case icu = "ICU (Intensive Care Unit)"
    case neonatal = "Neonatal/Pediatric"
}

// Defines how an equipment option is structured
struct EquipmentOption: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let category: String
}

struct DriverRegistrationView: View {
    // Personal Details
    @State private var fullName = ""
    @State private var phoneNumber = ""
    @State private var licenseNumber = ""
    @State private var experienceYears = 0
    
    // Vehicle Details
    @State private var vehicleRegistration = ""
    @State private var selectedCategory: AmbulanceCategory = .bls
    
    // Services / Equipment
    @State private var selectedEquipment: Set<String> = []
    
    // UI States for Firebase Submission
    @State private var isSubmitting = false
    @State private var showAlert = false
    @State private var alertMessage = ""
    
    // Master list of equipment
    let allEquipment: [EquipmentOption] = [
        EquipmentOption(name: "Oxygen Cylinder", category: "Basic"),
        EquipmentOption(name: "First Aid Kit", category: "Basic"),
        EquipmentOption(name: "Stretcher & Wheelchair", category: "Basic"),
        EquipmentOption(name: "Defibrillator (AED)", category: "Advanced"),
        EquipmentOption(name: "ECG Monitor", category: "Advanced"),
        EquipmentOption(name: "Ventilator", category: "Advanced"),
        EquipmentOption(name: "Infant Incubator", category: "Specialized"),
        EquipmentOption(name: "Syringe/Infusion Pump", category: "Specialized")
    ]
    
    var equipmentByCategory: [String: [EquipmentOption]] {
        Dictionary(grouping: allEquipment, by: { $0.category })
    }

    var body: some View {
        NavigationView {
            Form {
                // ... [Keep Sections 1, 2, and 3 exactly the same as the previous code] ...
                
                // MARK: - 4. Submit Button
                Section {
                    Button(action: {
                        submitToFirebase()
                    }) {
                        HStack {
                            Spacer()
                            if isSubmitting {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Complete Registration")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.vertical, 8)
                    }
                    .listRowBackground(isFormValid ? Color.blue : Color.gray.opacity(0.5))
                    .disabled(!isFormValid || isSubmitting)
                }
            }
            .navigationTitle("Driver Onboarding")
            .navigationBarTitleDisplayMode(.inline)
            .alert(isPresented: $showAlert) {
                Alert(title: Text("Registration Status"), message: Text(alertMessage), dismissButton: .default(Text("OK")))
            }
        }
    }
    
    private func toggleEquipment(_ name: String) {
        if selectedEquipment.contains(name) {
            selectedEquipment.remove(name)
        } else {
            selectedEquipment.insert(name)
        }
    }
    
    private var isFormValid: Bool {
        !fullName.isEmpty && !phoneNumber.isEmpty && !licenseNumber.isEmpty && !vehicleRegistration.isEmpty
    }
    
    // MARK: - Firebase Integration
    private func submitToFirebase() {
        // 1. Show loading spinner
        isSubmitting = true
        
        // 2. Create the data model from the UI state
        let newDriver = DriverProfile(
            fullName: fullName,
            phoneNumber: phoneNumber,
            licenseNumber: licenseNumber,
            experienceYears: experienceYears,
            vehicleRegistration: vehicleRegistration,
            category: selectedCategory.rawValue,
            equipment: Array(selectedEquipment), // Convert Set back to Array for Firestore
            createdAt: Date()
        )
        
        // 3. Push to Firebase asynchronously
        Task {
            do {
                try await FirebaseManager.shared.registerDriver(profile: newDriver)
                
                // Switch back to Main thread for UI updates
                await MainActor.run {
                    isSubmitting = false
                    alertMessage = "Driver registered successfully!"
                    showAlert = true
                    resetForm() // Clear the form after success
                }
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    alertMessage = "Failed to register: \(error.localizedDescription)"
                    showAlert = true
                }
            }
        }
    }
    
    private func resetForm() {
        fullName = ""
        phoneNumber = ""
        licenseNumber = ""
        experienceYears = 0
        vehicleRegistration = ""
        selectedCategory = .bls
        selectedEquipment.removeAll()
    }
}
