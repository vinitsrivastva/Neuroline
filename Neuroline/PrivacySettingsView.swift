import SwiftUI

struct PrivacySettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = PrivacySettingsViewModel()
    let showsDoneButton: Bool

    init(showsDoneButton: Bool = true) {
        self.showsDoneButton = showsDoneButton
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenLabel(text: "PRIVACY & LOCAL AI")
                        .padding(.top, NeurolineTheme.Spacing.screenTop - 8)

                    OnDeviceBadge()

                    SoftCard(tone: .white) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Your memories stay on this device")
                                .font(.neurolineRounded(15, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                            Text("Neuroline stores your thoughts, voice transcripts, embeddings, and reflections locally on this iPhone. Voice transcription, memory search, and recall run on-device.")
                                .font(.neurolineRounded(12, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                            bullet("No account required")
                            bullet("No cloud sync in this version")
                            bullet("No audio is uploaded")
                            bullet("No thoughts are sent to a server")
                            bullet("You can export or delete your data anytime")
                            Text("Some AI model files are bundled inside the app to enable private local intelligence.")
                                .font(.neurolineRounded(11, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                .padding(.top, 2)
                        }
                    }

                    Text("Models")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    ForEach(viewModel.modelStatuses) { item in
                        SoftCard(tone: .inset) {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(item.title)
                                        .font(.neurolineRounded(13, weight: .semibold))
                                    Spacer()
                                    Text(item.statusText)
                                        .font(.neurolineRounded(11, weight: .semibold))
                                        .foregroundStyle(item.statusText == "Ready" || item.statusText == "Active" ? NeurolineTheme.Colors.primary : NeurolineTheme.Colors.textMuted)
                                }
                                Text(item.purpose)
                                    .font(.neurolineRounded(11, weight: .regular))
                                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                if let detail = item.detail {
                                    Text(detail)
                                        .font(.neurolineRounded(11, weight: .medium))
                                        .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                                }
                            }
                        }
                    }

                    Text("Appearance")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    AppearanceSettingsView()
                    
                    Text("Storage")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    SoftCard(tone: .white) {
                        VStack(alignment: .leading, spacing: 8) {
                            row("Local memories", viewModel.formatBytes(viewModel.storage.thoughtsDatabaseBytes))
                            row("Voice audio", viewModel.storage.voiceFilesBytes == 0 ? "Not retained" : viewModel.formatBytes(viewModel.storage.voiceFilesBytes))
                            row("App AI resources", viewModel.formatBytes(viewModel.storage.bundledModelBytes))
                            row("Total local data", viewModel.formatBytes(viewModel.storage.totalBytes))
                        }
                    }

                    Text("Data controls")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    SoftCard(tone: .white) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Export creates a local file you can save or share.")
                                .font(.neurolineRounded(11, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            HStack(spacing: 10) {
                                button("Export JSON") { Task { await viewModel.exportJSON() } }
                                button("Export Markdown") { Task { await viewModel.exportMarkdown() } }
                            }
                            if let exportURL = viewModel.exportURL {
                                ShareLink(item: exportURL) {
                                    Text("Share export file")
                                        .font(.neurolineRounded(12, weight: .semibold))
                                        .foregroundStyle(NeurolineTheme.Colors.primary)
                                }
                            }
                            Divider()
                            Button(role: .destructive) {
                                viewModel.showDeleteConfirmation = true
                            } label: {
                                Text("Delete all local data")
                                    .font(.neurolineRounded(12, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("Legal / notices")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    SoftCard(tone: .inset) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Local AI model notices")
                                .font(.neurolineRounded(12, weight: .semibold))
                            Text("Model attributions and notices are listed here.")
                                .font(.neurolineRounded(11, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            Text("TODO: Add full model license notices before App Store release.")
                                .font(.neurolineRounded(11, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        }
                    }

                    if let errorState = viewModel.errorState {
                        InlineErrorView(message: errorState.message, actionTitle: errorState.actionTitle)
                    }

                    if let toast = viewModel.toastMessage {
                        SoftCard(tone: .inset) {
                            Text(toast)
                                .font(.neurolineRounded(12, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                        }
                    }
                }
                .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
            }
            .navigationTitle("Privacy & Local AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if showsDoneButton {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { dismiss() }
                    }
                }
            }
            .task {
                await viewModel.load()
            }
            .alert("Delete all local data?", isPresented: $viewModel.showDeleteConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Delete All Data", role: .destructive) {
                    Task { await viewModel.deleteAllData() }
                }
            } message: {
                Text("This removes your thoughts, imports, memories, embeddings, links, and reflections from this device. This cannot be undone.")
            }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Circle().fill(NeurolineTheme.Colors.textMuted).frame(width: 4, height: 4).padding(.top, 6)
            Text(text)
                .font(.neurolineRounded(11, weight: .regular))
                .foregroundStyle(NeurolineTheme.Colors.textMuted)
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.neurolineRounded(12, weight: .medium))
            Spacer()
            Text(value)
                .font(.neurolineRounded(12, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.textSecondary)
        }
    }

    private func button(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.neurolineRounded(12, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(NeurolineTheme.Colors.surfaceInset)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
