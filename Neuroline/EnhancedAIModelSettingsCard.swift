import SwiftUI

struct EnhancedAIModelSettingsCard: View {
    @ObservedObject var manager: EnhancedAIModelManager
    let isPro: Bool
    let onUpgrade: () -> Void

    @State private var showWiFiWarning = false
    @State private var isOnWiFi = true

    var body: some View {
        memoryOSCard {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                header

                Text("Download a stronger on-device model for deeper reflections, memory chat, and smarter insights. Recommended on Wi-Fi.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                metadataRows

                if !isPro {
                    proGateRow
                } else {
                    actionArea
                }
            }
        }
        .onAppear {
            manager.refreshState()
        }
        .onChange(of: manager.pendingWiFiConfirmation) { _, pending in
            guard pending else { return }
            Task {
                isOnWiFi = await NetworkConnectionHelper.isOnWiFi()
                showWiFiWarning = true
            }
        }
        .alert("Download on Wi-Fi?", isPresented: $showWiFiWarning) {
            Button("Cancel", role: .cancel) {
                manager.cancelPendingDownloadConfirmation()
            }
            Button(isOnWiFi ? "Download" : "Download Anyway") {
                Task { await manager.confirmDownloadOnCurrentNetwork(isPro: isPro) }
            }
        } message: {
            if isOnWiFi {
                Text("This model is about \(manager.metadata.formattedDownloadSize). Wi-Fi is recommended for large downloads.")
            } else {
                Text("You are not on Wi-Fi. Downloading \(manager.metadata.formattedDownloadSize) over cellular may use significant data.")
            }
        }
    }

    private var header: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            ZStack {
                Circle()
                    .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.09))
                    .frame(width: 36, height: 36)
                Image(systemName: "cpu.fill")
                    .font(.neurolineRounded(15, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Enhanced AI Model")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text(manager.metadata.modelName)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }
        }
    }

    private var metadataRows: some View {
        VStack(spacing: 8) {
            metadataRow("Version", manager.metadata.modelVersion)
            metadataRow("Download size", manager.metadata.formattedDownloadSize)
            metadataRow("Requires iOS", manager.metadata.requiredIOSVersion + "+")
            metadataRow("Recommended device", manager.metadata.minimumDeviceTier.displayName)
            metadataRow(
                "Active provider",
                NeurolineAIProviderResolver.activeProvider(
                    enhancedModelInstalled: manager.state == .installed,
                    isPro: isPro
                ).displayName
            )
        }
        .padding(.top, 2)
    }

    private var proGateRow: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            Text("Neuroline Pro unlocks the enhanced on-device model.")
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)

            Button(action: onUpgrade) {
                Text("Upgrade to Pro")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08))
                    .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
        }
    }

    @ViewBuilder
    private var actionArea: some View {
        switch manager.state {
        case .notAvailable:
            Text("This device does not meet the requirements for the enhanced model yet.")
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)

        case .availableToDownload:
            primaryButton(title: "Download Enhanced AI") {
                manager.requestDownload(isPro: isPro)
            }

        case .downloading(let progress):
            VStack(alignment: .leading, spacing: 8) {
                ProgressView(value: progress)
                    .tint(NeurolineMemoryOS.Colors.neuralViolet)
                Text("Downloading… \(Int(progress * 100))%")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }

        case .installed:
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
                Text("Installed")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            }

            if !EnhancedAIModelManager.isRuntimeReady {
                Text("Inference will continue using Apple Foundation until the enhanced runtime ships.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

        case .failed(let message):
            Text(message)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(Color.orange.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            primaryButton(title: "Retry") {
                manager.retryDownload(isPro: isPro)
            }
        }
    }

    private func metadataRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            Spacer()
            Text(value)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
        }
    }

    private func primaryButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(NeurolineMemoryOS.Colors.surfaceTinted)
                .overlay(Capsule().strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1))
                .clipShape(Capsule())
        }
        .buttonStyle(MemoryButtonStyle())
    }

    @ViewBuilder
    private func memoryOSCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(NeurolineMemoryOS.Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
            )
    }
}
