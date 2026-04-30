import SwiftUI

// MARK: - App Launch Root View
// Coordinates: Splash → Onboarding (every launch) → Main App

struct AppLaunchRootView: View {
    @State private var splashDone = false
    @State private var onboardingDone = false

    var body: some View {
        ZStack {
            if splashDone && onboardingDone {
                NeurolineMobileAppView()
                    .transition(.opacity)
                    .zIndex(0)
            } else if splashDone {
                OnboardingView {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        onboardingDone = true
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            } else {
                LaunchLandingView {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        splashDone = true
                    }
                }
                .transition(.opacity)
                .zIndex(2)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: splashDone)
        .animation(.easeInOut(duration: 0.3), value: onboardingDone)
    }
}

// MARK: - Launch Landing (Splash) View

private struct LaunchLandingView: View {
    let onContinue: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.01, green: 0.02, blue: 0.10),
                    Color(red: 0.02, green: 0.03, blue: 0.16),
                    Color(red: 0.01, green: 0.02, blue: 0.08)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 60)

                ZStack {
                    Circle()
                        .fill(Color.purple.opacity(0.28))
                        .frame(width: 220, height: 220)
                        .blur(radius: 40)
                    Circle()
                        .fill(Color.cyan.opacity(0.22))
                        .frame(width: 140, height: 140)
                        .blur(radius: 30)
                    Image(systemName: "brain.head.profile")
                        .font(.neurolineRounded(104, weight: .medium))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.57, green: 0.38, blue: 0.98),
                                    Color(red: 0.50, green: 0.48, blue: 0.99),
                                    Color(red: 0.39, green: 0.88, blue: 0.96)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: Color(red: 0.45, green: 0.40, blue: 1.0).opacity(0.55), radius: 24)
                }

                Text("Neuroline")
                    .font(.neurolineRounded(54, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.95))
                    .padding(.top, 14)

                Text("CAPTURE. UNDERSTAND. EVOLVE.")
                    .font(.neurolineRounded(14, weight: .semibold))
                    .kerning(2.6)
                    .foregroundStyle(Color.white.opacity(0.62))
                    .padding(.top, 8)

                Rectangle()
                    .fill(Color.white.opacity(0.15))
                    .frame(height: 1)
                    .overlay(alignment: .center) {
                        Circle()
                            .fill(Color(red: 0.52, green: 0.42, blue: 0.99))
                            .frame(width: 6, height: 6)
                            .shadow(color: Color(red: 0.52, green: 0.42, blue: 0.99), radius: 7)
                    }
                    .padding(.top, 22)
                    .padding(.horizontal, 56)

                HStack(spacing: 28) {
                    launchFeature(icon: "lock.square", title: "Private", subtitle: "On Your Device")
                    launchFeature(icon: "brain", title: "AI-Powered", subtitle: "Insights")
                    launchFeature(icon: "shield", title: "Your Mind", subtitle: "Your Rules")
                }
                .padding(.top, 24)

                Spacer()

                Text("Your second brain. Built for you.")
                    .font(.neurolineRounded(18, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.42))

                Button(action: onContinue) {
                    Text("Continue")
                        .font(.neurolineRounded(15, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.95))
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.12))
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.25), lineWidth: 1)
                        )
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 24)
                .padding(.bottom, 42)

#if DEBUG
                Button {
                    UserDefaults.standard.set(false, forKey: OnboardingStateStore.key)
                } label: {
                    Text("Reset onboarding")
                        .font(.neurolineRounded(12, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.65))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.08))
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
#endif
            }
        }
    }

    private func launchFeature(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.neurolineRounded(20, weight: .semibold))
                .foregroundStyle(Color(red: 0.62, green: 0.50, blue: 1.0))
            Text(title)
                .font(.neurolineRounded(13, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.88))
            Text(subtitle)
                .font(.neurolineRounded(12, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.62))
        }
    }
}
