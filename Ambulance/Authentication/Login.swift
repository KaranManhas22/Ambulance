import SwiftUI

struct LoginScreen: View {
    let initialErrorMessage: String?

    @Environment(\.openURL) private var openURL
    @State private var email = ""
    @State private var password = ""
    @State private var isLoggingIn = false
    @State private var isPasswordVisible = false
    @State private var errorMessage = ""
    @State private var showingRolePopup = false
    @State private var selectedRegistrationRole: RegistrationRole?
    @State private var navigateToDriverRegistration = false
    @State private var navigateToUserRegistration = false

    @FocusState private var focusedField: Field?

    init(initialErrorMessage: String? = nil) {
        self.initialErrorMessage = initialErrorMessage
    }

    private enum Field: Hashable {
        case email
        case password
    }

    private enum RegistrationRole {
        case patient
        case driver
    }

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isFormValid: Bool {
        trimmedEmail.contains("@") && trimmedEmail.contains(".") && password.count >= 6
    }

    var body: some View {
        ZStack {
            AppPageBackground()

            ScrollView(showsIndicators: false) {
              VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 32)

                trustIcon
                    .padding(.bottom, 24)

                Text("Care starts here.")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundColor(.primary)
                    .padding(.bottom, 8)

                Text("Sign in to arrange transport and manage your journeys.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .padding(.bottom, 32)

                VStack(spacing: 20) {
                    inputFields

                    if !errorMessage.isEmpty {
                        errorView
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    loginButton
                }

                signUpPrompt
                    .padding(.top, 28)
                    .padding(.bottom, 24)

                Label("Administrators sign in here with their assigned email and password.", systemImage: "person.badge.shield.checkmark")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 24)
              }
              .padding(.horizontal, 24)
              .frame(maxWidth: 560, alignment: .leading)
              .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .navigationBarHidden(true)
        .navigationDestination(isPresented: $navigateToDriverRegistration) {
            DriverRegistrationView()
        }
        .navigationDestination(isPresented: $navigateToUserRegistration) {
            UserRegistrationView()
        }
        .onAppear {
            if let initialErrorMessage, errorMessage.isEmpty {
                errorMessage = initialErrorMessage
            }

        }
        .onTapGesture {
            focusedField = nil
        }
        .sheet(isPresented: $showingRolePopup, onDismiss: {
            switch selectedRegistrationRole {
            case .patient: navigateToUserRegistration = true
            case .driver: navigateToDriverRegistration = true
            case .none: break
            }
            selectedRegistrationRole = nil
        }) {
            RegistrationRoleSheet(
                onPatient: {
                    selectedRegistrationRole = .patient
                    showingRolePopup = false
                },
                onDriver: {
                    selectedRegistrationRole = .driver
                    showingRolePopup = false
                }
            )
            .presentationDetents([.height(385)])
            .presentationDragIndicator(.visible)
        }
    }

    private var trustIcon: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text("RESQ").font(.title3.weight(.semibold)).tracking(1)
                Text("Patient transport").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var inputFields: some View {
        VStack(spacing: 16) {
            LoginInputRow(
                icon: "envelope.fill",
                placeholder: "Email Address",
                text: $email,
                keyboard: .emailAddress,
                isFocused: focusedField == .email
            )
            .focused($focusedField, equals: .email)

            LoginSecureInputRow(
                icon: "lock.fill",
                placeholder: "Password",
                text: $password,
                isFocused: focusedField == .password,
                isVisible: $isPasswordVisible
            )
            .focused($focusedField, equals: .password)
        }
        .animation(.snappy(duration: 0.2), value: focusedField)
    }

    private var errorView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.red)

                Text(errorMessage)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()
            }

            if errorMessage.localizedCaseInsensitiveContains("reach") ||
                errorMessage.localizedCaseInsensitiveContains("connection") ||
                errorMessage.localizedCaseInsensitiveContains("time") {
                Button {
                    openURL(AppConfiguration.serviceURL.appendingPathComponent("health"))
                } label: {
                    Label("Check service in Safari", systemImage: "safari")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppTheme.accentText)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the RESQ health endpoint in Safari")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Color.red.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.red.opacity(0.35), lineWidth: 1.5)
        }
    }

    private var loginButton: some View {
        Button(action: loginUser) {
            HStack(spacing: 10) {
                if isLoggingIn {
                    ProgressView()
                        .tint(.white)
                }

                Text(isLoggingIn ? "Logging In" : "Log In")
            }
            .font(.system(size: 18, weight: .bold))
            .foregroundColor(isFormValid ? .white : .secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(isFormValid ? AppTheme.accent : Color.appSystemGray4)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(!isFormValid || isLoggingIn)
        .buttonStyle(ScaleButtonStyle())
    }

    private var signUpPrompt: some View {
        HStack(spacing: 4) {
            Spacer()

            Text("Don't have an account?")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.secondary)

            Button("Sign Up") {
                showingRolePopup = true
            }
            .font(.system(size: 15, weight: .bold))
            .foregroundColor(AppTheme.accentText)

            Spacer()
        }
    }

    private func loginUser() {
        guard isFormValid, !isLoggingIn else { return }

        errorMessage = ""
        isLoggingIn = true
        focusedField = nil

        Task {
            do {
                let credentials = ["email": trimmedEmail, "password": password]
                let bodyData = try JSONSerialization.data(withJSONObject: credentials)
                
                let authResponse: AuthResponse = try await NetworkManager.shared.request(path: "/auth/login", method: "POST", body: bodyData)
                
                await MainActor.run {
                    AuthManager.shared.saveSession(authData: authResponse)
                    isLoggingIn = false
                }
            } catch {
                await MainActor.run {
                    withAnimation {
                        errorMessage = error.localizedDescription
                    }
                    isLoggingIn = false
                }
            }
        }
    }
}

struct RegistrationRoleSheet: View {
    let onPatient: () -> Void
    let onDriver: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Create an account")
                .font(.title2.weight(.semibold))
                .padding(.top, 18)
            Text("Choose how you’ll use RESQ.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            roleButton("I need an ambulance", subtitle: "Book care and follow your trip", icon: "cross.case", action: onPatient)
            roleButton("I’m an ambulance driver", subtitle: "Receive requests and manage trips", icon: "steeringwheel", action: onDriver)
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.surface.ignoresSafeArea())
    }

    private func roleButton(_ title: String, subtitle: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(AppTheme.accentText)
                    .frame(width: 44, height: 44)
                    .background(AppTheme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(subtitle).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.inset.opacity(0.6), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.border))
        }
        .buttonStyle(.plain)
    }
}

private struct LoginInputRow: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    let keyboard: AppKeyboardType
    let isFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(isFocused ? AppTheme.accentText : .secondary)
                .frame(width: 24)

            TextField(placeholder, text: $text, prompt: Text(placeholder).foregroundStyle(.secondary))
                .font(.system(size: 16, weight: .semibold))
                .textContentType(.username)
                .appKeyboardType(keyboard)
                .appTextInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .frame(height: 56)
        .padding(.horizontal, 16)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isFocused ? AppTheme.accent : AppTheme.border, lineWidth: 1)
        }
    }
}

private struct LoginSecureInputRow: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    let isFocused: Bool
    @Binding var isVisible: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(isFocused ? AppTheme.accentText : .secondary)
                .frame(width: 24)

            Group {
                if isVisible {
                    TextField(placeholder, text: $text, prompt: Text(placeholder).foregroundStyle(.secondary))
                } else {
                    SecureField(placeholder, text: $text, prompt: Text(placeholder).foregroundStyle(.secondary))
                }
            }
            .font(.system(size: 16, weight: .semibold))
            .textContentType(.password)
            .appTextInputAutocapitalization(.never)
            .autocorrectionDisabled()

            Button {
                isVisible.toggle()
            } label: {
                Image(systemName: isVisible ? "eye.slash.fill" : "eye.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isVisible ? "Hide password" : "Show password")
        }
        .frame(height: 56)
        .padding(.horizontal, 16)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isFocused ? AppTheme.accent : AppTheme.border, lineWidth: 1)
        }
    }
}

#Preview {
    NavigationStack {
        LoginScreen()
    }
}
