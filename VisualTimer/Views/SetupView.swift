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
                VStack(spacing: 14) {
                    VisualDiscView(progress: canStart ? 0.72 : 0.0, style: activeStyle, showNumerals: false)
                        .frame(maxWidth: 168, maxHeight: 168)
                        .padding(.top, 2)
                        .accessibilityHidden(true)

                    durationPickerCard

                    labelAndSaveCard

                    presetsSection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 96)
            }
            .background(PrecisionTheme.background.ignoresSafeArea())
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
        VStack(alignment: .leading, spacing: 6) {
            Text("setup.duration.title")
                .precisionSectionLabel()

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
            .frame(height: 124)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .precisionCard(cornerRadius: 16)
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
                        .font(.system(.title3, design: .rounded))
                        .monospacedDigit()
                        .tag(value)
                }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
            .accessibilityIdentifier(identifier)

            Text(unitKey)
                .font(.caption.weight(.semibold))
                .foregroundStyle(PrecisionTheme.mutedInk)
        }
        .frame(maxWidth: .infinity)
    }

    private var labelAndSaveCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("setup.label.title")
                    .precisionSectionLabel()
                Spacer()
                Text("setup.label.optional")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(PrecisionTheme.mutedInk)
            }

            HStack(spacing: 10) {
                TextField(String(localized: "setup.label.short_placeholder"), text: $label)
                    .textFieldStyle(.plain)
                    .submitLabel(.done)
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .frame(maxWidth: .infinity)
                    .background(
                        PrecisionTheme.fieldBackground,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(PrecisionTheme.fieldBorder, lineWidth: 1)
                    )
                    .accessibilityIdentifier("setup.label.field")

                Button {
                    saveCurrentAsPreset()
                } label: {
                    Label(
                        "setup.save_preset",
                        systemImage: settingsStore.canAddCustomPreset(isProUnlocked: storeKitManager.isProUnlocked) ? "bookmark.fill" : "lock.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(
                        activeStyle.accentColor.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .foregroundStyle(activeStyle.accentColor)
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: true, vertical: false)
                .disabled(!canStart)
                .opacity(canStart ? 1.0 : 0.45)
                .accessibilityIdentifier("setup.save_preset.button")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .precisionCard(cornerRadius: 16)
    }

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("setup.presets.title")
                    .precisionSectionLabel()
                Spacer()
                if !storeKitManager.isProUnlocked {
                    Text(String(format: String(localized: "setup.presets.free_count_format"), settingsStore.customPresets.count, SettingsStore.freeCustomPresetLimit))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(PrecisionTheme.mutedInk)
                        .accessibilityIdentifier("setup.presets.free_count")
                }
            }
            .padding(.horizontal, 4)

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
                    .font(.body.weight(.semibold))
                    .foregroundStyle(PrecisionTheme.primaryInk)
                Text(preset.formattedDuration)
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(PrecisionTheme.mutedInk)
            }

            Spacer()

            if deletable {
                Button(role: .destructive) {
                    settingsStore.deleteCustomPreset(id: preset.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.subheadline)
                        .foregroundStyle(PrecisionTheme.mutedInk)
                        .padding(6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("setup.delete_preset"))
            } else {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PrecisionTheme.mutedInk.opacity(0.6))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .precisionCard(cornerRadius: 14)
        .contentShape(Rectangle())
        .onTapGesture {
            applyPreset(preset)
        }
    }

    private var startButtonBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(PrecisionTheme.hairline)
                .frame(height: 1)

            Button {
                timerStore.start(duration: TimeInterval(selectedTotalSeconds), label: label)
            } label: {
                Text("setup.start")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(
                        activeStyle.accentColor,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .shadow(color: activeStyle.accentColor.opacity(0.24), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .disabled(!canStart)
            .opacity(canStart ? 1.0 : 0.45)
            .accessibilityIdentifier("setup.start.button")
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(PrecisionTheme.background)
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
