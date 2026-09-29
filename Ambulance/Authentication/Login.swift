import SwiftUI

struct LoginScreen: View {
    let initialErrorMessage: String?

    @State private var email = ""
    @State private var password = ""
    @State private var isPulsing = false
    @State private var isLoggingIn = false
    @State private var isPasswordVisible = false
    @State private var errorMessage = ""
    @State private var showingRolePopup = false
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

                Text("Welcome back")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.primary)
                    .padding(.bottom, 8)

                Text("Enter your credentials to access\nyour account.")
                    .font(.system(size: 18, weight: .medium))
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
                .padding(18)
                .appCard()

                signUpPrompt
                    .padding(.top, 28)
                    .padding(.bottom, 24)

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

            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
        .onTapGesture {
            focusedField = nil
        }
        .confirmationDialog("Choose your account type", isPresented: $showingRolePopup, titleVisibility: .visible) {
            Button("I am a Driver") {
                navigateToDriverRegistration = true
            }

            Button("I need a Ride") {
                navigateToUserRegistration = true
            }

            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Select how you want to use the app to continue registration.")
        }
    }

    private var trustIcon: some View {
        ZStack {
            Circle()
                .fill(Color.red.opacity(isPulsing ? 0.08 : 0.15))
                .frame(width: 84, height: 84)
                .scaleEffect(isPulsing ? 1.05 : 0.95)

            Circle()
                .fill(Color.red.opacity(0.12))
                .frame(width: 64, height: 64)

            Image(systemName: "cross.case.fill")
                .font(.system(size: 28))
                .foregroundColor(.red)
                .scaleEffect(isPulsing ? 1.03 : 0.97)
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
            .clipShape(Capsule())
            .shadow(color: isFormValid ? AppTheme.accent.opacity(0.22) : .clear, radius: 12, y: 6)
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
            .foregroundColor(.blue)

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

private struct LoginInputRow: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    let keyboard: AppKeyboardType
    let isFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(isFocused ? .red : Color.appSystemGray3)
                .frame(width: 24)

            TextField(placeholder, text: $text)
                .font(.system(size: 16, weight: .semibold))
                .appKeyboardType(keyboard)
                .appTextInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .frame(height: 56)
        .padding(.horizontal, 16)
        .background(Color.appSystemGray6)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isFocused ? Color.red.opacity(0.8) : Color.clear, lineWidth: 1.5)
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
                .foregroundColor(isFocused ? .red : Color.appSystemGray3)
                .frame(width: 24)

            Group {
                if isVisible {
                    TextField(placeholder, text: $text)
                } else {
                    SecureField(placeholder, text: $text)
                }
            }
            .font(.system(size: 16, weight: .semibold))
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
        .background(Color.appSystemGray6)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isFocused ? Color.red.opacity(0.8) : Color.clear, lineWidth: 1.5)
        }
    }
}

#Preview {
    NavigationStack {
        LoginScreen()
    }
}
