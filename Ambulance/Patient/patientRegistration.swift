import SwiftUI
import Foundation


struct UserRegistrationView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var fullName = ""
    @State private var phoneNumber = ""
    @State private var emergencyContact = ""
    @State private var selectedBloodGroup = "Unknown"
    @State private var medicalNotes = ""
    @State private var isPasswordVisible = false
    @State private var isSubmitting = false
    @State private var showAlert = false
    @State private var alertMessage = ""

    private let bloodGroups = ["Unknown", "A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"]

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedFullName: String {
        fullName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedPhoneNumber: String {
        phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedEmergencyContact: String {
        emergencyContact.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isEmailValid: Bool {
        trimmedEmail.contains("@") && trimmedEmail.contains(".")
    }

    private var isPasswordValid: Bool {
        password.count >= 6
    }

    private var completedRequiredFields: Int {
        [
            isEmailValid,
            isPasswordValid,
            !trimmedFullName.isEmpty,
            !trimmedPhoneNumber.isEmpty,
            !trimmedEmergencyContact.isEmpty
        ].filter { $0 }.count
    }

    private var isFormValid: Bool {
        completedRequiredFields == 5
    }

    private var nextRequirement: String {
        if !isEmailValid { return trimmedEmail.isEmpty ? "Enter your email address" : "Enter a valid email address" }
        if !isPasswordValid { return "Create a password with at least 6 characters" }
        if trimmedFullName.isEmpty { return "Enter your full name" }
        if trimmedPhoneNumber.isEmpty { return "Enter your phone number" }
        if trimmedEmergencyContact.isEmpty { return "Enter an emergency contact" }
        return "Ready to create your account"
    }

    var body: some View {
        ZStack {
            PatientRegistrationBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    PatientRegistrationHeader(
                        completedFields: completedRequiredFields,
                        totalFields: 5,
                        nextRequirement: nextRequirement
                    )

                    PatientFormCard(title: "Account") {
                        PatientInputRow(
                            icon: "envelope.fill",
                            title: "Email",
                            placeholder: "name@example.com",
                            text: $email,
                            isComplete: isEmailValid,
                            message: emailMessage
                        )

                        PatientPasswordRow(
                            text: $password,
                            isVisible: $isPasswordVisible,
                            isComplete: isPasswordValid,
                            message: passwordMessage
                        )
                    }

                    PatientFormCard(title: "Personal details") {
                        PatientInputRow(
                            icon: "person.fill",
                            title: "Full name",
                            placeholder: "Your name",
                            text: $fullName,
                            isComplete: !trimmedFullName.isEmpty,
                            message: trimmedFullName.isEmpty ? "Required" : "Looks good"
                        )

                        PatientInputRow(
                            icon: "phone.fill",
                            title: "Phone number",
                            placeholder: "Your contact number",
                            text: $phoneNumber,
                            isComplete: !trimmedPhoneNumber.isEmpty,
                            message: trimmedPhoneNumber.isEmpty ? "Required" : "Looks good"
                        )
                    }

                    PatientFormCard(title: "Emergency profile") {
                        PatientInputRow(
                            icon: "phone.badge.plus",
                            title: "Emergency contact",
                            placeholder: "Family or trusted contact",
                            text: $emergencyContact,
                            isComplete: !trimmedEmergencyContact.isEmpty,
                            message: trimmedEmergencyContact.isEmpty ? "Required" : "Looks good"
                        )

                        PatientBloodGroupSelector(
                            bloodGroups: bloodGroups,
                            selectedBloodGroup: $selectedBloodGroup
                        )

                        PatientNotesField(text: $medicalNotes)
                    }

                    Spacer(minLength: 118)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
            }
        }
        .navigationTitle("Patient Registration")
        .safeAreaInset(edge: .bottom) {
            PatientSubmitBar(
                title: "Create Account",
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

    private var emailMessage: String {
        if trimmedEmail.isEmpty { return "Required" }
        return isEmailValid ? "Looks good" : "Use a valid email address"
    }

    private var passwordMessage: String {
        if password.isEmpty { return "Required" }
        return isPasswordValid ? "Looks good" : "Minimum 6 characters"
    }

    private func submitToFirebase() {
        guard isFormValid, !isSubmitting else { return }

        isSubmitting = true

        let newUser = UserProfile(
            fullName: trimmedFullName,
            email: trimmedEmail,
            phoneNumber: trimmedPhoneNumber,
            emergencyContact: trimmedEmergencyContact,
            bloodGroup: selectedBloodGroup,
            medicalNotes: medicalNotes.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: Date()
        )

        Task {
            do {
                try await AuthManager.shared.registerPatient(profile: newUser, password: password)

                await MainActor.run {
                    isSubmitting = false
                    alertMessage = "Patient account created successfully."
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
}

private struct PatientRegistrationBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color.red.opacity(0.10),
                Color.white.opacity(0.95),
                Color.gray.opacity(0.08)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

private struct PatientRegistrationHeader: View {
    let completedFields: Int
    let totalFields: Int
    let nextRequirement: String

    private var progress: Double {
        guard totalFields > 0 else { return 0 }
        return Double(completedFields) / Double(totalFields)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 58, height: 58)
                    .background(Color.red)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Patient profile")
                        .font(.system(size: 31, weight: .bold))
                        .foregroundColor(.primary)

                    Text("Add the details responders need first.")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Setup progress")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.secondary)

                    Spacer()

                    Text("\(completedFields)/\(totalFields)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.red)
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.gray.opacity(0.14))

                        Capsule()
                            .fill(Color.red)
                            .frame(width: max(8, proxy.size.width * progress))
                    }
                }
                .frame(height: 7)

                Text(nextRequirement)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(14)
            .background(Color.white.opacity(0.84))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 12, y: 5)
        }
    }
}

private struct PatientFormCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.primary)

            VStack(spacing: 12) {
                content
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.90))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.black.opacity(0.04), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.04), radius: 14, y: 6)
    }
}

private struct PatientInputRow: View {
    let icon: String
    let title: String
    let placeholder: String
    @Binding var text: String
    let isComplete: Bool
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                PatientFieldIcon(systemName: icon)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.secondary)

                    TextField(placeholder, text: $text)
                        .font(.system(size: 16, weight: .semibold))
                        .autocorrectionDisabled()
                }

                PatientStatusIcon(isComplete: isComplete, hasText: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            Text(message)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(messageColor)
                .padding(.leading, 48)
        }
        .padding(13)
        .background(Color.gray.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        }
    }

    private var messageColor: Color {
        if isComplete { return .green }
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .secondary : .red
    }

    private var borderColor: Color {
        if isComplete { return .green.opacity(0.35) }
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .clear : .red.opacity(0.35)
    }
}

private struct PatientPasswordRow: View {
    @Binding var text: String
    @Binding var isVisible: Bool
    let isComplete: Bool
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                PatientFieldIcon(systemName: "lock.fill")

                VStack(alignment: .leading, spacing: 3) {
                    Text("Password")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.secondary)

                    Group {
                        if isVisible {
                            TextField("Create password", text: $text)
                        } else {
                            SecureField("Create password", text: $text)
                        }
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .autocorrectionDisabled()
                }

                Button {
                    isVisible.toggle()
                } label: {
                    Image(systemName: isVisible ? "eye.slash.fill" : "eye.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.secondary)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)

                PatientStatusIcon(isComplete: isComplete, hasText: !text.isEmpty)
            }

            Text(message)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(messageColor)
                .padding(.leading, 48)
        }
        .padding(13)
        .background(Color.gray.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        }
    }

    private var messageColor: Color {
        if isComplete { return .green }
        return text.isEmpty ? .secondary : .red
    }

    private var borderColor: Color {
        if isComplete { return .green.opacity(0.35) }
        return text.isEmpty ? .clear : .red.opacity(0.35)
    }
}

private struct PatientFieldIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .bold))
            .foregroundColor(.red)
            .frame(width: 36, height: 36)
            .background(Color.red.opacity(0.10))
            .clipShape(Circle())
    }
}

private struct PatientStatusIcon: View {
    let isComplete: Bool
    let hasText: Bool

    var body: some View {
        Image(systemName: statusIcon)
            .font(.system(size: 17, weight: .bold))
            .foregroundColor(statusColor)
            .frame(width: 24, height: 24)
    }

    private var statusIcon: String {
        if isComplete { return "checkmark.circle.fill" }
        return hasText ? "exclamationmark.circle.fill" : "circle"
    }

    private var statusColor: Color {
        if isComplete { return .green }
        return hasText ? .red : .gray.opacity(0.35)
    }
}

private struct PatientBloodGroupSelector: View {
    let bloodGroups: [String]
    @Binding var selectedBloodGroup: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Blood group", systemImage: "drop.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.secondary)

                Spacer()

                Text(selectedBloodGroup)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.red)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.red.opacity(0.10))
                    .clipShape(Capsule())
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                ForEach(bloodGroups, id: \.self) { group in
                    Button {
                        withAnimation(.snappy) {
                            selectedBloodGroup = group
                        }
                    } label: {
                        Text(group)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(selectedBloodGroup == group ? .white : .primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selectedBloodGroup == group ? Color.red : Color.gray.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 2)
    }
}

private struct PatientNotesField: View {
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Medical notes", systemImage: "cross.case.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.secondary)

                Spacer()

                Text("Optional")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.gray.opacity(0.10))
                    .clipShape(Capsule())
            }

            TextEditor(text: $text)
                .frame(minHeight: 106)
                .padding(10)
                .scrollContentBackground(.hidden)
                .background(Color.gray.opacity(0.07))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Allergies, regular medicines, conditions, or instructions")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.secondary.opacity(0.70))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 18)
                            .allowsHitTesting(false)
                    }
                }
        }
    }
}

private struct PatientSubmitBar: View {
    let title: String
    let supportingText: String
    let isEnabled: Bool
    let isSubmitting: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(supportingText)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(isEnabled ? .green : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: action) {
                HStack(spacing: 10) {
                    if isSubmitting {
                        ProgressView()
                            .tint(.white)
                    }

                    Text(isSubmitting ? "Creating Account" : title)
                        .font(.system(size: 17, weight: .bold))

                    if !isSubmitting {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: 18, weight: .bold))
                    }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(isEnabled ? Color.red : Color.gray.opacity(0.42))
                .clipShape(Capsule())
                .shadow(color: isEnabled ? Color.red.opacity(0.22) : .clear, radius: 12, y: 6)
            }
            .disabled(!isEnabled || isSubmitting)
            .buttonStyle(.plain)
            .animation(.snappy, value: isEnabled)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(.regularMaterial)
    }
}

#Preview {
    NavigationStack {
        UserRegistrationView()
    }
}
