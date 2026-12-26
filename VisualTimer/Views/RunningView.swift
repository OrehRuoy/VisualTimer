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

                VStack(spacing: 16) {
                    if !timerStore.activeLabel.isEmpty {
                        Text(timerStore.activeLabel)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(PrecisionTheme.primaryInk)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.horizontal, 24)
                    }

                    alertStatusBanner

                    Spacer(minLength: 4)

                    VisualDiscView(progress: progress, style: activeStyle, showNumerals: true)
                        .frame(maxWidth: 336, maxHeight: 336)
                        .padding(.horizontal, 20)
                        .accessibilityLabel(Text(TimerMath.format(remaining)))

                    if timerStore.phase == .finished {
                        Text("running.times_up")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(activeStyle.accentColor)
                            .accessibilityIdentifier("running.times_up.text")
                    } else if settingsStore.showNumeric {
                        VStack(spacing: 4) {
                            Text(TimerMath.format(remaining))
                                .font(.system(size: 56, weight: .medium, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(PrecisionTheme.primaryInk)
                                .contentTransition(.numericText())
                                .accessibilityIdentifier("running.countdown.text")

                            Text(String(format: String(localized: "running.of_total_format"), TimerMath.format(timerStore.totalDuration)))
                                .font(.subheadline.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(PrecisionTheme.mutedInk)
                                .accessibilityIdentifier("running.of_total.text")
                        }
                    } else {
                        Text("running.numeric_hidden")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(PrecisionTheme.mutedInk)
                    }

                    Spacer(minLength: 4)

                    controlsBar
                }
                .padding(.vertical, 16)
            }
            .background(PrecisionTheme.background.ignoresSafeArea())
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
                        .foregroundStyle(PrecisionTheme.mutedInk)
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .precisionCard(cornerRadius: 12)
                .padding(.horizontal, 20)
                .accessibilityIdentifier("running.alert_banner")
            }

            if timerStore.liveActivityCappedOverEightHours {
                HStack(spacing: 8) {
                    Image(systemName: "clock.badge.exclamationmark")
                        .foregroundStyle(activeStyle.accentColor)
                    Text("running.live_activity_cap_notice")
                        .font(.caption)
                        .foregroundStyle(PrecisionTheme.mutedInk)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .precisionCard(cornerRadius: 12)
                .padding(.horizontal, 20)
            }
        }
    }

    @ViewBuilder
    private var controlsBar: some View {
        if timerStore.phase == .finished {
            VStack(spacing: 12) {
                Button {
                    timerStore.reset()
                } label: {
                    Label("running.restart", systemImage: "arrow.counterclockwise")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            activeStyle.accentColor,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("running.restart.button")

                Button {
                    timerStore.stop()
                } label: {
                    Text("alert.done")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(PrecisionTheme.primaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            PrecisionTheme.secondaryButtonFill,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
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
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(activeStyle.accentColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(
                                PrecisionTheme.secondaryButtonFill,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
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
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            activeStyle.accentColor,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .shadow(color: activeStyle.accentColor.opacity(0.22), radius: 8, x: 0, y: 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("running.pause_resume.button")
                }

                Text("running.hold_to_stop")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PrecisionTheme.holdStopForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        PrecisionTheme.holdStopBackground,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(PrecisionTheme.holdStopBorder, lineWidth: 1)
                    )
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
