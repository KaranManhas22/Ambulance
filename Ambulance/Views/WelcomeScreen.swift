import SwiftUI

struct OnboardingView: View {
    @State private var hasAppeared = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    Spacer(minLength: 34)

                    hero
                        .padding(.horizontal, 30)

                    Spacer(minLength: 30)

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
                        .shadow(color: .black.opacity(0.16), radius: 18, y: 10)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 18)
                    .offset(y: hasAppeared ? 0 : 16)
                    .opacity(hasAppeared ? 1 : 0)
                }
            }
            .navigationBarHidden(true)
        }
        .onAppear {
            withAnimation(.spring(response: 0.75, dampingFraction: 0.86)) {
                hasAppeared = true
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 28) {
            premiumMark
                .scaleEffect(hasAppeared ? 1 : 0.92)
                .opacity(hasAppeared ? 1 : 0)

            VStack(spacing: 14) {
                Text("Emergency care\nwithout delay")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(-3)
                    .minimumScaleFactor(0.82)

                Text("Book a nearby ambulance and track help in real time.")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 8)
            }
            .offset(y: hasAppeared ? 0 : 18)
            .opacity(hasAppeared ? 1 : 0)
        }
    }

    private var premiumMark: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color(.secondarySystemGroupedBackground)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 236, height: 236)
                .shadow(color: .black.opacity(0.08), radius: 28, y: 16)

            Circle()
                .stroke(Color.white.opacity(0.9), lineWidth: 1)
                .frame(width: 236, height: 236)

            Circle()
                .fill(Color.red.opacity(0.1))
                .frame(width: 154, height: 154)

            Circle()
                .fill(Color.red)
                .frame(width: 104, height: 104)
                .shadow(color: .red.opacity(0.28), radius: 22, y: 12)

            Image(systemName: "cross.case.fill")
                .font(.system(size: 48, weight: .bold))
                .foregroundColor(.white)
        }
    }
}

#Preview {
    OnboardingView()
}
