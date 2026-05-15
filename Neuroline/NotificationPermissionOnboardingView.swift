import SwiftUI

/// Final onboarding step — notification permission and optional daily reminder.
struct NotificationPermissionOnboardingView: View {
    let onFinish: () -> Void

    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showContent = false
    @State private var visualKey = UUID()
    @State private var isRequestingPermission = false

    private let notificationManager = NotificationManager.shared

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.04)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer().frame(minHeight: 90)

                NotificationReminderVisual()
                    .id(visualKey)
                    .opacity(showContent ? 1 : 0)
                    .scaleEffect(showContent ? 1 : 0.92)
                    .animation(
                        reduceMotion
                            ? .none
                            : .spring(response: 0.6, dampingFraction: 0.82).delay(0.06),
                        value: showContent
                    )

                Spacer().frame(minHeight: 20, maxHeight: 40)

                VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                    Text("Enable gentle reminders")
                        .font(NeurolineMemoryOS.Typography.screenTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 18)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.65, dampingFraction: 0.82).delay(0.16),
                            value: showContent
                        )

                    Text("Neuroline can remind you to capture thoughts, reflect in the evening, and revisit important memories.")
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 12)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.65, dampingFraction: 0.82).delay(0.24),
                            value: showContent
                        )
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xxl)

                Spacer().frame(minHeight: 180)
            }

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
                    OnboardingButton(
                        title: isRequestingPermission ? "Allowing…" : "Allow Notifications",
                        style: .primary
                    ) {
                        Task { await allowNotifications() }
                    }
                    .disabled(isRequestingPermission)

                    OnboardingButton(title: "Not Now", style: .secondary) {
                        notNow()
                    }
                    .disabled(isRequestingPermission)

                    Text("Notifications are local to your device and can be changed anytime.")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.md)
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear {
            visualKey = UUID()
            withAnimation(reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.82)) {
                showContent = true
            }
        }
    }

    @MainActor
    private func allowNotifications() async {
        guard !isRequestingPermission else { return }
        isRequestingPermission = true
        defer { isRequestingPermission = false }

        let granted = await notificationManager.requestAuthorization()
        notificationManager.markNotificationsOnboardingSeen()

        if granted {
            let hour = notificationManager.dailyThoughtReminderHour
            let minute = notificationManager.dailyThoughtReminderMinute
            await notificationManager.scheduleDailyReminder(hour: hour, minute: minute)
            if !reduceMotion {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }

        completeAndContinue()
    }

    private func notNow() {
        notificationManager.markNotificationsOnboardingSeen()
        completeAndContinue()
    }

    private func completeAndContinue() {
        onFinish()
    }
}
