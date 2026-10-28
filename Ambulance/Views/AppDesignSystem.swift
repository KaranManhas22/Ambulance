import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum AppTheme {
    static let accent = Color(red: 0.80, green: 0.16, blue: 0.23)
    static let navy = Color(red: 0.06, green: 0.10, blue: 0.19)
    static let success = Color(red: 0.08, green: 0.52, blue: 0.39)
    // Text/icon accents brighten in dark mode; filled buttons keep a white-safe tone.
    #if canImport(UIKit)
    static let accentText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.43, blue: 0.48, alpha: 1)
            : UIColor(red: 0.80, green: 0.16, blue: 0.23, alpha: 1)
    })
    static let successText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.26, green: 0.80, blue: 0.63, alpha: 1)
            : UIColor(red: 0.08, green: 0.52, blue: 0.39, alpha: 1)
    })
    #else
    static let accentText = accent
    static let successText = success
    #endif
    static let border = Color.primary.opacity(0.09)
    static let surface = Color.appSystemBackground
    static let inset = Color.appSecondarySystemBackground
    static var primaryGradient: LinearGradient {
        LinearGradient(colors: [accent, accent], startPoint: .leading, endPoint: .trailing)
    }
    static let cornerRadius: CGFloat = 16

    static var background: LinearGradient {
        LinearGradient(
            colors: [
                Color.appSystemGroupedBackground,
                Color.appSystemGroupedBackground,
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
            .background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                    .stroke(Color.primary.opacity(0.055), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.025), radius: 8, y: 3)
    }
}
