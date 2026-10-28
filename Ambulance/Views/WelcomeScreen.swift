import SwiftUI
import Combine

struct OnboardingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false
    @State private var isPulsing = false
    private let pulseAnimation = Animation.easeInOut(duration: 1.8).repeatForever(autoreverses: true)

    var body: some View {
        Group {
            ZStack {
                // Premium light-mode aesthetic gradient with subtle warm depth
                LinearGradient(
                    colors: [
                        Color.appSystemBackground,
                        Color.appSecondarySystemBackground,
                        Color.red.opacity(0.05),
                        Color.appSystemGroupedBackground
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    Spacer(minLength: 34)

                    hero
                        .padding(.horizontal, 30)

                    Spacer(minLength: 30)

                    NavigationLink(value: "root") {
                        HStack(spacing: 12) {
                            Text("Get Started")
                            Image(systemName: "arrow.right")
                                .font(.system(size: 18, weight: .bold))
                        }
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 64)
                        .background(
                            LinearGradient(
                                colors: [Color.black, Color.red.opacity(0.95)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(Capsule())
                        .shadow(color: Color.red.opacity(0.2), radius: 15, y: 8)
                    }
                    .buttonStyle(ScaleButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                    .offset(y: hasAppeared ? 0 : 20)
                    .opacity(hasAppeared ? 1 : 0)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { value in
                if value == "root" {
                    RootView()
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.85, dampingFraction: 0.82)) {
                hasAppeared = true
            }
            if !reduceMotion {
                withAnimation(pulseAnimation) {
                    isPulsing = true
                }
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 34) {
            premiumMark
                .scaleEffect(hasAppeared ? 1 : 0.88)
                .opacity(hasAppeared ? 1 : 0)

            VStack(spacing: 16) {
                Text("Emergency care\nwithout delay")
                    .font(.system(size: 46, weight: .black))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(-3)
                    .minimumScaleFactor(0.82)
                    .shadow(color: .black.opacity(0.04), radius: 8, y: 4)

                Text("Book a nearby ambulance and track help in real time.")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 12)
            }
            .offset(y: hasAppeared ? 0 : 24)
            .opacity(hasAppeared ? 1 : 0)
            .animation(.spring(response: 0.85, dampingFraction: 0.82), value: hasAppeared)
        }
    }

    private var premiumMark: some View {
        ZStack {
            // Outer soft glow circle
            Circle()
                .fill(Color.red.opacity(isPulsing ? 0.08 : 0.03))
                .frame(width: 260, height: 260)
                .scaleEffect(isPulsing ? 1.05 : 0.95)

            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color.appSecondarySystemGroupedBackground],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 236, height: 236)
                .shadow(color: .black.opacity(0.06), radius: 24, y: 12)

            Circle()
                .stroke(Color.white.opacity(0.9), lineWidth: 1.5)
                .frame(width: 236, height: 236)

            // Pulsing emergency circle highlight
            Circle()
                .fill(Color.red.opacity(isPulsing ? 0.15 : 0.08))
                .frame(width: 154, height: 154)
                .scaleEffect(isPulsing ? 1.08 : 0.98)

            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.red, Color.red.opacity(0.85)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 104, height: 104)
                .shadow(color: .red.opacity(0.35), radius: 18, y: 8)

            Image(systemName: "cross.case.fill")
                .font(.system(size: 48, weight: .bold))
                .foregroundColor(.white)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("RESQ emblem")
    }
}

// Custom interactive button style for premium feedback
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
            .transaction { t in t.animation = nil }
    }
}

#Preview {
    NavigationStack {
        OnboardingView()
    }
}
