import SwiftUI
import UIKit

struct ThoughtDetailSheet: View {
    let thought: Thought
    let onThoughtChanged: (() -> Void)?
    let onDismiss: (() -> Void)?
    let initiallyOpenRemindMe: Bool
    @StateObject private var viewModel: ThoughtDetailViewModel
    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.dismiss) private var dismiss

    init(
        thought: Thought,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        memoryLinkRepository: MemoryLinkRepository = AppServices.shared.memoryLinkRepository,
        onThoughtChanged: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil,
        initiallyOpenRemindMe: Bool = false
    ) {
        self.thought = thought
        self.onThoughtChanged = onThoughtChanged
        self.onDismiss = onDismiss
        self.initiallyOpenRemindMe = initiallyOpenRemindMe
        _viewModel = StateObject(
            wrappedValue: ThoughtDetailViewModel(
                thought: thought,
                thoughtRepository: thoughtRepository,
                memoryLinkRepository: memoryLinkRepository
            )
        )
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Capsule()
                    .fill(NeurolineTheme.Colors.adaptiveBorderStrong.opacity(0.45))
                    .frame(width: 36, height: 4)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                HStack {
                    Text("Thought")
                        .font(.neurolineRounded(18, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                    Spacer()
                    Button("Close") {
                        onDismiss?()
                        dismiss()
                    }
                    .font(.neurolineRounded(13, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.primary)
                }

                if viewModel.isEditing {
                    editCard
                } else {
                    SoftCard(tone: .white) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(viewModel.thought.content)
                                .font(.neurolineRounded(16, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                                .lineSpacing(3)

                            attachmentPreview(for: viewModel.thought)

                            Text(thoughtTimestampText(for: viewModel.thought))
                                .font(.neurolineRounded(11, weight: .medium))
                                .foregroundStyle(thoughtTimestampColor(for: viewModel.thought))
                        }
                    }
                }

                SoftCard(tone: .inset) {
                    VStack(alignment: .leading, spacing: 10) {
                        detailRow(label: "Type", value: displayType(viewModel.thought.type))
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Tags")
                                .font(.neurolineRounded(11, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                            if viewModel.thought.tags.isEmpty {
                                Text("No tags yet.")
                                    .font(.neurolineRounded(12, weight: .regular))
                                    .foregroundStyle(NeurolineTheme.Colors.adaptiveTextSecondary)
                            } else {
                                tagWrap(viewModel.thought.tags)
                            }
                        }
                        detailRow(label: "Created", value: ThoughtDateFormatter.detailString(for: viewModel.thought.createdAt))
                    }
                }

                Text("Linked memories")
                    .font(.neurolineRounded(11, weight: .semibold))
                    .kerning(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)

                if viewModel.isLoadingLinkedMemories {
                    SoftCard(tone: .inset) {
                        ProgressView()
                            .tint(NeurolineTheme.Colors.primary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                } else if let errorMessage = viewModel.errorMessage {
                    InlineErrorView(message: errorMessage)
                } else if viewModel.linkedThoughts.isEmpty {
                    SoftCard(tone: .inset) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("No linked memories yet.")
                                .font(.neurolineRounded(12, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                            Text("As you capture more thoughts, related memories will appear here.")
                                .font(.neurolineRounded(12, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        ForEach(viewModel.linkedThoughts, id: \.id) { linked in
                            SoftCard(tone: .inset) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(linked.content)
                                        .font(.neurolineRounded(13, weight: .medium))
                                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                                        .lineSpacing(2)
                                    Text(ThoughtDateFormatter.relativeString(for: linked.createdAt))
                                        .font(.neurolineRounded(11, weight: .regular))
                                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                                    if !linked.tags.isEmpty {
                                        Text(linked.tags.prefix(2).map { "#\($0)" }.joined(separator: " "))
                                            .font(.neurolineRounded(11, weight: .medium))
                                            .foregroundStyle(NeurolineTheme.Colors.primary.opacity(0.75))
                                    }
                                }
                            }
                        }
                    }
                }

                SoftCard(tone: .white) {
                    VStack(spacing: 10) {
                        if viewModel.isEditing {
                            HStack(spacing: 10) {
                                Button("Cancel") {
                                    viewModel.cancelEditing()
                                }
                                .buttonStyle(.plain)
                                .font(.neurolineRounded(13, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(NeurolineTheme.Colors.adaptiveSurfaceInset)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                Button(viewModel.isSavingEdit ? "Saving..." : "Save") {
                                    Task {
                                        _ = await viewModel.saveEdits(onThoughtChanged: onThoughtChanged)
                                        await viewModel.loadLinkedMemories()
                                    }
                                }
                                .buttonStyle(.plain)
                                .font(.neurolineRounded(13, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(NeurolineTheme.Colors.adaptiveSurfaceInset)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .disabled(viewModel.isSavingEdit)
                            }
                        } else {
                            remindMeAction

                            HStack(spacing: 10) {
                                Button {
                                    viewModel.startEditing()
                                } label: {
                                    Text("Edit")
                                        .font(.neurolineRounded(13, weight: .semibold))
                                        .foregroundStyle(NeurolineTheme.Colors.primary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(NeurolineTheme.Colors.adaptiveSurfaceInset)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    onDismiss?()
                                    dismiss()
                                } label: {
                                    Text("Close")
                                        .font(.neurolineRounded(13, weight: .semibold))
                                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(NeurolineTheme.Colors.adaptiveSurfaceInset)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Button {
                            viewModel.showDeleteConfirmation = true
                        } label: {
                            if viewModel.isDeleting {
                                ProgressView()
                                    .frame(maxWidth: .infinity)
                            } else {
                                Text("Delete Thought")
                                    .font(.neurolineRounded(13, weight: .semibold))
                                    .foregroundStyle(.red.opacity(0.9))
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .background(NeurolineTheme.Colors.adaptiveBackground.ignoresSafeArea())
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .task {
            #if DEBUG
            print("🧠 Opening thought detail id=\(viewModel.thought.id)")
            #endif
            await viewModel.loadLinkedMemories()
            await viewModel.loadRemindMeState()
            if initiallyOpenRemindMe {
                viewModel.showRemindMeSheet = true
            }
        }
        .sheet(isPresented: $viewModel.showRemindMeSheet) {
            RemindMeSheet(thought: viewModel.thought, viewModel: viewModel)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert("Delete this thought?", isPresented: $viewModel.showDeleteConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                Task {
                    let deleted = await viewModel.deleteThought()
                    if deleted {
                        onThoughtChanged?()
                        onDismiss?()
                        dismiss()
                    }
                }
            }
        } message: {
            Text("This removes it from your private timeline on this device.")
        }
    }

    private var editCard: some View {
        SoftCard(tone: .white) {
            VStack(alignment: .leading, spacing: 10) {
                TextEditor(text: $viewModel.editableContent)
                    .font(.neurolineRounded(14, weight: .regular))
                    .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 120)

                HStack {
                    Text("Type")
                        .font(.neurolineRounded(12, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                    Spacer()
                    Picker("Type", selection: $viewModel.editableType) {
                        Text("Thought").tag(ThoughtType.thought)
                        Text("Reflection").tag(ThoughtType.reflection)
                        Text("Reminder").tag(ThoughtType.reminder)
                        Text("Idea").tag(ThoughtType.idea)
                        Text("Decision").tag(ThoughtType.decision)
                        Text("Intention").tag(ThoughtType.intention)
                    }
                    .pickerStyle(.menu)
                }

                VStack(alignment: .leading, spacing: 6) {
                    TextField("rest, clarity, family", text: $viewModel.editableTagsText)
                        .font(.neurolineRounded(13, weight: .regular))
                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("Separate tags with commas.")
                        .font(.neurolineRounded(11, weight: .regular))
                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                }

                if let editErrorMessage = viewModel.editErrorMessage {
                    Text(editErrorMessage)
                        .font(.neurolineRounded(12, weight: .medium))
                        .foregroundStyle(.red.opacity(0.8))
                }
            }
        }
    }

    @ViewBuilder
    private func attachmentPreview(for thought: Thought) -> some View {
        if let rel = thought.attachmentLocalRelativePath,
           let kind = thought.attachmentKind {
            if kind == .image {
                if let ui = ThoughtAttachmentStorage.loadUIImage(relativePath: rel) {
                    Image(uiImage: ui)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 280)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            } else {
                let fileLabel = (try? ThoughtAttachmentStorage.resolvedFileURL(relativePath: rel).lastPathComponent) ?? "Attachment"
                VStack(alignment: .leading, spacing: 4) {
                    Text(localAttachmentLabel(kind: kind))
                        .font(.neurolineRounded(12, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.primary)
                    Text(fileLabel)
                        .font(.neurolineRounded(12, weight: .regular))
                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                }
                .padding(.top, 6)
            }
        }
    }

    private func localAttachmentLabel(kind: ThoughtAttachmentKind) -> String {
        switch kind {
        case .image: return "Image memory"
        case .pdf: return "PDF attachment"
        case .document: return "Document attachment"
        case .unknown: return "Attachment"
        }
    }

    private var remindMeAction: some View {
        Button {
            viewModel.showRemindMeSheet = true
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: viewModel.remindMeIcon)
                    .font(.neurolineRounded(14, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.primary)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.remindMeTitle)
                        .font(.neurolineRounded(13, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.primary)

                    ForEach(viewModel.remindMeStatusLines, id: \.self) { line in
                        Text(line)
                            .font(.neurolineRounded(11, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.adaptiveTextSecondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.neurolineRounded(11, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(viewModel.remindMeTitle)
        .accessibilityHint("Choose how Neuroline should bring this thought back")
        .disabled(viewModel.isEditing)
    }

    private func displayType(_ type: ThoughtType) -> String {
        switch type {
        case .thought: return "Thought"
        case .reflection: return "Reflection"
        case .reminder: return "Reminder"
        case .idea: return "Idea"
        case .decision: return "Decision"
        case .intention: return "Intention"
        }
    }

    private func thoughtTimestampText(for thought: Thought) -> String {
        ThoughtScheduleFormatter.capsuleTimestamp(for: thought).text
    }

    private func thoughtTimestampColor(for thought: Thought) -> Color {
        let display = ThoughtScheduleFormatter.capsuleTimestamp(for: thought)
        if display.isOverdue {
            return Color(red: 0.78, green: 0.36, blue: 0.36)
        }
        return NeurolineTheme.Colors.adaptiveTextMuted
    }

    private func detailRow(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.neurolineRounded(11, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
            Text(value)
                .font(.neurolineRounded(13, weight: .medium))
                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
        }
    }

    private func tagWrap(_ tags: [String]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    TagChip(text: "#\(tag)")
                }
            }
        }
    }
}
