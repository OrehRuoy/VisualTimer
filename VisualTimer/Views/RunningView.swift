import SwiftUI

struct RunningView: View {
    @ObservedObject var timerStore: TimerStore
    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var storeKitManager: StoreKitManager
    let onOpenSettings: () -> Void

    private var activeStyle: TimerStyle {
        settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
    }

    var body: some View {
        NavigationStack {
            TimelineView(.animation(minimumInterval: 0.05, paused: timerStore.phase != .running)) { context in
                let remaining = timerStore.currentRemaining(at: context.date)
                let progress = TimerMath.progress(remaining: remaining, total: timerStore.totalDuration)

                VStack(spacing: 20) {
                    if !timerStore.activeLabel.isEmpty {
                        Text(timerStore.activeLabel)
                            .font(.title3.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.horizontal, 24)
                    }

                    alertStatusBanner

                    Spacer(minLength: 4)

                    VisualDiscView(progress: progress, style: activeStyle)
                        .frame(maxWidth: 340, maxHeight: 340)
                        .padding(.horizontal, 20)
                        .accessibilityLabel(Text(TimerMath.format(remaining)))

                    if timerStore.phase == .finished {
                        Text("running.times_up")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(activeStyle.accentColor)
                            .accessibilityIdentifier("running.times_up.text")
                    } else if settingsStore.showNumeric {
                        Text(TimerMath.format(remaining))
                            .font(.system(size: 48, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .accessibilityIdentifier("running.countdown.text")
                    } else {
                        Text("running.numeric_hidden")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 4)

                    controlsBar
                }
                .padding(.vertical, 16)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        timerStore.toggleNumericDisplay()
                    } label: {
                        Image(systemName: settingsStore.showNumeric ? "eye" : "eye.slash")
                            .accessibilityLabel(Text(LocalizedStringKey(settingsStore.showNumeric ? "running.hide_numbers" : "running.show_numbers")))
                    }
                    .accessibilityIdentifier("running.toggle_numeric.button")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenSettings) {
                        Image(systemName: "slider.horizontal.3")
                            .accessibilityLabel(Text("settings.title"))
                    }
                    .accessibilityIdentifier("running.settings.button")
                }
            }
        }
    }

    @ViewBuilder
    private var alertStatusBanner: some View {
        VStack(spacing: 6) {
            if timerStore.activeAlertMode == .localNotification || timerStore.activeAlertMode == .silentOnly {
                HStack(spacing: 8) {
                    Image(systemName: "bell.badge")
                        .foregroundStyle(.orange)
                    Text(LocalizedStringKey(timerStore.activeAlertMode == .localNotification ? "running.fallback_silent_notice" : "running.no_permission_notice"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 16)
                .accessibilityIdentifier("running.alert_banner")
            }

            if timerStore.liveActivityCappedOverEightHours {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                    Text("running.live_activity_cap_notice")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal, 16)
            }
        }
    }

    @ViewBuilder
    private var controlsBar: some View {
        if timerStore.phase == .finished {
            HStack(spacing: 12) {
                Button {
                    timerStore.reset()
                } label: {
                    Label("running.restart", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("running.restart.button")

                Button {
                    timerStore.stop()
                } label: {
                    Label("alert.done", systemImage: "checkmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("running.done.button")
            }
            .padding(.horizontal, 20)
        } else {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Button {
                        timerStore.reset()
                    } label: {
                        Label("running.reset", systemImage: "arrow.counterclockwise")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("running.reset.button")

                    Button {
                        if timerStore.phase == .running {
                            timerStore.pause()
                        } else {
                            timerStore.resume()
                        }
                    } label: {
                        Label(
                            LocalizedStringKey(timerStore.phase == .running ? "running.pause" : "running.resume"),
                            systemImage: timerStore.phase == .running ? "pause.fill" : "play.fill"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("running.pause_resume.button")
                }

                Text("running.hold_to_stop")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    .onLongPressGesture(minimumDuration: 0.6) {
                        timerStore.stop()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("running.stop"))
                    .accessibilityIdentifier("running.hold_to_stop.button")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction {
                        timerStore.stop()
                    }
            }
            .padding(.horizontal, 20)
        }
    }
}
