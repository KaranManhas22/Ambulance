import SwiftUI
import Foundation
import FirebaseFirestore

// MARK: - Data Models
enum AmbulanceCategory: String, CaseIterable, Codable {
    case bls = "BLS (Basic Life Support)"
    case als = "ALS (Advanced Life Support)"
    case icu = "ICU (Intensive Care Unit)"
    case neonatal = "Neonatal/Pediatric"

    var shortTitle: String {
        switch self {
        case .bls: return "BLS"
        case .als: return "ALS"
        case .icu: return "ICU"
        case .neonatal: return "Neonatal"
        }
    }

    var icon: String {
        switch self {
        case .bls: return "cross.case.fill"
        case .als: return "heart.text.square.fill"
        case .icu: return "waveform.path.ecg"
        case .neonatal: return "figure.and.child.holdinghands"
        }
    }
}

struct EquipmentOption: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let category: String
}

struct DriverRegistration: Codable, Identifiable {
    @DocumentID var id: String?
    var fullName: String
    var phoneNumber: String
    var licenseNumber: String
    var experienceYears: Int
    var vehicleRegistration: String
    var category: String
    var equipment: [String]
    var createdAt: Date
}

// MARK: - Driver Registration Interface
struct DriverRegistrationView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var fullName = ""
    @State private var phoneNumber = ""
    @State private var licenseNumber = ""
    @State private var experienceYears = 0
    @State private var vehicleRegistration = ""
    @State private var selectedCategory: AmbulanceCategory = .bls
    @State private var selectedEquipment: Set<String> = []
    @State private var isSubmitting = false
    @State private var showAlert = false
    @State private var alertMessage = ""

    private let allEquipment: [EquipmentOption] = [
        EquipmentOption(name: "Oxygen Cylinder", category: "Basic"),
        EquipmentOption(name: "First Aid Kit", category: "Basic"),
        EquipmentOption(name: "Stretcher & Wheelchair", category: "Basic"),
        EquipmentOption(name: "Defibrillator (AED)", category: "Advanced"),
        EquipmentOption(name: "ECG Monitor", category: "Advanced"),
        EquipmentOption(name: "Ventilator", category: "Advanced"),
        EquipmentOption(name: "Infant Incubator", category: "Specialized"),
        EquipmentOption(name: "Syringe/Infusion Pump", category: "Specialized")
    ]

    private var equipmentGroups: [(category: String, items: [EquipmentOption])] {
        Dictionary(grouping: allEquipment, by: { $0.category })
            .map { (category: $0.key, items: $0.value) }
            .sorted { lhs, rhs in
                ["Basic", "Advanced", "Specialized"].firstIndex(of: lhs.category) ?? 0 < ["Basic", "Advanced", "Specialized"].firstIndex(of: rhs.category) ?? 0
            }
    }

    private var isFormValid: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        password.count >= 6 &&
        !fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !licenseNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !vehicleRegistration.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                DriverRegistrationHeader()

                DriverFormSection(title: "Account", subtitle: "Secure login details") {
                    DriverInputRow(icon: "envelope.fill", title: "Email Address", text: $email, keyboard: .emailAddress, capitalization: .never)
                    DriverSecureInputRow(icon: "lock.fill", title: "Password", text: $password)
                }

                DriverFormSection(title: "Driver Details", subtitle: "Identity and contact information") {
                    DriverInputRow(icon: "person.fill", title: "Full Name", text: $fullName, capitalization: .words)
                    DriverInputRow(icon: "phone.fill", title: "Phone Number", text: $phoneNumber, keyboard: .phonePad)
                    DriverInputRow(icon: "lanyardcard.fill", title: "Driving License Number", text: $licenseNumber, capitalization: .characters)

                    Stepper(value: $experienceYears, in: 0...50) {
                        Label("Experience: \(experienceYears) year\(experienceYears == 1 ? "" : "s")", systemImage: "star.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                    .tint(.red)
                    .padding(.vertical, 6)
                }

                DriverFormSection(title: "Ambulance", subtitle: "Vehicle and service type") {
                    DriverInputRow(icon: "car.side.fill", title: "Vehicle Registration Number", text: $vehicleRegistration, capitalization: .characters)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Category")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.secondary)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 138), spacing: 10)], spacing: 10) {
                            ForEach(AmbulanceCategory.allCases, id: \.self) { category in
                                DriverCategoryChip(
                                    category: category,
                                    isSelected: selectedCategory == category
                                ) {
                                    withAnimation(.snappy) {
                                        selectedCategory = category
                                    }
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                }

                DriverFormSection(title: "Equipment", subtitle: "Select what is available in your ambulance") {
                    ForEach(equipmentGroups, id: \.category) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.category)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.red)

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 10)], spacing: 10) {
                                ForEach(group.items) { equipment in
                                    DriverEquipmentChip(
                                        title: equipment.name,
                                        isSelected: selectedEquipment.contains(equipment.name)
                                    ) {
                                        withAnimation(.snappy) {
                                            toggleEquipment(equipment.name)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Spacer(minLength: 96)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Driver Registration")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            DriverSubmitBar(
                title: "Complete Registration",
                isEnabled: isFormValid,
                isSubmitting: isSubmitting,
                action: submitToFirebase
            )
        }
        .alert(isPresented: $showAlert) {
            Alert(
                title: Text("Registration Status"),
                message: Text(alertMessage),
                dismissButton: .default(Text("OK"))
            )
        }
    }

    private func toggleEquipment(_ name: String) {
        if selectedEquipment.contains(name) {
            selectedEquipment.remove(name)
        } else {
            selectedEquipment.insert(name)
        }
    }

    private func submitToFirebase() {
        isSubmitting = true

        let newDriver = DriverProfile(
            email: email,
            fullName: fullName,
            phoneNumber: phoneNumber,
            licenseNumber: licenseNumber,
            experienceYears: experienceYears,
            vehicleRegistration: vehicleRegistration,
            category: selectedCategory.rawValue,
            equipment: Array(selectedEquipment),
            createdAt: Date()
        )

        Task {
            do {
                try await FirebaseManager.shared.registerDriver(profile: newDriver, password: password)
                await MainActor.run {
                    isSubmitting = false
                    alertMessage = "Driver registered and credentials secured!"
                    showAlert = true
                    resetFormFields()
                }
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    alertMessage = error.localizedDescription
                    showAlert = true
                }
            }
        }
    }

    private func resetFormFields() {
        email = ""
        password = ""
        fullName = ""
        phoneNumber = ""
        licenseNumber = ""
        experienceYears = 0
        vehicleRegistration = ""
        selectedCategory = .bls
        selectedEquipment.removeAll()
    }
}

private struct DriverRegistrationHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.12))
                    .frame(width: 64, height: 64)
                Image(systemName: "cross.case.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundColor(.red)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Register your ambulance")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.primary)
                Text("Add verified driver, vehicle, and equipment details for emergency dispatch.")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DriverFormSection<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 20, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
            }

            VStack(spacing: 14) {
                content
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 12, y: 5)
        }
    }
}

private struct DriverInputRow: View {
    let icon: String
    let title: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var capitalization: TextInputAutocapitalization = .sentences

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.red)
                .frame(width: 28, height: 28)
                .background(Color.red.opacity(0.1))
                .clipShape(Circle())

            TextField(title, text: $text)
                .font(.system(size: 16, weight: .semibold))
                .keyboardType(keyboard)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct DriverSecureInputRow: View {
    let icon: String
    let title: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.red)
                .frame(width: 28, height: 28)
                .background(Color.red.opacity(0.1))
                .clipShape(Circle())

            SecureField(title, text: $text)
                .font(.system(size: 16, weight: .semibold))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct DriverCategoryChip: View {
    let category: AmbulanceCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: category.icon)
                Text(category.shortTitle)
                    .lineLimit(1)
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(isSelected ? .white : .primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? Color.red : Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct DriverEquipmentChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .green : .secondary.opacity(0.55))
                Text(title)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(.primary)
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(isSelected ? Color.green.opacity(0.12) : Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? Color.green.opacity(0.45) : Color.clear, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct DriverSubmitBar: View {
    let title: String
    let isEnabled: Bool
    let isSubmitting: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isSubmitting {
                    ProgressView()
                        .tint(.white)
                }
                Text(isSubmitting ? "Submitting" : title)
                    .font(.system(size: 17, weight: .bold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(isEnabled ? Color.black : Color(.systemGray4))
            .clipShape(Capsule())
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 10)
            .background(.regularMaterial)
        }
        .disabled(!isEnabled || isSubmitting)
        .buttonStyle(.plain)
        .animation(.snappy, value: isEnabled)
    }
}

#Preview {
    NavigationStack {
        DriverRegistrationView()
    }
}
