import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var storeKitManager: StoreKitManager
    @ObservedObject var alertScheduler: AlertScheduler
    @ObservedObject var timerStore: TimerStore

    @State private var showingPaywall = false

    private let compactInsets = EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16)

    var body: some View {
        NavigationStack {
            List {
                visualStylesSection
                endSoundsSection
                preferencesSection
                permissionsSection
                proUnlockSection
                rateSection
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            .environment(\.defaultMinListRowHeight, 40)
            .scrollContentBackground(.hidden)
            .background(PrecisionTheme.background.ignoresSafeArea())
            .navigationTitle(Text("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("alert.done") {
                        dismiss()
                    }
                    .accessibilityIdentifier("settings.done.button")
                }
            }
            .sheet(isPresented: $showingPaywall) {
                ProPaywallSheet(
                    settingsStore: settingsStore,
                    storeKitManager: storeKitManager
                )
            }
            .task {
                await alertScheduler.refreshAuthorizationStatuses()
            }
        }
    }

    private var visualStylesSection: some View {
        Section {
            ForEach(TimerStyle.allCases) { style in
                let locked = style.isPro && !storeKitManager.isProUnlocked
                let selected = settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked) == style
                Button {
                    if locked {
                        showingPaywall = true
                    } else {
                        settingsStore.selectedStyleID = style.rawValue
                    }
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(style.accentColor)
                            .frame(width: 22, height: 22)
                            .opacity(locked ? 0.65 : 1.0)
                        Text(style.localizedName)
                            .foregroundStyle(locked ? PrecisionTheme.mutedInk : PrecisionTheme.primaryInk)
                        Spacer()
                        if locked {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(PrecisionTheme.mutedInk)
                        } else if selected {
                            Image(systemName: "checkmark")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(style.accentColor)
                        }
                    }
                }
                .listRowInsets(compactInsets)
                .listRowBackground(PrecisionTheme.cardSurface)
                .accessibilityIdentifier("settings.style.\(style.rawValue)")
                .accessibilityValue(selected ? "selected" : (locked ? "locked" : "unselected"))
            }
        } header: {
            Text("settings.section.styles")
                .precisionSectionLabel()
        }
    }

    private var endSoundsSection: some View {
        Section {
            ForEach(AlarmSoundOption.allCases) { sound in
                let locked = sound.isPro && !storeKitManager.isProUnlocked
                let selected = settingsStore.resolvedSound(isProUnlocked: storeKitManager.isProUnlocked) == sound
                Button {
                    timerStore.previewSound(sound)
                    if locked {
                        showingPaywall = true
                    } else {
                        settingsStore.selectedSoundID = sound.rawValue
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "speaker.wave.2")
                            .foregroundStyle(PrecisionTheme.mutedInk)
                            .opacity(locked ? 0.65 : 1.0)
                        Text(sound.localizedName)
                            .foregroundStyle(locked ? PrecisionTheme.mutedInk : PrecisionTheme.primaryInk)
                        Spacer()
                        if locked {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(PrecisionTheme.mutedInk)
                        } else if selected {
                            Image(systemName: "checkmark")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                    }
                }
                .listRowInsets(compactInsets)
                .listRowBackground(PrecisionTheme.cardSurface)
                .accessibilityIdentifier("settings.sound.\(sound.rawValue)")
                .accessibilityValue(selected ? "selected" : (locked ? "locked" : "unselected"))
            }
        } header: {
            Text("settings.section.sounds")
                .precisionSectionLabel()
        }
    }

    private var preferencesSection: some View {
        Section {
            Toggle(isOn: $settingsStore.soundEnabled) {
                Text("settings.sound_enabled")
                    .foregroundStyle(PrecisionTheme.primaryInk)
            }
            .listRowInsets(compactInsets)
            .listRowBackground(PrecisionTheme.cardSurface)

            Toggle(isOn: $settingsStore.hapticsEnabled) {
                Text("settings.haptics_enabled")
                    .foregroundStyle(PrecisionTheme.primaryInk)
            }
            .listRowInsets(compactInsets)
            .listRowBackground(PrecisionTheme.cardSurface)

            Toggle(isOn: $settingsStore.showNumeric) {
                Text("settings.show_numeric")
                    .foregroundStyle(PrecisionTheme.primaryInk)
            }
            .listRowInsets(compactInsets)
            .listRowBackground(PrecisionTheme.cardSurface)
        } header: {
            Text("settings.section.preferences")
                .precisionSectionLabel()
        }
    }

    private var permissionsSection: some View {
        Section {
            if alertScheduler.isAlarmKitSupportedOnDevice {
                HStack {
                    Text("settings.alarmkit.label")
                    Spacer()
                    Text(alarmKitStatusKey)
                        .foregroundStyle(alertScheduler.alarmKitStatus == .authorized ? .green : .secondary)
                }
                .listRowInsets(compactInsets)
                .listRowBackground(PrecisionTheme.cardSurface)

                if alertScheduler.alarmKitStatus == .notDetermined {
                    Button("settings.alarmkit.request") {
                        Task {
                            await alertScheduler.requestAlarmKitPermission()
                        }
                    }
                    .listRowInsets(compactInsets)
                    .listRowBackground(PrecisionTheme.cardSurface)
                }
            }

            HStack {
                Text("settings.notifications.label")
                Spacer()
                Text(notificationStatusKey)
                    .foregroundStyle(alertScheduler.notificationStatus == .authorized ? .green : .secondary)
            }
            .listRowInsets(compactInsets)
            .listRowBackground(PrecisionTheme.cardSurface)

            if alertScheduler.notificationStatus == .notDetermined {
                Button("settings.notifications.request") {
                    Task {
                        await alertScheduler.requestNotificationPermission()
                    }
                }
                .listRowInsets(compactInsets)
                .listRowBackground(PrecisionTheme.cardSurface)
            }

            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label("settings.open_system_settings", systemImage: "arrow.up.forward.app")
            }
            .listRowInsets(compactInsets)
            .listRowBackground(PrecisionTheme.cardSurface)
        } header: {
            Text("settings.section.alerts")
                .precisionSectionLabel()
        } footer: {
            Text("settings.alerts.footer")
        }
    }

    private var proUnlockSection: some View {
        Section {
            if storeKitManager.isProUnlocked {
                Label("pro.unlocked.badge", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                    .font(.headline)
                    .listRowBackground(PrecisionTheme.cardSurface)
                    .accessibilityIdentifier("settings.pro.unlocked.badge")
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("pro.headline")
                        .font(.headline)
                    Text("pro.description")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("pro.family_sharing_note")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        Task {
                            await storeKitManager.purchasePro()
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if storeKitManager.isPurchasing {
                                ProgressView()
                            } else if let price = storeKitManager.displayPrice {
                                Text(String(format: String(localized: "pro.unlock_with_price_format"), price))
                                    .font(.headline)
                            } else {
                                Text("pro.unlock_button")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(storeKitManager.isPurchasing)
                    .accessibilityIdentifier("settings.pro.purchase.button")
                }
                .padding(.vertical, 4)
                .listRowBackground(PrecisionTheme.cardSurface)
            }

            Button("pro.restore_button") {
                Task {
                    await storeKitManager.restorePurchases()
                }
            }
            .disabled(storeKitManager.isPurchasing)
            .listRowBackground(PrecisionTheme.cardSurface)
            .accessibilityIdentifier("settings.pro.restore.button")

            if let messageKey = storeKitManager.statusMessageKey {
                Text(LocalizedStringKey(messageKey))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .listRowBackground(PrecisionTheme.cardSurface)
            }
        } header: {
            Text("pro.section.title")
                .precisionSectionLabel()
        }
    }

    private var rateSection: some View {
        Section {
            Link(destination: URL(string: "https://apps.apple.com/app/id6851462828?action=write-review")!) {
                HStack(spacing: 12) {
                    Image(systemName: "star")
                        .foregroundStyle(PrecisionTheme.mutedInk)
                    Text("settings.rate_app")
                        .foregroundStyle(PrecisionTheme.primaryInk)
                    Spacer()
                    Image(systemName: "arrow.up.forward.app")
                        .foregroundStyle(PrecisionTheme.mutedInk)
                        .accessibilityHidden(true)
                }
            }
            .listRowInsets(compactInsets)
            .listRowBackground(PrecisionTheme.cardSurface)
            .accessibilityIdentifier("settings.rate_app.button")
        }
    }

    private var alarmKitStatusKey: LocalizedStringKey {
        switch alertScheduler.alarmKitStatus {
        case .authorized: return "permission.allowed"
        case .denied: return "permission.denied"
        case .notDetermined: return "permission.not_set"
        case .unavailable: return "permission.unavailable"
        }
    }

    private var notificationStatusKey: LocalizedStringKey {
        switch alertScheduler.notificationStatus {
        case .authorized: return "permission.allowed"
        case .denied: return "permission.denied"
        case .notDetermined: return "permission.not_set"
        }
    }
}

struct ProPaywallSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var storeKitManager: StoreKitManager

    private var activeStyle: TimerStyle {
        settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 22) {
                        VisualDiscView(progress: 0.78, style: activeStyle, showNumerals: false)
                            .frame(maxWidth: 168, maxHeight: 168)
                            .padding(.top, 8)
                            .accessibilityHidden(true)

                        VStack(spacing: 10) {
                            Text("pro.section.title")
                                .font(.title.weight(.bold))
                                .foregroundStyle(PrecisionTheme.primaryInk)
                            Text("pro.headline")
                                .font(.headline)
                                .foregroundStyle(activeStyle.accentColor)
                                .multilineTextAlignment(.center)
                            Text("pro.description")
                                .font(.body)
                                .foregroundStyle(PrecisionTheme.mutedInk)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 8)
                        }

                        VStack(spacing: 12) {
                            Button {
                                Task {
                                    await storeKitManager.purchasePro()
                                    if storeKitManager.isProUnlocked {
                                        dismiss()
                                    }
                                }
                            } label: {
                                HStack {
                                    Spacer()
                                    if storeKitManager.isPurchasing {
                                        ProgressView()
                                    } else if let price = storeKitManager.displayPrice {
                                        Text(String(format: String(localized: "pro.unlock_with_price_format"), price))
                                            .font(.headline)
                                    } else {
                                        Text("pro.unlock_button")
                                            .font(.headline)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 14)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(storeKitManager.isPurchasing)
                            .accessibilityIdentifier("pro.purchase.button")

                            Text("pro.family_sharing_note")
                                .font(.footnote)
                                .foregroundStyle(PrecisionTheme.mutedInk)

                            Button("pro.restore_button") {
                                Task {
                                    await storeKitManager.restorePurchases()
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(storeKitManager.isPurchasing)
                            .padding(.top, 4)
                            .accessibilityIdentifier("pro.restore.button")

                            if let messageKey = storeKitManager.statusMessageKey {
                                Text(LocalizedStringKey(messageKey))
                                    .font(.caption)
                                    .foregroundStyle(PrecisionTheme.mutedInk)
                            }
                        }
                        .padding(18)
                        .precisionCard(cornerRadius: 18)
                    }
                    .frame(maxWidth: horizontalSizeClass == .regular ? 520 : .infinity)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
                    .frame(
                        minHeight: proxy.size.height,
                        alignment: horizontalSizeClass == .regular ? .center : .top
                    )
                }
            }
            .background(PrecisionTheme.background.ignoresSafeArea())
            .accessibilityIdentifier("pro.paywall.sheet")
            .navigationTitle(Text(verbatim: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("alert.done") {
                        dismiss()
                    }
                    .accessibilityIdentifier("pro.paywall.done.button")
                }
            }
            .task {
                if storeKitManager.proProduct == nil {
                    await storeKitManager.loadProducts()
                }
            }
        }
    }
}
