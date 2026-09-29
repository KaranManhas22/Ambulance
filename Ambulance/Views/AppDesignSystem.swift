import SwiftUI

enum AppTheme {
    static let accent = Color(red: 1, green: 0.12, blue: 0.32)
    static let navy = Color(red: 0.06, green: 0.10, blue: 0.19)
    static let success = Color(red: 0, green: 0.65, blue: 0.47)
    static var primaryGradient: LinearGradient {
        LinearGradient(colors: [accent, Color(red: 0.91, green: 0.02, blue: 0.12)], startPoint: .leading, endPoint: .trailing)
    }
    static let cornerRadius: CGFloat = 22

    static var background: LinearGradient {
        LinearGradient(
            colors: [
                Color.appSystemGroupedBackground,
                Color.red.opacity(0.045),
                Color.appSystemBackground
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct AppRetryView: View {
    let title: String
    let message: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            AppEmptyStateView(icon: "wifi.exclamationmark", title: title, message: message)
            Button(action: action) {
                Label("Try again", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .frame(minHeight: 48)
                    .foregroundStyle(.white)
                    .background(AppTheme.primaryGradient, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(20)
    }
}

struct AppPageBackground: View {
    var body: some View {
        AppTheme.background
            .ignoresSafeArea()
    }
}

struct AppLoadingView: View {
    let title: String
    var message = "This will only take a moment."

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(0.10))
                    .frame(width: 72, height: 72)
                ProgressView()
                    .controlSize(.large)
                    .tint(AppTheme.accent)
            }

            VStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                Text(message)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(28)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 18, y: 8)
        .accessibilityElement(children: .combine)
    }
}

struct AppEmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var tint: Color = AppTheme.accent

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 64, height: 64)
                .background(tint.opacity(0.10))
                .clipShape(Circle())
            Text(title)
                .font(.system(size: 20, weight: .bold))
            Text(message)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: 320)
    }
}

extension View {
    func appCard() -> some View {
        self
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                    .stroke(Color.primary.opacity(0.055), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.045), radius: 16, y: 7)
    }
}
