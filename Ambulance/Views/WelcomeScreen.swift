//
//  WelcomeScreen.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 29/05/26.
//

import SwiftUI

struct OnboardingView: View {
    @State private var hasAppeared = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black
                    .ignoresSafeArea()

                VStack(alignment: .leading) {
                    Spacer()

                    appIcon
                        .scaleEffect(hasAppeared ? 1 : 0.82)
                        .opacity(hasAppeared ? 1 : 0)

                    Spacer()
                        .frame(height: 40)

                    Text("Emergency\nResponse,\nFaster.")
                        .font(.system(size: 58, weight: .bold))
                        .foregroundColor(.white)
                        .lineSpacing(-5)
                        .offset(y: hasAppeared ? 0 : 18)
                        .opacity(hasAppeared ? 1 : 0)

                    Spacer()
                        .frame(height: 25)

                    Text("24/7 medical transport and real-time tracking when you need it most.")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(.gray)
                        .lineSpacing(8)
                        .offset(y: hasAppeared ? 0 : 18)
                        .opacity(hasAppeared ? 1 : 0)

                    Spacer()

                    NavigationLink(destination: RootView()) {
                        Text("Get Started")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 80)
                            .background(Color.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .shadow(color: .white.opacity(0.15), radius: 20)
                    .offset(y: hasAppeared ? 0 : 24)
                    .opacity(hasAppeared ? 1 : 0)

                    Spacer()
                        .frame(height: 20)
                }
                .padding(.horizontal, 35)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.82)) {
                hasAppeared = true
            }
        }
    }

    private var appIcon: some View {
        RoundedRectangle(cornerRadius: 25)
            .fill(Color.red)
            .frame(width: 80, height: 80)
            .overlay {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 35))
                    .foregroundColor(.white)
            }
    }
}

//#Preview {
//    OnboardingView()
//}
