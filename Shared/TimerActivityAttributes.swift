import Foundation
import ActivityKit
#if canImport(AlarmKit)
import AlarmKit
#endif

public struct TimerActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var endDate: Date
        public var totalDuration: TimeInterval
        public var isPaused: Bool
        public var remainingWhenPaused: TimeInterval
        public var label: String
        public var styleID: String
        public var showNumeric: Bool

        public init(
            endDate: Date,
            totalDuration: TimeInterval,
            isPaused: Bool,
            remainingWhenPaused: TimeInterval,
            label: String,
            styleID: String,
            showNumeric: Bool
        ) {
            self.endDate = endDate
            self.totalDuration = totalDuration
            self.isPaused = isPaused
            self.remainingWhenPaused = remainingWhenPaused
            self.label = label
            self.styleID = styleID
            self.showNumeric = showNumeric
        }
    }

    public init() {}
}

#if canImport(AlarmKit)
@available(iOS 26, *)
public struct VisualTimerAlarmMetadata: AlarmMetadata, Sendable {
    public init() {}
}
#endif
