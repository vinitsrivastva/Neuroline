import SwiftUI

struct RemindMeSheet: View {
    let thought: Thought
    @ObservedObject var viewModel: ThoughtDetailViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var isScheduling = false
    @State private var selectedQuickTime: ReminderQuickTime?
    @State private var customDate = Date().addingTimeInterval(60 * 60)
    @State private var notificationPrivacy = ReminderPrivacyMode.preferredDefault

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Remind me about this")
                            .font(.neurolineRounded(20, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                        Text("Choose how Neuroline should keep this thought close.")
                            .font(.neurolineRounded(14, weight: .regular))
                            .foregroundStyle(NeurolineTheme.Colors.adaptiveTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)

                    optionRow(
                        icon: "rectangle.grid.1x2",
                        title: "Show on Home Screen",
                        subtitle: "Keep this thought visible in your Neuroline widget",
                        selected: viewModel.isPinnedForWidget,
                        accessibilityHint: "Pins this thought to the Neuroline Home Screen widget"
                    ) {
                        Task { await toggleHomeScreen() }
                    }

                    optionRow(
                        icon: "clock",
                        title: "Remind at a Time",
                        subtitle: "Bring this thought back later",
                        selected: isScheduling || viewModel.reminder != nil,
                        accessibilityHint: "Schedule a local notification for this thought"
                    ) {
                        isScheduling = true
                    }

                    if isScheduling {
                        schedulingSection
                    }

                    if viewModel.reminder != nil {
                        Button(role: .destructive) {
                            Task { await removeScheduledReminder() }
                        } label: {
                            Text("Cancel Reminder")
                                .font(.neurolineRounded(14, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.red.opacity(0.85))
                    }

                    optionRow(
                        icon: "lock.rectangle",
                        title: "Keep on Lock Screen",
                        subtitle: viewModel.isOnLockScreen
                            ? "On your Lock Screen"
                            : "Keep this thought prominent until you're done",
                        selected: viewModel.isOnLockScreen,
                        accessibilityHint: "Starts a Neuroline Live Activity on the Lock Screen"
                    ) {
                        Task { await enableLockScreen() }
                    }

                    if viewModel.isOnLockScreen {
                        lockScreenPrivacySection

                        Button {
                            Task { await removeLockScreen() }
                        } label: {
                            Text("Remove from Lock Screen")
                                .font(.neurolineRounded(14, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextSecondary)
                    }
                }
                .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
                .padding(.bottom, 28)
            }
            .background(NeurolineTheme.Colors.adaptiveBackground.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .font(.neurolineRounded(14, weight: .semibold))
                }
            }
        }
        .onAppear {
            if let reminder = viewModel.reminder {
                isScheduling = true
                notificationPrivacy = reminder.privacyMode
                customDate = max(reminder.scheduledAt, Date().addingTimeInterval(60))
                selectedQuickTime = .custom
            }
        }
        .alert(
            "Replace Lock Screen reminder?",
            isPresented: $viewModel.showReplaceConfirmation
        ) {
            Button("Replace") {
                Task { await confirmReplace() }
            }
            Button("Cancel", role: .cancel) {
                viewModel.pendingReplacementThought = nil
            }
        } message: {
            Text(replaceMessage)
        }
        .alert("Add Neuroline to your Home Screen", isPresented: $viewModel.showHomeScreenSetup) {
            Button("Got it") {
                UserDefaults.standard.set(true, forKey: WidgetSharedStorage.homeScreenHintShownKey)
            }
        } message: {
            Text("Add the Neuroline widget from the iPhone widget gallery. After that, any thought you show on the Home Screen will update automatically.")
        }
        .alert(
            "Live Activities are off",
            isPresented: $viewModel.showLiveActivitiesDisabledAlert
        ) {
            Button("Open Settings") {
                NotificationManager.shared.openAppSettings()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enable Live Activities for Neuroline in Settings to keep important thoughts on your Lock Screen.")
        }
        .alert(
            "Notifications are off",
            isPresented: Binding(
                get: { viewModel.showNotificationDeniedAlert },
                set: { viewModel.showNotificationDeniedAlert = $0 }
            )
        ) {
            Button("Open Settings") {
                NotificationManager.shared.openAppSettings()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enable notifications in Settings if you want Neuroline to bring this thought back at a specific time.")
        }
    }

    private var replaceMessage: String {
        let current = viewModel.pendingReplacementThought.map {
            LiveReminderCopy.title(from: $0.content)
        } ?? "another thought"
        let next = LiveReminderCopy.title(from: thought.content)
        return "Current:\n\(current)\n\nNew:\n\(next)"
    }

    private var lockScreenPrivacySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Lock Screen Content")
                .font(.neurolineRounded(11, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                .textCase(.uppercase)
                .kerning(0.8)

            privacyChoices(selection: viewModel.lockScreenPrivacy) { mode in
                Task { await viewModel.updateLockScreenPrivacy(mode) }
            }
        }
        .padding(.top, 2)
    }

    private var schedulingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("When")
                .font(.neurolineRounded(11, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                .textCase(.uppercase)
                .kerning(0.8)

            let options = ReminderQuickTime.available(now: Date())
            VStack(spacing: 8) {
                ForEach(options) { option in
                    Button {
                        selectedQuickTime = option
                        if option != .custom, let date = option.date(now: Date()) {
                            customDate = date
                        }
                    } label: {
                        HStack {
                            Text(option.title)
                                .font(.neurolineRounded(14, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                            Spacer()
                            if let date = option.date(now: Date()), option != .custom {
                                Text(ThoughtReminderFormatting.relativeDateTime(date))
                                    .font(.neurolineRounded(12, weight: .regular))
                                    .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                            }
                            if selectedQuickTime == option {
                                Image(systemName: "checkmark")
                                    .font(.neurolineRounded(12, weight: .semibold))
                                    .foregroundStyle(NeurolineTheme.Colors.primary)
                            }
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 12)
                        .background(NeurolineTheme.Colors.adaptiveSurfaceInset)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedQuickTime == option ? .isSelected : [])
                }
            }

            if selectedQuickTime == .custom {
                DatePicker(
                    "Date and time",
                    selection: $customDate,
                    in: Date()...,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.compact)
                .font(.neurolineRounded(14, weight: .regular))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Notification Content")
                    .font(.neurolineRounded(11, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                    .textCase(.uppercase)
                    .kerning(0.8)

                privacyChoices(selection: notificationPrivacy) { mode in
                    notificationPrivacy = mode
                }
            }

            Button {
                Task { await saveReminder() }
            } label: {
                if viewModel.isSavingReminder {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                } else {
                    Text("Save Reminder")
                        .font(.neurolineRounded(15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
            }
            .background(NeurolineTheme.Colors.primary)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .disabled(viewModel.isSavingReminder || resolvedDate == nil)
            .padding(.top, 4)
        }
        .padding(.top, 4)
    }

    private func privacyChoices(
        selection: ReminderPrivacyMode,
        onSelect: @escaping (ReminderPrivacyMode) -> Void
    ) -> some View {
        ForEach(ReminderPrivacyMode.allCases, id: \.self) { mode in
            Button {
                onSelect(mode)
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: selection == mode ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(
                            selection == mode
                                ? NeurolineTheme.Colors.primary
                                : NeurolineTheme.Colors.adaptiveTextMuted
                        )
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mode.title)
                            .font(.neurolineRounded(14, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                        Text(mode.subtitle)
                            .font(.neurolineRounded(12, weight: .regular))
                            .foregroundStyle(NeurolineTheme.Colors.adaptiveTextMuted)
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selection == mode ? .isSelected : [])
        }
    }

    private var resolvedDate: Date? {
        if let selectedQuickTime, selectedQuickTime != .custom {
            return selectedQuickTime.date(now: Date())
        }
        return customDate
    }

    private func optionRow(
        icon: String,
        title: String,
        subtitle: String,
        selected: Bool,
        accessibilityHint: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.neurolineRounded(16, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.primary)
                    .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.neurolineRounded(16, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextPrimary)
                    Text(subtitle)
                        .font(.neurolineRounded(13, weight: .regular))
                        .foregroundStyle(NeurolineTheme.Colors.adaptiveTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.neurolineRounded(18, weight: .medium))
                    .foregroundStyle(selected ? NeurolineTheme.Colors.primary : NeurolineTheme.Colors.adaptiveTextMuted)
            }
            .padding(14)
            .background(NeurolineTheme.Colors.adaptiveSurfaceInset)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        selected ? NeurolineTheme.Colors.primary.opacity(0.35) : Color.clear,
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(selected ? "Selected" : "Not selected")
        .accessibilityHint(accessibilityHint ?? subtitle)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func toggleHomeScreen() async {
        let enabling = !viewModel.isPinnedForWidget
        let success = await viewModel.setHomeScreenPinned(enabling)
        guard success else { return }
        if enabling {
            RemindMeHaptics.pinned()
            if !UserDefaults.standard.bool(forKey: WidgetSharedStorage.homeScreenHintShownKey) {
                viewModel.showHomeScreenSetup = true
            }
        } else {
            RemindMeHaptics.removed()
        }
    }

    private func enableLockScreen() async {
        guard !viewModel.isOnLockScreen else { return }
        let result = await viewModel.requestLockScreen()
        if result == .enabled || result == .alreadyEnabled {
            RemindMeHaptics.pinned()
        }
    }

    private func confirmReplace() async {
        let replaced = await viewModel.confirmReplaceLockScreen()
        if replaced {
            RemindMeHaptics.pinned()
        }
    }

    private func removeLockScreen() async {
        let removed = await viewModel.removeLockScreen()
        if removed {
            RemindMeHaptics.removed()
        }
    }

    private func saveReminder() async {
        guard let date = resolvedDate else { return }
        let saved = await viewModel.saveReminder(at: date, privacyMode: notificationPrivacy)
        if saved {
            RemindMeHaptics.saved()
        }
    }

    private func removeScheduledReminder() async {
        let removed = await viewModel.removeScheduledReminder()
        if removed {
            isScheduling = false
            RemindMeHaptics.removed()
        }
    }
}

enum ReminderQuickTime: String, Identifiable, Equatable {
    case inOneHour
    case tonight
    case tomorrowMorning
    case tomorrowEvening
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inOneHour: return "In 1 hour"
        case .tonight: return "Tonight"
        case .tomorrowMorning: return "Tomorrow morning"
        case .tomorrowEvening: return "Tomorrow evening"
        case .custom: return "Pick date & time"
        }
    }

    func date(now: Date) -> Date? {
        let calendar = Calendar.current
        switch self {
        case .inOneHour:
            return now.addingTimeInterval(60 * 60)
        case .tonight:
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.hour = 20
            components.minute = 0
            guard let tonight = calendar.date(from: components), tonight > now.addingTimeInterval(5) else {
                return nil
            }
            return tonight
        case .tomorrowMorning:
            let start = calendar.startOfDay(for: now)
            return calendar.date(byAdding: DateComponents(day: 1, hour: 9), to: start)
        case .tomorrowEvening:
            let start = calendar.startOfDay(for: now)
            return calendar.date(byAdding: DateComponents(day: 1, hour: 20), to: start)
        case .custom:
            return nil
        }
    }

    static func available(now: Date) -> [ReminderQuickTime] {
        var items: [ReminderQuickTime] = [.inOneHour]
        if ReminderQuickTime.tonight.date(now: now) != nil { items.append(.tonight) }
        items.append(.tomorrowMorning)
        items.append(.tomorrowEvening)
        items.append(.custom)
        return items
    }
}
