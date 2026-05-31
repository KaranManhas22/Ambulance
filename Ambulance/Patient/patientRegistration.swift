import SwiftUI
import Foundation
import FirebaseFirestore

struct UserRegistrationView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var fullName = ""
    @State private var phoneNumber = ""
    @State private var emergencyContact = ""
    @State private var selectedBloodGroup = "Unknown"
    @State private var medicalNotes = ""
    @State private var isSubmitting = false
    @State private var showAlert = false
    @State private var alertMessage = ""

    private let bloodGroups = ["Unknown", "A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"]

    private var isFormValid: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        password.count >= 6 &&
        !fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !emergencyContact.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                PatientRegistrationHeader()

                PatientFormSection(title: "Account", subtitle: "Create your secure access") {
                    PatientInputRow(icon: "envelope.fill", title: "Email Address", text: $email, keyboard: .emailAddress, capitalization: .never)
                    PatientSecureInputRow(icon: "lock.fill", title: "Password", text: $password)
                }

                PatientFormSection(title: "Personal Details", subtitle: "Basic contact information") {
                    PatientInputRow(icon: "person.fill", title: "Full Name", text: $fullName, capitalization: .words)
                    PatientInputRow(icon: "phone.fill", title: "Phone Number", text: $phoneNumber, keyboard: .phonePad)
                }

                PatientFormSection(title: "Emergency Profile", subtitle: "Helps responders prepare before arrival") {
                    PatientInputRow(icon: "phone.badge.plus", title: "Emergency Contact", text: $emergencyContact, keyboard: .phonePad)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Blood Group")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.secondary)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 10)], spacing: 10) {
                            ForEach(bloodGroups, id: \.self) { group in
                                PatientBloodGroupChip(
                                    title: group,
                                    isSelected: selectedBloodGroup == group
                                ) {
                                    withAnimation(.snappy) {
                                        selectedBloodGroup = group
                                    }
                                }
                            }
                        }
                    }
                    .padding(.top, 4)

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Medical Notes / Allergies", systemImage: "cross.case.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.secondary)

                        TextEditor(text: $medicalNotes)
                            .frame(minHeight: 104)
                            .padding(10)
                            .scrollContentBackground(.hidden)
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(alignment: .topLeading) {
                                if medicalNotes.isEmpty {
                                    Text("Add allergies, conditions, or instructions")
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundColor(.secondary.opacity(0.65))
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 18)
                                        .allowsHitTesting(false)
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
        .navigationTitle("Patient Registration")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            PatientSubmitBar(
                title: "Create Account",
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

    private func submitToFirebase() {
        isSubmitting = true

        let newUser = UserProfile(
            fullName: fullName,
            email: email,
            phoneNumber: phoneNumber,
            emergencyContact: emergencyContact,
            bloodGroup: selectedBloodGroup,
            medicalNotes: medicalNotes,
            createdAt: Date()
        )

        Task {
            do {
                try await FirebaseManager.shared.registerPatient(profile: newUser, password: password)

                await MainActor.run {
                    isSubmitting = false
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
}

private struct PatientRegistrationHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.12))
                    .frame(width: 64, height: 64)
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundColor(.red)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Create patient profile")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.primary)
                Text("Save your emergency contacts and medical notes for faster ambulance support.")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PatientFormSection<Content: View>: View {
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

private struct PatientInputRow: View {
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

private struct PatientSecureInputRow: View {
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

private struct PatientBloodGroupChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(isSelected ? .white : .primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(isSelected ? Color.red : Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct PatientSubmitBar: View {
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
                Text(isSubmitting ? "Creating" : title)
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
        UserRegistrationView()
    }
}
