import SwiftUI
import Foundation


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
    var id: String?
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
    @State private var selectedProviderType: ProviderType = .privateAmbulance
    @State private var operatorName = ""
    @State private var serviceRegion = "Jalandhar"
    @State private var serviceState = "Punjab"
    @State private var vehicleCategory = "Road ambulance"
    @State private var vehicleDocumentURL = ""
    @State private var insurancePolicyNumber = ""
    @State private var insuranceProvider = ""
    @State private var insuranceDocumentURL = ""
    @State private var insuranceExpiresAt = Date().addingTimeInterval(365 * 24 * 60 * 60)
    @State private var equipmentPhotoURL = ""
    @State private var medicalStaffName = ""
    @State private var medicalStaffRole = "Paramedic"
    @State private var medicalStaffRegistration = ""
    @State private var maximumServiceRadiusKm = 25
    @State private var selectedEquipment: Set<String> = []
    @State private var isPasswordVisible = false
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

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedFullName: String {
        fullName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedPhoneNumber: String {
        phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedLicenseNumber: String {
        licenseNumber.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private var trimmedVehicleRegistration: String {
        vehicleRegistration.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private var isEmailValid: Bool {
        trimmedEmail.contains("@") && trimmedEmail.contains(".")
    }

    private var isFormValid: Bool {
        isEmailValid &&
        password.count >= 6 &&
        !trimmedFullName.isEmpty &&
        !trimmedPhoneNumber.isEmpty &&
        !trimmedLicenseNumber.isEmpty &&
        !trimmedVehicleRegistration.isEmpty &&
        !operatorName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !serviceRegion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var completedRequiredFields: Int {
        [isEmailValid, password.count >= 6, !trimmedFullName.isEmpty,
         !trimmedPhoneNumber.isEmpty, !trimmedLicenseNumber.isEmpty,
         !trimmedVehicleRegistration.isEmpty].filter { $0 }.count
    }

    private var nextRequirement: String {
        if !isEmailValid { return "Enter a valid email address" }
        if password.count < 6 { return "Create a password with at least 6 characters" }
        if trimmedFullName.isEmpty { return "Enter your full name" }
        if trimmedPhoneNumber.isEmpty { return "Enter your phone number" }
        if trimmedLicenseNumber.isEmpty { return "Enter your driving license" }
        if trimmedVehicleRegistration.isEmpty { return "Enter your vehicle registration" }
        return "Ready to create your account"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                DriverRegistrationHeader(completedFields: completedRequiredFields, nextRequirement: nextRequirement)

                DriverFormSection(title: "Account", subtitle: "Secure login details") {
                    DriverInputRow(icon: "envelope.fill", title: "Email Address", text: $email, keyboard: .emailAddress, capitalization: .never)
                    DriverSecureInputRow(icon: "lock.fill", title: "Password", text: $password, isVisible: $isPasswordVisible)
                }

                DriverFormSection(title: "Driver Details", subtitle: "Identity and contact information") {
                    DriverInputRow(icon: "person.fill", title: "Full Name", text: $fullName, capitalization: .words)
                    DriverInputRow(icon: "phone.fill", title: "Phone Number", text: $phoneNumber, keyboard: .phonePad)
                    DriverInputRow(icon: "lanyardcard.fill", title: "Driving License Number", text: $licenseNumber, capitalization: .characters)

                    HStack {
                        Label("Experience", systemImage: "star.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        HStack(spacing: 14) {
                            Button(action: {
                                if experienceYears > 0 {
                                    withAnimation(.snappy(duration: 0.15)) {
                                        experienceYears -= 1
                                    }
                                }
                            }) {
                                Image(systemName: "minus")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(experienceYears > 0 ? AppTheme.accentText : .secondary)
                                    .frame(width: 32, height: 32)
                                    .background(AppTheme.inset)
                                    .clipShape(Circle())
                            }
                            .disabled(experienceYears == 0)
                            .buttonStyle(ScaleButtonStyle())
                            
                            Text("\(experienceYears) yr\(experienceYears == 1 ? "" : "s")")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.primary)
                                .frame(minWidth: 54)
                                .multilineTextAlignment(.center)
                            
                            Button(action: {
                                if experienceYears < 50 {
                                    withAnimation(.snappy(duration: 0.15)) {
                                        experienceYears += 1
                                    }
                                }
                            }) {
                                Image(systemName: "plus")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(AppTheme.accentText)
                                    .frame(width: 32, height: 32)
                                    .background(AppTheme.inset)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(ScaleButtonStyle())
                        }
                        .padding(4)
                        .background(AppTheme.inset)
                        .clipShape(Capsule())
                    }
                    .padding(.vertical, 6)
                }

                DriverFormSection(title: "Provider", subtitle: "The verified operator responsible for this service") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Provider type")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Picker("Provider type", selection: $selectedProviderType) {
                            ForEach(ProviderType.allCases) { type in
                                Text(type.title).tag(type)
                            }
                        }
                        .pickerStyle(.segmented)
                        Text(selectedProviderType.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    DriverInputRow(icon: "building.2.fill", title: "Hospital / operator name", text: $operatorName, capitalization: .words)
                    DriverInputRow(icon: "mappin.and.ellipse", title: "Service region", text: $serviceRegion, capitalization: .words)
                    DriverInputRow(icon: "map.fill", title: "State", text: $serviceState, capitalization: .words)
                }

                DriverFormSection(title: "Ambulance", subtitle: "Vehicle and service type") {
                    DriverInputRow(icon: "car.side.fill", title: "Vehicle Registration Number", text: $vehicleRegistration, capitalization: .characters)
                    DriverInputRow(icon: "box.truck.fill", title: "Vehicle category", text: $vehicleCategory, capitalization: .words)
                    DriverInputRow(icon: "doc.fill", title: "Registration document URL", text: $vehicleDocumentURL, keyboard: .URL, capitalization: .never)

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

                    Stepper("Maximum service radius: \(maximumServiceRadiusKm) km", value: $maximumServiceRadiusKm, in: 1...500)
                        .font(.subheadline.weight(.semibold))
                }

                DriverFormSection(title: "Insurance", subtitle: "Policy details used during verification") {
                    DriverInputRow(icon: "number", title: "Policy number", text: $insurancePolicyNumber, capitalization: .characters)
                    DriverInputRow(icon: "building.columns.fill", title: "Insurance provider", text: $insuranceProvider, capitalization: .words)
                    DriverInputRow(icon: "doc.badge.checkmark", title: "Insurance document URL", text: $insuranceDocumentURL, keyboard: .URL, capitalization: .never)
                    DatePicker("Policy expiry", selection: $insuranceExpiresAt, displayedComponents: .date)
                }

                DriverFormSection(title: "Equipment", subtitle: "Select what is available in your ambulance") {
                    DriverInputRow(icon: "camera.fill", title: "Equipment photograph URL", text: $equipmentPhotoURL, keyboard: .URL, capitalization: .never)
                    ForEach(equipmentGroups, id: \.category) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.category)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(AppTheme.accentText)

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

                DriverFormSection(title: "Medical staff", subtitle: "Optional staff member assigned to this vehicle") {
                    DriverInputRow(icon: "person.text.rectangle", title: "Staff name", text: $medicalStaffName, capitalization: .words)
                    DriverInputRow(icon: "stethoscope", title: "Role", text: $medicalStaffRole, capitalization: .words)
                    DriverInputRow(icon: "checkmark.seal.fill", title: "Registration number", text: $medicalStaffRegistration, capitalization: .characters)
                }

                Spacer(minLength: 24)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
        }
        .background(AppPageBackground())
        .navigationTitle("Create driver account")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            DriverSubmitBar(
                title: "Complete Registration",
                supportingText: nextRequirement,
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
        guard isFormValid, !isSubmitting else { return }

        isSubmitting = true

        let newDriver = DriverProfile(
            email: trimmedEmail,
            fullName: trimmedFullName,
            phoneNumber: trimmedPhoneNumber,
            licenseNumber: trimmedLicenseNumber,
            experienceYears: experienceYears,
            vehicleRegistration: trimmedVehicleRegistration,
            category: selectedCategory.shortTitle,
            equipment: selectedEquipment.sorted(),
            providerType: selectedProviderType.rawValue,
            operatorName: operatorName.trimmingCharacters(in: .whitespacesAndNewlines),
            serviceRegion: DriverServiceRegion(
                region: serviceRegion.trimmingCharacters(in: .whitespacesAndNewlines),
                state: serviceState.trimmingCharacters(in: .whitespacesAndNewlines)
            ),
            vehicleCategory: vehicleCategory.trimmingCharacters(in: .whitespacesAndNewlines),
            vehicleRegistrationDocumentUrls: nonEmptyURLs([vehicleDocumentURL]),
            insurance: DriverInsurance(
                policyNumber: insurancePolicyNumber.trimmingCharacters(in: .whitespacesAndNewlines),
                provider: insuranceProvider.trimmingCharacters(in: .whitespacesAndNewlines),
                expiresAt: insuranceExpiresAt,
                documentUrl: insuranceDocumentURL.trimmingCharacters(in: .whitespacesAndNewlines)
            ),
            equipmentPhotographUrls: nonEmptyURLs([equipmentPhotoURL]),
            medicalStaffDetails: medicalStaffName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? [] : [
                DriverMedicalStaff(
                    fullName: medicalStaffName.trimmingCharacters(in: .whitespacesAndNewlines),
                    role: medicalStaffRole.trimmingCharacters(in: .whitespacesAndNewlines),
                    registrationNumber: medicalStaffRegistration.trimmingCharacters(in: .whitespacesAndNewlines),
                    documentUrl: ""
                )
            ],
            availableFacilities: availableFacilityPayload(),
            verificationStatus: "pending_verification",
            maximumServiceRadiusKm: Double(maximumServiceRadiusKm),
            createdAt: Date()
        )

        Task {
            do {
                try await AuthManager.shared.registerDriver(profile: newDriver, password: password)
                await MainActor.run {
                    isSubmitting = false
                    alertMessage = "Driver registered and credentials secured!"
                    showAlert = true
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

    private func nonEmptyURLs(_ values: [String]) -> [String] {
        values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    private func availableFacilityPayload() -> [DriverAvailableFacility] {
        let codes = Set(selectedEquipment.map { equipment in
            switch equipment {
            case "Oxygen Cylinder": return "oxygen"
            case "Stretcher & Wheelchair": return "wheelchair_support"
            case "Defibrillator (AED)", "ECG Monitor": return "cardiac_monitor"
            case "Ventilator": return "ventilator"
            default: return "other_approved_equipment"
            }
        })
        return codes.map { code in
            DriverAvailableFacility(
                facilityCode: code,
                available: true,
                verified: false,
                evidenceUrls: nonEmptyURLs([equipmentPhotoURL])
            )
        }.sorted { $0.facilityCode < $1.facilityCode }
    }

}

private struct DriverRegistrationHeader: View {
    let completedFields: Int
    let nextRequirement: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: "steeringwheel")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Driver account")
                        .font(.title2.weight(.semibold))
                    Text("Add your details to receive requests.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("Required details")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(completedFields)/6")
                        .foregroundStyle(AppTheme.accentText)
                }
                .font(.footnote.weight(.medium))
                ProgressView(value: Double(completedFields), total: 6)
                    .tint(AppTheme.accent)
                Text(nextRequirement)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.border))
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
                .font(.headline)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            VStack(spacing: 14) {
                content
            }
            .padding(16)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.border))
        }
    }
}

private struct DriverInputRow: View {
    let icon: String
    let title: String
    @Binding var text: String
    var keyboard: AppKeyboardType = .default
    var capitalization: AppTextInputAutocapitalization = .sentences

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppTheme.accentText)
                    .frame(width: 24)

                TextField("Enter \(title.lowercased())", text: $text)
                    .font(.subheadline.weight(.medium))
                    .appKeyboardType(keyboard)
                    .appTextInputAutocapitalization(capitalization)
                    .autocorrectionDisabled()
            }
            .frame(minHeight: 44)
        }
        .padding(13)
        .background(AppTheme.inset.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border))
    }
}

private struct DriverSecureInputRow: View {
    let icon: String
    let title: String
    @Binding var text: String
    @Binding var isVisible: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppTheme.accentText)
                    .frame(width: 24)

                Group {
                    if isVisible {
                        TextField("At least 6 characters", text: $text)
                    } else {
                        SecureField("At least 6 characters", text: $text)
                    }
                }
                .font(.subheadline.weight(.medium))
                .appTextInputAutocapitalization(.never)
                .autocorrectionDisabled()

                Button {
                    isVisible.toggle()
                } label: {
                    Image(systemName: isVisible ? "eye.slash" : "eye")
                        .foregroundStyle(.secondary)
                        .frame(width: 36, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isVisible ? "Hide password" : "Show password")
            }
            .frame(minHeight: 44)
        }
        .padding(13)
        .background(AppTheme.inset.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border))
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
            .background(isSelected ? AppTheme.accent : AppTheme.inset)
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
            .background(isSelected ? AppTheme.success.opacity(0.10) : AppTheme.inset)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? AppTheme.success.opacity(0.45) : AppTheme.border, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct DriverSubmitBar: View {
    let title: String
    let supportingText: String
    let isEnabled: Bool
    let isSubmitting: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(supportingText)
                .font(.footnote)
                .foregroundStyle(isEnabled ? AppTheme.successText : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: action) {
                HStack(spacing: 10) {
                    if isSubmitting {
                        ProgressView().tint(.white)
                    }
                    Text(isSubmitting ? "Creating account…" : title)
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.headline)
                .foregroundColor(isEnabled ? .white : .secondary)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(isEnabled ? AppTheme.accent : AppTheme.inset, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(!isEnabled || isSubmitting)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(AppTheme.surface)
        .overlay(alignment: .top) { Divider() }
        .animation(.snappy, value: isEnabled)
    }
}

#Preview {
    NavigationStack {
        DriverRegistrationView()
    }
}
