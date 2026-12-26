import SwiftUI

struct PrivacySettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = PrivacySettingsViewModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @AppStorage("neuroline.isPro") private var isPro = false
    let showsDoneButton: Bool

    @State private var showProSheet = false
    @State private var headerVisible = false
    @State private var contentVisible = false
    @State private var storageExpanded = false
    @State private var headerScrollOffset: CGFloat = 0
    @State private var activeLegalDocument: LegalDocumentType?
    @Environment(\.scenePhase) private var scenePhase

    init(showsDoneButton: Bool = true) {
        self.showsDoneButton = showsDoneButton
    }

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                    GeometryReader { proxy in
                        Color.clear
                            .preference(
                                key: HeaderScrollOffsetPreferenceKey.self,
                                value: proxy.frame(in: .named("privacySettingsScroll")).minY
                            )
                    }
                    .frame(height: 0)

                    header
                        .opacity(headerVisible ? 1 : 0)
                        .offset(y: headerVisible ? 0 : -8)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85),
                            value: headerVisible
                        )

                    VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                        if !isPro {
                            proUpgradeCard
                        }

                        privacyPromiseCard

                        settingsSection("Appearance") {
                            memoryOSCard {
                                AppearanceSettingsView()
                            }
                        }

                        settingsSection("Private memory features") {
                            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                                ForEach(viewModel.modelStatuses) { item in
                                    capabilityTile(item)
                                }
                            }
                        }

                        if EnhancedAIModelFeature.showsSettingsSection, isPro {
                            settingsSection("Enhanced AI") {
                                EnhancedAIModelSettingsCard(
                                    manager: AppServices.shared.enhancedAIModelManager,
                                    isPro: isPro,
                                    onUpgrade: { showProSheet = true }
                                )
                            }
                        }

                        settingsSection("Reminders & Notifications") {
                            remindersNotificationsCard
                        }

                        settingsSection("Neuroline Keyboard") {
                            keyboardSettingsCard
                        }

                        settingsSection("Data controls") {
                            dataControlsCard
                        }

                        settingsSection("Privacy & notices") {
                            legalCard
                        }

                        if let errorState = viewModel.errorState {
                            InlineErrorView(
                                message: errorState.message,
                                actionTitle: errorState.actionTitle
                            )
                        }

                        if let toast = viewModel.toastMessage {
                            toastBanner(toast)
                        }
                    }
                    .opacity(contentVisible ? 1 : 0)
                    .offset(y: contentVisible ? 0 : 10)
                    .animation(
                        reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82).delay(0.10),
                        value: contentVisible
                    )

                    Spacer(minLength: 120)
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.xl)
            }
            .coordinateSpace(name: "privacySettingsScroll")
            .onPreferenceChange(HeaderScrollOffsetPreferenceKey.self) { offset in
                headerScrollOffset = offset
            }
        }
        .overlay(alignment: .top) {
            compactCenteredHeader
        }
        .sheet(isPresented: $showProSheet) {
            NeurolineProView(
                onDismiss: { showProSheet = false },
                mode: .inAppUpgrade,
                upgradeSource: .general
            )
        }
        .sheet(item: $activeLegalDocument) { documentType in
            LegalWebViewSheet(documentType: documentType) {
                activeLegalDocument = nil
            }
        }
        .task {
            await viewModel.load()
            headerVisible = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                contentVisible = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await viewModel.refreshReminderState() }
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

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("Privacy & Settings")
                    .font(NeurolineMemoryOS.Typography.screenTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                Text("Control how Neuroline looks, stores, and protects your memories.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)

                OnDeviceMemoryBadge()
                    .padding(.top, 2)

                if isPro {
                    proMemberPill
                        .padding(.top, 2)
                }
            }

            Spacer(minLength: NeurolineMemoryOS.Spacing.md)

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
                .accessibilityLabel("Close settings")
            }
        }
    }

    private var compactCenteredHeader: some View {
        GeometryReader { proxy in
            let topInset = proxy.safeAreaInsets.top
            let progress = min(max((-headerScrollOffset - 16) / 40, 0), 1)

            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(0.90 * progress)

                HStack {
                    Spacer()
                    Text("Privacy & Settings")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .opacity(progress)
                    Spacer()
                }
                .padding(.bottom, 10)

                Rectangle()
                    .fill(NeurolineMemoryOS.Colors.borderSubtle.opacity(0.65))
                    .frame(height: 0.5)
                    .opacity(progress)
            }
            .frame(height: topInset + 44, alignment: .bottom)
            .ignoresSafeArea(edges: .top)
            .animation(
                reduceMotion ? .none : .easeInOut(duration: 0.2),
                value: progress
            )
            .allowsHitTesting(false)
        }
        .frame(height: 88)
    }

    // MARK: - Pro Upgrade Card

    private var proUpgradeCard: some View {
        Button { showProSheet = true } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.30), .clear],
                                center: .center, startRadius: 0, endRadius: 22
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
                                startPoint: .topLeading, endPoint: .bottomTrailing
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
                    startPoint: .topLeading, endPoint: .bottomTrailing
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
                            startPoint: .topLeading, endPoint: .bottomTrailing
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

    // MARK: - Privacy Promise Card

    private var privacyPromiseCard: some View {
        memoryOSCard {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    ZStack {
                        Circle()
                            .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.09))
                            .frame(width: 36, height: 36)
                        Image(systemName: "lock.shield.fill")
                            .font(.neurolineRounded(15, weight: .medium))
                            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    }
                    Text("Your memories stay yours")
                        .font(NeurolineMemoryOS.Typography.sectionTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                }

                Text("Neuroline is designed as a private memory layer. Your captured thoughts, memory recall, and reflections stay on this iPhone in this version.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                    privacyBullet("No account required")
                    privacyBullet("No cloud sync in this version")
                    privacyBullet("No audio is uploaded")
                    privacyBullet("Your thoughts are not used to train AI")
                    privacyBullet("Export or delete your data anytime")
                }
                .padding(.top, 2)
            }
        }
    }

    private var proMemberPill: some View {
        HStack(spacing: 4) {
            Image(systemName: "infinity")
                .font(.neurolineRounded(10, weight: .bold))
            Text("Pro")
                .font(NeurolineMemoryOS.Typography.micro())
        }
        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10))
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Pro")
    }

    // MARK: - Data Controls Card

    private var keyboardSettingsCard: some View {
        memoryOSCard {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text("Recall your thoughts anywhere you type.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)

                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    Image(systemName: "keyboard")
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Neuroline Keyboard")
                            .font(NeurolineMemoryOS.Typography.cardTitle())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        Text(KeyboardIndexManager.shared.indexExists ? "Keyboard index ready" : "Open keyboard once to sync")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    }
                    Spacer()
                    Text("\(KeyboardIndexManager.shared.memoryCount) memories")
                        .font(NeurolineMemoryOS.Typography.micro())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }

                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.xs) {
                    Text("Setup instructions:")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    Text("1. Open Settings → General → Keyboard")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    Text("2. Tap Keyboards → Add New Keyboard")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    Text("3. Select Neuroline")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
            }
        }
    }

    private var dataControlsCard: some View {
        memoryOSCard {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text("Export creates a local file you can keep, share, or archive.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)

                HStack(spacing: 10) {
                    actionButton("Export JSON") { Task { await viewModel.exportJSON() } }
                    actionButton("Export Markdown") { Task { await viewModel.exportMarkdown() } }
                }

                if let exportURL = viewModel.exportURL {
                    ShareLink(item: exportURL) {
                        HStack(spacing: 5) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.neurolineRounded(11, weight: .semibold))
                            Text("Share export file")
                                .font(NeurolineMemoryOS.Typography.caption())
                        }
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    }
                }

                cardDivider

                // Advanced storage (collapsed by default)
                DisclosureGroup(
                    isExpanded: $storageExpanded,
                    content: {
                        VStack(alignment: .leading, spacing: 8) {
                            storageRow(
                                "Private memories",
                                viewModel.formatBytes(viewModel.storage.thoughtsDatabaseBytes)
                            )
                            thinDivider
                            storageRow(
                                "Voice audio",
                                viewModel.storage.voiceFilesBytes == 0 ? "Not retained" : viewModel.formatBytes(viewModel.storage.voiceFilesBytes)
                            )
                        }
                        .padding(.top, NeurolineMemoryOS.Spacing.sm)
                    },
                    label: {
                        HStack(spacing: 6) {
                            Image(systemName: "internaldrive")
                                .font(.neurolineRounded(11, weight: .semibold))
                                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                            Text("Local storage details")
                                .font(NeurolineMemoryOS.Typography.caption())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        }
                    }
                )
                .tint(NeurolineMemoryOS.Colors.textTertiary)

                cardDivider

                Button(role: .destructive) {
                    viewModel.showDeleteConfirmation = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash")
                            .font(.neurolineRounded(13, weight: .medium))
                        Text("Delete all local data")
                            .font(NeurolineMemoryOS.Typography.bodyMedium())
                    }
                    .foregroundStyle(Color.red.opacity(0.75))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, NeurolineMemoryOS.Spacing.xs)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete all local data")
                .accessibilityHint("Permanently removes all memories, thoughts, and reflections from this device")
            }
        }
    }

    // MARK: - Reminders & Notifications

    private var remindersNotificationsCard: some View {
        memoryOSCard {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text("Gentle, private nudges to help you capture thoughts before they disappear.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .center, spacing: NeurolineMemoryOS.Spacing.sm) {
                    Image(systemName: notificationStatusIcon)
                        .font(.neurolineRounded(14, weight: .medium))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    Text(notificationStatusTitle)
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                }

                if viewModel.notificationAuthorizationStatus == .notDetermined {
                    Button {
                        Task { await viewModel.requestNotificationPermissionFromSettings() }
                    } label: {
                        Text("Allow Notifications")
                            .font(NeurolineMemoryOS.Typography.bodyMedium())
                            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }

                if viewModel.notificationAuthorizationStatus == .denied {
                    Text("Enable notifications from iOS Settings to receive reminders.")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        viewModel.openNotificationSettings()
                    } label: {
                        Text("Open iOS Settings")
                            .font(NeurolineMemoryOS.Typography.bodyMedium())
                            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }

                thinDivider

                HStack(alignment: .center, spacing: NeurolineMemoryOS.Spacing.md) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Daily Thought Reminder")
                            .font(NeurolineMemoryOS.Typography.bodyMedium())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        Text("Capture what matters")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    }
                    Spacer()
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { viewModel.dailyThoughtReminderEnabled },
                            set: { newValue in
                                Task { await viewModel.setDailyThoughtReminderEnabled(newValue) }
                            }
                        )
                    )
                    .labelsHidden()
                    .disabled(
                        viewModel.isUpdatingReminder
                            || viewModel.notificationAuthorizationStatus == .denied
                    )
                }

                if viewModel.dailyThoughtReminderEnabled {
                    DatePicker(
                        "Reminder time",
                        selection: Binding(
                            get: { viewModel.dailyThoughtReminderTime },
                            set: { newValue in
                                Task { await viewModel.updateDailyThoughtReminderTime(newValue) }
                            }
                        ),
                        displayedComponents: [.hourAndMinute]
                    )
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .disabled(viewModel.notificationAuthorizationStatus != .authorized)
                }

                thinDivider

                Text("Additional reminders")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .kerning(0.6)
                    .textCase(.uppercase)

                legacyNotificationRows

                #if DEBUG
                thinDivider

                Button {
                    Task { await viewModel.sendTestNotification() }
                } label: {
                    Text("Send Test Notification")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(
                            viewModel.notificationAuthorizationStatus == .authorized
                                ? NeurolineMemoryOS.Colors.neuralViolet
                                : NeurolineMemoryOS.Colors.textTertiary
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isUpdatingReminder)
                #endif
            }
        }
    }

    @ViewBuilder
    private var legacyNotificationRows: some View {
        notificationRow(
            title: "Daily Reflection",
            subtitle: "Your evening reflection is ready.",
            isOn: Binding(
                get: { viewModel.notificationSettings.dailyReflectionEnabled },
                set: { newValue in
                    Task {
                        await viewModel.updateNotificationSettings { settings in
                            settings.dailyReflectionEnabled = newValue
                        }
                    }
                }
            ),
            time: Binding(
                get: { viewModel.notificationSettings.dateFromMinutes(viewModel.notificationSettings.dailyReflectionTimeMinutes) },
                set: { newValue in
                    Task {
                        await viewModel.updateNotificationSettings { settings in
                            settings.dailyReflectionTimeMinutes = settings.minutesFromDate(newValue)
                        }
                    }
                }
            )
        )

        thinDivider

        notificationRow(
            title: "Morning Mind Check-in",
            subtitle: "Your mind left a thread unfinished.",
            isOn: Binding(
                get: { viewModel.notificationSettings.morningCheckInEnabled },
                set: { newValue in
                    Task {
                        await viewModel.updateNotificationSettings { settings in
                            settings.morningCheckInEnabled = newValue
                        }
                    }
                }
            ),
            time: Binding(
                get: { viewModel.notificationSettings.dateFromMinutes(viewModel.notificationSettings.morningCheckInTimeMinutes) },
                set: { newValue in
                    Task {
                        await viewModel.updateNotificationSettings { settings in
                            settings.morningCheckInTimeMinutes = settings.minutesFromDate(newValue)
                        }
                    }
                }
            )
        )

        thinDivider

        notificationRow(
            title: "Forgotten Thought Reminder",
            subtitle: "One thought from yesterday is fading. Want to reconnect it?",
            isOn: Binding(
                get: { viewModel.notificationSettings.forgottenThoughtEnabled },
                set: { newValue in
                    Task {
                        await viewModel.updateNotificationSettings { settings in
                            settings.forgottenThoughtEnabled = newValue
                        }
                    }
                }
            ),
            time: Binding(
                get: { viewModel.notificationSettings.dateFromMinutes(viewModel.notificationSettings.forgottenThoughtTimeMinutes) },
                set: { newValue in
                    Task {
                        await viewModel.updateNotificationSettings { settings in
                            settings.forgottenThoughtTimeMinutes = settings.minutesFromDate(newValue)
                        }
                    }
                }
            )
        )

        thinDivider

        notificationRow(
            title: "Weekly Memory Review",
            subtitle: "Neuroline found a pattern across your recent thoughts.",
            isOn: Binding(
                get: { viewModel.notificationSettings.weeklyReviewEnabled },
                set: { newValue in
                    Task {
                        await viewModel.updateNotificationSettings { settings in
                            settings.weeklyReviewEnabled = newValue
                        }
                    }
                }
            ),
            time: Binding(
                get: { viewModel.notificationSettings.dateFromMinutes(viewModel.notificationSettings.weeklyReviewTimeMinutes) },
                set: { newValue in
                    Task {
                        await viewModel.updateNotificationSettings { settings in
                            settings.weeklyReviewTimeMinutes = settings.minutesFromDate(newValue)
                        }
                    }
                }
            )
        )
    }

    private func notificationRow(
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        time: Binding<Date>
    ) -> some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            HStack(alignment: .center, spacing: NeurolineMemoryOS.Spacing.md) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    Text(subtitle)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Toggle("", isOn: isOn)
                    .labelsHidden()
                    .disabled(viewModel.notificationAuthorizationStatus == .denied)
            }

            if isOn.wrappedValue {
                DatePicker(
                    "Time",
                    selection: time,
                    displayedComponents: [.hourAndMinute]
                )
                .datePickerStyle(.compact)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled(viewModel.notificationAuthorizationStatus != .authorized)
            }
        }
        .animation(
            reduceMotion ? .none : .easeInOut(duration: 0.2),
            value: isOn.wrappedValue
        )
    }

    private var notificationStatusTitle: String {
        switch viewModel.notificationAuthorizationStatus {
        case .authorized:
            return "Notifications Enabled"
        case .denied:
            return "Notifications Disabled"
        case .notDetermined:
            return "Allow Notifications"
        }
    }

    private var notificationStatusIcon: String {
        switch viewModel.notificationAuthorizationStatus {
        case .authorized:
            return "checkmark.circle.fill"
        case .denied:
            return "bell.slash.fill"
        case .notDetermined:
            return "bell.badge"
        }
    }

    // MARK: - Legal Card

    private var legalCard: some View {
        memoryOSCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("Review how Neuroline handles privacy, subscriptions, and private memory features.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 4)

                actionRow(icon: "hand.raised.fill", title: "Privacy Policy") {
                    activeLegalDocument = .privacyPolicy
                }
                thinDivider
                actionRow(icon: "doc.text", title: "Terms of Service") {
                    activeLegalDocument = .termsOfService
                }
                thinDivider
                actionRow(icon: "arrow.clockwise", title: viewModel.isRestoringPurchases ? "Restoring Purchases..." : "Restore Purchases") {
                    Task { await viewModel.restorePurchases() }
                }
                .disabled(viewModel.isRestoringPurchases)
                thinDivider
                actionRow(icon: "creditcard", title: "Manage Subscription") {
                    openManageSubscription()
                }
                thinDivider
                actionRow(icon: "list.bullet.rectangle", title: "Legal & Attribution") {
                    activeLegalDocument = .legalAttribution
                }
            }
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func settingsSection<Content: View>(
        _ label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            Text(label.uppercased())
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .kerning(0.9)
                .padding(.top, NeurolineMemoryOS.Spacing.xs)
            content()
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

    private func capabilityTile(_ item: ModelStatusItem) -> some View {
        memoryOSCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    HStack(spacing: 8) {
                        Image(systemName: capabilityIcon(for: item.id))
                            .font(.neurolineRounded(12, weight: .semibold))
                            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.70))
                            .frame(width: 20)

                        Text(capabilityTitle(for: item))
                            .font(NeurolineMemoryOS.Typography.bodyMedium())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    }

                    Spacer()

                    Text(item.statusText)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(
                            (item.statusText == "Ready" || item.statusText == "Active")
                                ? NeurolineMemoryOS.Colors.neuralViolet
                                : NeurolineMemoryOS.Colors.textTertiary
                        )
                }

                Text(capabilityPurpose(for: item))
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .padding(.leading, 28)

                if let detail = item.detail {
                    Text(detail)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                        .padding(.leading, 28)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(capabilityTitle(for: item)): \(item.statusText). \(capabilityPurpose(for: item))")
    }

    private func capabilityIcon(for id: String) -> String {
        switch id {
        case "voice":         return "waveform"
        case "memory-search": return "magnifyingglass.circle"
        case "local-answer":  return "sparkle.magnifyingglass"
        case "on-device-ai":  return "cpu"
        default:              return "circle"
        }
    }

    private func capabilityTitle(for item: ModelStatusItem) -> String {
        switch item.id {
        case "voice":         return "Voice capture"
        case "memory-search": return "Memory recall"
        case "local-answer":  return "Reflection patterns"
        case "on-device-ai":  return "Private memory layer"
        default:              return item.title
        }
    }

    private func capabilityPurpose(for item: ModelStatusItem) -> String {
        switch item.id {
        case "voice":         return "Turns voice into saved thoughts on this device."
        case "memory-search": return "Finds related memories by meaning."
        case "local-answer":  return "Helps surface themes across your saved thoughts."
        case "on-device-ai":  return "Your memory features stay private in this version."
        default:              return item.purpose
        }
    }

    private func privacyBullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.55))
                .frame(width: 4, height: 4)
                .padding(.top, 6)
            Text(text)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func storageRow(_ title: String, _ value: String) -> some View {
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

    private func actionRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.neurolineRounded(12, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .frame(width: 20)
                Text(title)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.neurolineRounded(10, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
    }

    private func openManageSubscription() {
        guard let url = URL(string: "https://apps.apple.com/account/subscriptions") else { return }
        openURL(url)
    }

    private func toastBanner(_ message: String) -> some View {
        memoryOSCard {
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.neurolineRounded(15, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                Text(message)
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            }
        }
    }

    private var cardDivider: some View {
        Rectangle()
            .fill(NeurolineMemoryOS.Colors.borderSubtle)
            .frame(height: 1)
    }

    private var thinDivider: some View {
        Rectangle()
            .fill(NeurolineMemoryOS.Colors.borderSubtle.opacity(0.6))
            .frame(height: 0.5)
    }
}

private struct HeaderScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

