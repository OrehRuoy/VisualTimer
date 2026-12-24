import Foundation

public enum TimerMath {
    public static let minDuration: TimeInterval = 1
    public static let maxDuration: TimeInterval = 24 * 3600
    public static let maxLiveActivityDuration: TimeInterval = 8 * 3600

    public static func clampDuration(_ seconds: TimeInterval) -> TimeInterval {
        guard seconds.isFinite else { return minDuration }
        return min(max(seconds.rounded(.towardZero), minDuration), maxDuration)
    }

    public static func duration(hours: Int, minutes: Int, seconds: Int) -> TimeInterval {
        let h = max(0, hours)
        let m = max(0, minutes)
        let s = max(0, seconds)
        let total = TimeInterval(h * 3600 + m * 60 + s)
        return clampDuration(total)
    }

    public static func components(from seconds: TimeInterval) -> (hours: Int, minutes: Int, seconds: Int) {
        let clamped = Int(max(0, seconds.isFinite ? seconds : 0).rounded(.towardZero))
        let h = clamped / 3600
        let m = (clamped % 3600) / 60
        let s = clamped % 60
        return (h, m, s)
    }

    public static func format(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "00:00" }
        let displaySeconds = max(0, Int(ceil(seconds)))
        let h = displaySeconds / 3600
        let m = (displaySeconds % 3600) / 60
        let s = displaySeconds % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    public static func progress(remaining: TimeInterval, total: TimeInterval) -> Double {
        guard remaining.isFinite, total.isFinite, total > 0 else { return 0 }
        return min(max(remaining / total, 0), 1)
    }

    public static func remainingTime(endDate: Date, now: Date = Date()) -> TimeInterval {
        max(0, endDate.timeIntervalSince(now))
    }

    public static func supportsLiveActivity(duration: TimeInterval) -> Bool {
        guard duration.isFinite else { return false }
        return duration >= minDuration && duration <= maxLiveActivityDuration
    }
}
