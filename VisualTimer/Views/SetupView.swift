import SwiftUI

struct SetupView: View {
    @ObservedObject var timerStore: TimerStore
    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var storeKitManager: StoreKitManager
    let onOpenSettings: () -> Void
    let onOpenPaywall: () -> Void

    @State private var hours: Int = 0
    @State private var minutes: Int = 5
    @State private var seconds: Int = 0
    @State private var label: String = ""

    private var activeStyle: TimerStyle {
        settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
    }

    private var selectedTotalSeconds: Int {
        hours * 3600 + minutes * 60 + seconds
    }

    private var canStart: Bool {
        selectedTotalSeconds >= Int(TimerMath.minDuration)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VisualDiscView(progress: canStart ? 0.72 : 0.0, style: activeStyle)
                        .frame(maxWidth: 168, maxHeight: 168)
                        .padding(.top, 4)
                        .accessibilityHidden(true)

                    durationPickerCard

                    labelAndSaveCard

                    presetsSection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .navigationTitle(Text("app.name"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenSettings) {
                        Image(systemName: "slider.horizontal.3")
                            .accessibilityLabel(Text("settings.title"))
                    }
                    .accessibilityIdentifier("setup.settings.button")
                }
            }
            .safeAreaInset(edge: .bottom) {
                startButtonBar
            }
        }
    }

    private var durationPickerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("setup.duration.title")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 0) {
                unitWheel(
                    selection: $hours,
                    range: 0..<24,
                    unitKey: "unit.hours_short",
                    identifier: "setup.hours.picker"
                )
                unitWheel(
                    selection: $minutes,
                    range: 0..<60,
                    unitKey: "unit.minutes_short",
                    identifier: "setup.minutes.picker"
                )
                unitWheel(
                    selection: $seconds,
                    range: 0..<60,
                    unitKey: "unit.seconds_short",
                    identifier: "setup.seconds.picker"
                )
            }
            .frame(height: 132)
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func unitWheel(
        selection: Binding<Int>,
        range: Range<Int>,
        unitKey: LocalizedStringKey,
        identifier: String
    ) -> some View {
        VStack(spacing: 2) {
            Picker(unitKey, selection: selection) {
                ForEach(range, id: \.self) { value in
                    Text(String(format: "%02d", value))
                        .monospacedDigit()
                        .tag(value)
                }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
            .accessibilityIdentifier(identifier)

            Text(unitKey)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var labelAndSaveCard: some View {
        HStack(spacing: 10) {
            TextField(String(localized: "setup.label.placeholder"), text: $label)
                .textFieldStyle(.plain)
                .submitLabel(.done)
                .accessibilityIdentifier("setup.label.field")

            Button {
                saveCurrentAsPreset()
            } label: {
                Label("setup.save_preset", systemImage: settingsStore.canAddCustomPreset(isProUnlocked: storeKitManager.isProUnlocked) ? "bookmark.fill" : "lock.fill")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.bordered)
            .disabled(!canStart)
            .accessibilityIdentifier("setup.save_preset.button")
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("setup.presets.title")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !storeKitManager.isProUnlocked {
                    Text(String(format: String(localized: "setup.presets.free_count_format"), settingsStore.customPresets.count, SettingsStore.freeCustomPresetLimit))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("setup.presets.free_count")
                }
            }

            if !settingsStore.customPresets.isEmpty {
                VStack(spacing: 8) {
                    ForEach(settingsStore.customPresets) { preset in
                        presetRow(preset, deletable: true)
                    }
                }
            }

            VStack(spacing: 8) {
                ForEach(TimerPreset.starterPresets) { preset in
                    presetRow(preset, deletable: false)
                }
            }
        }
    }

    private func presetRow(_ preset: TimerPreset, deletable: Bool) -> some View {
        let rowStyle = TimerStyle.resolved(id: preset.styleID, isProUnlocked: storeKitManager.isProUnlocked)
        return HStack(spacing: 12) {
            Circle()
                .fill(rowStyle.accentColor)
                .frame(width: 12, height: 12)

            VStack(alignment: .leading, spacing: 2) {
                Text(preset.displayLabel.isEmpty ? String(localized: "setup.preset.untitled") : preset.displayLabel)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                Text(preset.formattedDuration)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if deletable {
                Button(role: .destructive) {
                    settingsStore.deleteCustomPreset(id: preset.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("setup.delete_preset"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle())
        .onTapGesture {
            applyPreset(preset)
        }
    }

    private var startButtonBar: some View {
        VStack(spacing: 0) {
            Divider()
            Button {
                timerStore.start(duration: TimeInterval(selectedTotalSeconds), label: label)
            } label: {
                Text("setup.start")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canStart)
            .accessibilityIdentifier("setup.start.button")
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(.ultraThinMaterial)
    }

    private func applyPreset(_ preset: TimerPreset) {
        let comps = TimerMath.components(from: TimeInterval(preset.durationSeconds))
        hours = comps.hours
        minutes = comps.minutes
        seconds = comps.seconds
        label = preset.displayLabel
    }

    private func saveCurrentAsPreset() {
        guard canStart else { return }
        if !settingsStore.canAddCustomPreset(isProUnlocked: storeKitManager.isProUnlocked) {
            onOpenPaywall()
            return
        }
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let preset = TimerPreset(
            label: trimmed.isEmpty ? TimerMath.format(TimeInterval(selectedTotalSeconds)) : trimmed,
            durationSeconds: selectedTotalSeconds,
            styleID: activeStyle.rawValue,
            soundID: settingsStore.resolvedSound(isProUnlocked: storeKitManager.isProUnlocked).rawValue,
            isBuiltIn: false
        )
        settingsStore.addCustomPreset(preset, isProUnlocked: storeKitManager.isProUnlocked)
    }
}
