import Foundation
import ActivityKit

@MainActor
public final class LiveActivityController {
    private var currentActivity: Activity<TimerActivityAttributes>?

    public init() {}

    @discardableResult
    public func start(
        endDate: Date,
        totalDuration: TimeInterval,
        label: String,
        styleID: String,
        showNumeric: Bool
    ) async -> Bool {
        await end()

        guard TimerMath.supportsLiveActivity(duration: totalDuration),
              ActivityAuthorizationInfo().areActivitiesEnabled else {
            return false
        }

        let attributes = TimerActivityAttributes()
        let state = TimerActivityAttributes.ContentState(
            endDate: endDate,
            totalDuration: totalDuration,
            isPaused: false,
            remainingWhenPaused: totalDuration,
            label: label,
            styleID: styleID,
            showNumeric: showNumeric
        )

        do {
            let content = ActivityContent(state: state, staleDate: endDate)
            currentActivity = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            return true
        } catch {
            currentActivity = nil
            return false
        }
    }

    public func update(
        endDate: Date,
        totalDuration: TimeInterval,
        isPaused: Bool,
        remainingWhenPaused: TimeInterval,
        label: String,
        styleID: String,
        showNumeric: Bool
    ) async {
        guard let activity = currentActivity else { return }
        let state = TimerActivityAttributes.ContentState(
            endDate: endDate,
            totalDuration: totalDuration,
            isPaused: isPaused,
            remainingWhenPaused: remainingWhenPaused,
            label: label,
            styleID: styleID,
            showNumeric: showNumeric
        )
        let staleDate: Date? = isPaused ? nil : endDate
        let content = ActivityContent(state: state, staleDate: staleDate)
        await activity.update(content)
    }

    public func end() async {
        guard let activity = currentActivity else { return }
        let finalState = TimerActivityAttributes.ContentState(
            endDate: Date(),
            totalDuration: activity.content.state.totalDuration,
            isPaused: true,
            remainingWhenPaused: 0,
            label: activity.content.state.label,
            styleID: activity.content.state.styleID,
            showNumeric: activity.content.state.showNumeric
        )
        await activity.end(ActivityContent(state: finalState, staleDate: nil), dismissalPolicy: .immediate)
        currentActivity = nil
    }
}
