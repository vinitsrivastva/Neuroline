import SwiftUI

enum SoftUpdateDismissStore {
    static let key = "neuroline.softUpdate.dismissed.token"

    static func tokenForCurrentSession(config: AppRemoteConfig) -> String {
        "\(AppVersionChecker.bundleMarketingVersionForAnalytics)|\(config.appLatestVersion)"
    }

    static func isDismissed(for config: AppRemoteConfig) -> Bool {
        UserDefaults.standard.string(forKey: key) == tokenForCurrentSession(config: config)
    }

    static func recordDismiss(config: AppRemoteConfig) {
        UserDefaults.standard.set(tokenForCurrentSession(config: config), forKey: key)
    }
}

// MARK: - Force update (blocking)

struct ForceUpdateBlockingView: View {
    let storeURLString: String

    private static let subtitle = """
    This version of Neuroline is no longer supported. Please update to continue using your private memory space.
    """

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            VStack(spacing: NeurolineMemoryOS.Spacing.xl) {
                Spacer(minLength: 32)

                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                    Text("Update required")
                        .font(NeurolineMemoryOS.Typography.screenTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                    Text(Self.subtitle)
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    AppVersionChecker.openStore(urlString: storeURLString)
                } label: {
                    Text("Update Neuroline")
                        .font(NeurolineMemoryOS.Typography.sectionTitle())
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(NeurolineMemoryOS.Gradients.memoryOrb)
                        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                                .strokeBorder(.white.opacity(0.28), lineWidth: 1.2)
                        )
                        .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35), radius: 22, x: 0, y: 10)
                }
                .buttonStyle(MemoryButtonStyle())

                Text("Updating keeps your reflections, timeline, and capture on-device — nothing about your memories is uploaded when you tap Update.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 40)
            }
            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        }
    }
}

// MARK: - Soft update sheet

struct SoftUpdatePromptSheet: View {
    let storeURLString: String
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                FluidicMemoryBackground()

                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                    Text("A newer version is available")
                        .font(NeurolineMemoryOS.Typography.sectionTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                    Text("Update Neuroline for the latest memory improvements.")
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .lineSpacing(4)

                    Button {
                        AppVersionChecker.openStore(urlString: storeURLString)
                    } label: {
                        Text("Update")
                            .font(NeurolineMemoryOS.Typography.sectionTitle())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(NeurolineMemoryOS.Gradients.memoryOrb)
                            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
                    }
                    .buttonStyle(MemoryButtonStyle())

                    Button {
                        SoftUpdateDismissStore.recordDismiss(config: RemoteConfigService.shared.config)
                        onDismiss()
                    } label: {
                        Text("Not now")
                            .font(NeurolineMemoryOS.Typography.bodyMedium())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(MemoryButtonStyle())
                }
                .padding(NeurolineMemoryOS.Spacing.xl)
            }
        }
    }
}

extension SoftUpdateDismissStore {
    static func offerSoft(config: AppRemoteConfig) -> Bool {
        guard AppVersionChecker.shouldOfferSoftUpdate(config: config) else { return false }
        guard !SoftUpdateDismissStore.isDismissed(for: config) else { return false }
        return true
    }
}

// MARK: - Feature temporarily unavailable

struct FeatureTemporarilyUnavailableView: View {
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text("This feature is temporarily unavailable.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .lineSpacing(4)

                Text("Please update Neuroline or try again later.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }
            .padding(NeurolineMemoryOS.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
            )
            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
            .padding(.top, NeurolineMemoryOS.Spacing.xl)
        }
    }
}
