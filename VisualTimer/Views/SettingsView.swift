import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var storeKitManager: StoreKitManager
    @ObservedObject var alertScheduler: AlertScheduler
    @ObservedObject var timerStore: TimerStore

    var body: some View {
        NavigationStack {
            List {
                visualStylesSection
                endSoundsSection
                preferencesSection
                permissionsSection
                proUnlockSection
            }
            .navigationTitle(Text("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("alert.done") {
                        dismiss()
                    }
                }
            }
            .task {
                await alertScheduler.refreshAuthorizationStatuses()
            }
        }
    }

    private var visualStylesSection: some View {
        Section(header: Text("settings.section.styles")) {
            ForEach(TimerStyle.allCases) { style in
                let locked = style.isPro && !storeKitManager.isProUnlocked
                let selected = settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked) == style
                Button {
                    if !locked {
                        settingsStore.selectedStyleID = style.rawValue
                    }
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(style.accentColor)
                            .frame(width: 24, height: 24)
                        Text(style.localizedName)
                            .foregroundStyle(.primary)
                        Spacer()
                        if locked {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else if selected {
                            Image(systemName: "checkmark")
                                .foregroundStyle(style.accentColor)
                        }
                    }
                }
                .disabled(locked)
            }
        }
    }

    private var endSoundsSection: some View {
        Section(header: Text("settings.section.sounds")) {
            ForEach(AlarmSoundOption.allCases) { sound in
                let locked = sound.isPro && !storeKitManager.isProUnlocked
                let selected = settingsStore.resolvedSound(isProUnlocked: storeKitManager.isProUnlocked) == sound
                HStack(spacing: 12) {
                    Button {
                        if !locked {
                            settingsStore.selectedSoundID = sound.rawValue
                        }
                        timerStore.previewSound(sound)
                    } label: {
                        HStack {
                            Image(systemName: "speaker.wave.2")
                                .foregroundStyle(.secondary)
                            Text(sound.localizedName)
                                .foregroundStyle(.primary)
                            Spacer()
                            if locked {
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else if selected {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                }
            }
        }
    }

    private var preferencesSection: some View {
        Section(header: Text("settings.section.preferences")) {
            Toggle(isOn: $settingsStore.soundEnabled) {
                Text("settings.sound_enabled")
            }
            Toggle(isOn: $settingsStore.hapticsEnabled) {
                Text("settings.haptics_enabled")
            }
            Toggle(isOn: $settingsStore.showNumeric) {
                Text("settings.show_numeric")
            }
        }
    }

    private var permissionsSection: some View {
        Section(
            header: Text("settings.section.alerts"),
            footer: Text("settings.alerts.footer")
        ) {
            if alertScheduler.isAlarmKitSupportedOnDevice {
                HStack {
                    Text("settings.alarmkit.label")
                    Spacer()
                    Text(alarmKitStatusKey)
                        .foregroundStyle(alertScheduler.alarmKitStatus == .authorized ? .green : .secondary)
                }

                if alertScheduler.alarmKitStatus == .notDetermined {
                    Button("settings.alarmkit.request") {
                        Task {
                            await alertScheduler.requestAlarmKitPermission()
                        }
                    }
                }
            }

            HStack {
                Text("settings.notifications.label")
                Spacer()
                Text(notificationStatusKey)
                    .foregroundStyle(alertScheduler.notificationStatus == .authorized ? .green : .secondary)
            }

            if alertScheduler.notificationStatus == .notDetermined {
                Button("settings.notifications.request") {
                    Task {
                        await alertScheduler.requestNotificationPermission()
                    }
                }
            }

            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label("settings.open_system_settings", systemImage: "arrow.up.forward.app")
            }
        }
    }

    private var proUnlockSection: some View {
        Section(header: Text("pro.section.title")) {
            if storeKitManager.isProUnlocked {
                Label("pro.unlocked.badge", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                    .font(.headline)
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
                }
                .padding(.vertical, 4)
            }

            Button("pro.restore_button") {
                Task {
                    await storeKitManager.restorePurchases()
                }
            }
            .disabled(storeKitManager.isPurchasing)

            if let messageKey = storeKitManager.statusMessageKey {
                Text(LocalizedStringKey(messageKey))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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
