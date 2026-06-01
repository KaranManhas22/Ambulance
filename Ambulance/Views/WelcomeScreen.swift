import SwiftUI

struct OnboardingView: View {
    @State private var hasAppeared = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    heroSection
                        .padding(.horizontal, 24)
                        .padding(.top, 18)

                    Spacer(minLength: 24)

                    actionSection
                        .padding(.horizontal, 24)
                        .padding(.bottom, 18)
                }
            }
            .navigationBarHidden(true)
        }
        .onAppear {
            withAnimation(.spring(response: 0.72, dampingFraction: 0.84)) {
                hasAppeared = true
            }
        }
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                appIcon
                Spacer()
                emergencyBadge
            }
            .offset(y: hasAppeared ? 0 : -14)
            .opacity(hasAppeared ? 1 : 0)

            VStack(alignment: .leading, spacing: 14) {
                Text("Ambulance care\nwhen every\nsecond matters.")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.primary)
                    .lineSpacing(-4)
                    .minimumScaleFactor(0.82)

                Text("Book emergency transport, choose the right ambulance, and track help from pickup to hospital.")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.secondary)
                    .lineSpacing(5)
            }
            .offset(y: hasAppeared ? 0 : 18)
            .opacity(hasAppeared ? 1 : 0)

            ambulanceCard
                .scaleEffect(hasAppeared ? 1 : 0.96)
                .opacity(hasAppeared ? 1 : 0)
        }
    }

    private var actionSection: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                WelcomeFeaturePill(icon: "location.fill", title: "Live location")
                WelcomeFeaturePill(icon: "clock.fill", title: "24/7 response")
            }
            .offset(y: hasAppeared ? 0 : 14)
            .opacity(hasAppeared ? 1 : 0)

            NavigationLink(destination: RootView()) {
                HStack(spacing: 10) {
                    Text("Get Started")
                    Image(systemName: "arrow.right")
                        .font(.system(size: 17, weight: .bold))
                }
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 64)
                .background(Color.black)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.18), radius: 16, y: 8)
            }
            .buttonStyle(.plain)
            .offset(y: hasAppeared ? 0 : 18)
            .opacity(hasAppeared ? 1 : 0)
        }
    }

    private var appIcon: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.red)
                    .frame(width: 58, height: 58)
                Image(systemName: "cross.case.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Ambulance")
                    .font(.system(size: 18, weight: .bold))
                Text("Emergency care")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
    }

    private var emergencyBadge: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color.green)
                .frame(width: 8, height: 8)
            Text("Online")
                .font(.system(size: 13, weight: .bold))
        }
        .foregroundColor(.primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(Capsule())
    }

    private var ambulanceCard: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.red, Color.red.opacity(0.78), Color.black.opacity(0.86)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(height: 250)
                .shadow(color: .red.opacity(0.22), radius: 24, y: 14)

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("FAST")
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.white)
                        .clipShape(Capsule())
                }

                Spacer()

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Nearest ambulance")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white.opacity(0.78))
                        Text("3 min away")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(.white)
                    }

                    Spacer()

                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 76, height: 76)
                        Image(systemName: "ambulance.fill")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
            }
            .padding(24)
        }
    }
}

private struct WelcomeFeaturePill: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.red)
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

#Preview {
    OnboardingView()
}
