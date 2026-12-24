import UIKit
import ActivityKit
import WidgetKit
import SwiftUI

struct VisualTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            lockScreenView(state: context.state)
                .activityBackgroundTint(Color(uiColor: .secondarySystemBackground))
                .activitySystemActionForegroundColor(style(for: context.state).accentColor)
        } dynamicIsland: { context in
            let currentStyle = style(for: context.state)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(currentStyle.accentColor)
                            .frame(width: 10, height: 10)
                        Text(displayLabel(for: context.state))
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdownText(for: context.state)
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(currentStyle.accentColor)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    progressBar(for: context.state, style: currentStyle)
                }
            } compactLeading: {
                Image(systemName: context.state.isPaused ? "pause.circle.fill" : "timer")
                    .foregroundStyle(currentStyle.accentColor)
            } compactTrailing: {
                countdownText(for: context.state)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(currentStyle.accentColor)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(currentStyle.accentColor)
            }
        }
    }

    private func lockScreenView(state: TimerActivityAttributes.ContentState) -> some View {
        let currentStyle = style(for: state)
        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(currentStyle.trackColor, lineWidth: 6)
                if state.isPaused {
                    Circle()
                        .trim(from: 0, to: TimerMath.progress(remaining: state.remainingWhenPaused, total: state.totalDuration))
                        .stroke(currentStyle.accentColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                } else {
                    let startDate = state.endDate.addingTimeInterval(-max(1, state.totalDuration))
                    ProgressView(
                        timerInterval: startDate...state.endDate,
                        countsDown: true,
                        label: { EmptyView() },
                        currentValueLabel: { EmptyView() }
                    )
                    .progressViewStyle(.circular)
                    .tint(currentStyle.accentColor)
                }
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(displayLabel(for: state))
                    .font(.headline)
                    .lineLimit(1)
                if state.isPaused {
                    Text("widget.paused")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if state.showNumeric {
                countdownText(for: state)
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(currentStyle.accentColor)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private func countdownText(for state: TimerActivityAttributes.ContentState) -> some View {
        if state.isPaused {
            Text(TimerMath.format(state.remainingWhenPaused))
        } else {
            Text(timerInterval: Date()...max(Date(), state.endDate), countsDown: true)
        }
    }

    @ViewBuilder
    private func progressBar(for state: TimerActivityAttributes.ContentState, style: TimerStyle) -> some View {
        if state.isPaused {
            ProgressView(value: TimerMath.progress(remaining: state.remainingWhenPaused, total: state.totalDuration))
                .tint(style.accentColor)
        } else {
            let startDate = state.endDate.addingTimeInterval(-max(1, state.totalDuration))
            ProgressView(
                timerInterval: startDate...state.endDate,
                countsDown: true,
                label: { EmptyView() },
                currentValueLabel: { EmptyView() }
            )
            .tint(style.accentColor)
        }
    }

    private func style(for state: TimerActivityAttributes.ContentState) -> TimerStyle {
        TimerStyle(rawValue: state.styleID) ?? .coral
    }

    private func displayLabel(for state: TimerActivityAttributes.ContentState) -> String {
        let trimmed = state.label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "app.name") : trimmed
    }
}
