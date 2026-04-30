import SwiftUI

struct PrivacySettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = PrivacySettingsViewModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let showsDoneButton: Bool

    @State private var showProSheet = false

    init(showsDoneButton: Bool = true) {
        self.showsDoneButton = showsDoneButton
    }

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                    header

                    // Neuroline Pro upgrade entry
                    proUpgradeCard

                    memoryOSCard {
                        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                            Text("Your memories stay on this device")
                                .font(NeurolineMemoryOS.Typography.sectionTitle())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                            Text("Neuroline keeps your captured thoughts, local recall, and reflections private to this iPhone.")
                                .font(NeurolineMemoryOS.Typography.body())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                                .lineSpacing(3)
                            reassuranceBullet("No account required")
                            reassuranceBullet("No cloud sync in this version")
                            reassuranceBullet("No audio is uploaded")
                            reassuranceBullet("No thoughts are sent to a server")
                            reassuranceBullet("You can export or delete your data anytime")
                        }
                    }

                    sectionTitle("Appearance")
                    memoryOSCard {
                        AppearanceSettingsView()
                    }

                    sectionTitle("Local Intelligence")
                    VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                        ForEach(viewModel.modelStatuses) { item in
                            capabilityTile(item)
                        }
                    }

                    sectionTitle("Storage")
                    memoryOSCard {
                        VStack(alignment: .leading, spacing: 8) {
                            storageRow("Local memories", viewModel.formatBytes(viewModel.storage.thoughtsDatabaseBytes))
                            divider
                            storageRow("Voice audio", viewModel.storage.voiceFilesBytes == 0 ? "Not retained" : viewModel.formatBytes(viewModel.storage.voiceFilesBytes))
                            divider
                            storageRow("App AI resources", viewModel.formatBytes(viewModel.storage.bundledModelBytes))
                            divider
                            storageRow("Total local data", viewModel.formatBytes(viewModel.storage.totalBytes), emphasized: true)
                        }
                    }

                    sectionTitle("Data Controls")
                    memoryOSCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Export creates a local file you can keep, share, or archive.")
                                .font(NeurolineMemoryOS.Typography.caption())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            HStack(spacing: 10) {
                                actionButton("Export JSON") { Task { await viewModel.exportJSON() } }
                                actionButton("Export Markdown") { Task { await viewModel.exportMarkdown() } }
                            }
                            if let exportURL = viewModel.exportURL {
                                ShareLink(item: exportURL) {
                                    Text("Share export file")
                                        .font(NeurolineMemoryOS.Typography.caption())
                                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                                }
                            }
                            divider
                            Button(role: .destructive) {
                                viewModel.showDeleteConfirmation = true
                            } label: {
                                Text("Delete all local data")
                                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, NeurolineMemoryOS.Spacing.sm)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    sectionTitle("Local AI Notices")
                    memoryOSCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Attribution & notices")
                                .font(NeurolineMemoryOS.Typography.bodyMedium())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                            Text("Local intelligence attributions and notices are listed here.")
                                .font(NeurolineMemoryOS.Typography.caption())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            Text("TODO: Add full model license notices before App Store release.")
                                .font(NeurolineMemoryOS.Typography.caption())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                        }
                    }

                    if let errorState = viewModel.errorState {
                        InlineErrorView(message: errorState.message, actionTitle: errorState.actionTitle)
                    }

                    if let toast = viewModel.toastMessage {
                        memoryOSCard {
                            Text(toast)
                                .font(NeurolineMemoryOS.Typography.bodyMedium())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        }
                    }

                    Spacer(minLength: 120)
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.xxxl)
            }
        }
        .sheet(isPresented: $showProSheet) {
            NeurolineProView(
                onContinueFree: { showProSheet = false },
                onDismiss: { showProSheet = false }
            )
        }
        .task { await viewModel.load() }
        .alert("Delete all local data?", isPresented: $viewModel.showDeleteConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Delete All Data", role: .destructive) {
                Task { await viewModel.deleteAllData() }
            }
        } message: {
            Text("This removes your thoughts, imports, memories, embeddings, links, and reflections from this device. This cannot be undone.")
        }
    }

    // MARK: - Pro Upgrade Card

    private var proUpgradeCard: some View {
        Button {
            showProSheet = true
        } label: {
            HStack(spacing: 14) {
                // Compact memory orb
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.3),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 0,
                                endRadius: 22
                            )
                        )
                        .frame(width: 44, height: 44)
                        .blur(radius: 6)

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.neuralViolet,
                                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.8)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 36, height: 36)

                    Image(systemName: "sparkles")
                        .font(.neurolineRounded(14, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Neuroline Pro")
                        .font(NeurolineMemoryOS.Typography.cardTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    Text("Unlock your full private memory layer")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
            .background(
                LinearGradient(
                    colors: [
                        NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08),
                        NeurolineMemoryOS.Colors.memoryBlue.opacity(0.04)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35),
                                NeurolineMemoryOS.Colors.border
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        }
        .buttonStyle(MemoryButtonStyle())
        .accessibilityLabel("Neuroline Pro — Unlock your full private memory layer")
        .accessibilityHint("Opens the pricing screen")
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("PRIVATE MEMORY SPACE")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .kerning(1.1)
                Text("Privacy & Local AI")
                    .font(NeurolineMemoryOS.Typography.screenTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                OnDeviceMemoryBadge()
            }
            Spacer()
            if showsDoneButton {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.neurolineRounded(12, weight: .bold))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .frame(width: 34, height: 34)
                        .background(NeurolineMemoryOS.Colors.surfaceElevated)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1))
                }
                .buttonStyle(MemoryButtonStyle())
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(NeurolineMemoryOS.Typography.micro())
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            .kerning(0.9)
            .padding(.top, NeurolineMemoryOS.Spacing.sm)
    }

    private var divider: some View {
        Rectangle()
            .fill(NeurolineMemoryOS.Colors.borderSubtle)
            .frame(height: 1)
    }

    private func reassuranceBullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Circle().fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.65)).frame(width: 5, height: 5).padding(.top, 6)
            Text(text)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        }
    }

    private func storageRow(_ title: String, _ value: String, emphasized: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            Spacer()
            Text(value)
                .font(emphasized ? NeurolineMemoryOS.Typography.bodyMedium() : NeurolineMemoryOS.Typography.body())
                .foregroundStyle(emphasized ? NeurolineMemoryOS.Colors.textPrimary : NeurolineMemoryOS.Colors.textSecondary)
        }
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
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

    private func capabilityTile(_ item: ModelStatusItem) -> some View {
        memoryOSCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(item.title)
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    Spacer()
                    Text(item.statusText)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(item.statusText == "Ready" || item.statusText == "Active"
                                         ? NeurolineMemoryOS.Colors.neuralViolet
                                         : NeurolineMemoryOS.Colors.textTertiary)
                }
                Text(item.purpose)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                if let detail = item.detail {
                    Text(detail)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
            }
        }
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
            .shadow(
                color: NeurolineMemoryOS.Elevation.card().0,
                radius: NeurolineMemoryOS.Elevation.card().1,
                x: 0,
                y: reduceMotion ? 0 : NeurolineMemoryOS.Elevation.card().3
            )
    }
}
