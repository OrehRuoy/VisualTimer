import Foundation
import StoreKit
import UIKit

/// Persisted eligibility rules for the native App Store review prompt.
public final class ReviewPromptEligibility {
    public static let requiredCompletions = 3
    public static let cooldown: TimeInterval = 120 * 24 * 60 * 60

    private enum Keys {
        static let sessions = "visualtimer.review.sessionCount"
        static let completions = "visualtimer.review.completedTimers"
        static let lastRequest = "visualtimer.review.lastRequestDate"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var sessionCount: Int {
        defaults.integer(forKey: Keys.sessions)
    }

    public var completedTimers: Int {
        defaults.integer(forKey: Keys.completions)
    }

    public func recordSession() {
        defaults.set(sessionCount + 1, forKey: Keys.sessions)
    }

    public func recordCompletion(now: Date = Date()) {
        // Completions during the cooldown do not count toward the next request.
        guard cooldownElapsed(now: now) else { return }
        defaults.set(completedTimers + 1, forKey: Keys.completions)
    }

    public func isEligible(isTimerFinished: Bool, now: Date = Date()) -> Bool {
        isTimerFinished
            && sessionCount >= 2
            && completedTimers >= Self.requiredCompletions
            && cooldownElapsed(now: now)
    }

    @discardableResult
    public func requestReviewIfEligible(
        isTimerFinished: Bool,
        now: Date = Date(),
        request: () -> Bool
    ) -> Bool {
        guard isEligible(isTimerFinished: isTimerFinished, now: now) else { return false }
        guard request() else { return false }
        defaults.set(now, forKey: Keys.lastRequest)
        defaults.set(0, forKey: Keys.completions)
        return true
    }

    public func reset() {
        for key in [Keys.sessions, Keys.completions, Keys.lastRequest] {
            defaults.removeObject(forKey: key)
        }
    }

    private func cooldownElapsed(now: Date) -> Bool {
        guard let last = defaults.object(forKey: Keys.lastRequest) as? Date else {
            return true
        }
        return now.timeIntervalSince(last) >= Self.cooldown
    }
}

/// Connects timer completion and the app lifecycle to the native system review prompt.
@MainActor
public final class ReviewPrompter {
    public let eligibility: ReviewPromptEligibility

    private var backgrounded = false
    private var pendingReview = false
    private var pendingTask: Task<Void, Never>?
    private var finishedCheck: (() -> Bool)?
    private let presentReview: @MainActor () -> Bool

    public init(
        eligibility: ReviewPromptEligibility,
        presentReview: (@MainActor () -> Bool)? = nil
    ) {
        self.eligibility = eligibility
        self.presentReview = presentReview ?? {
            ReviewPrompter.presentNativeReview()
        }
    }

    func recordLaunch() {
        eligibility.recordSession()
    }

    func timerDidFinish(isFinished: @escaping () -> Bool) {
        eligibility.recordCompletion()
        cancelPendingReview()
        // A timer finishing in the background is evaluated when the user returns,
        // because returning to the app starts a new session.
        let shouldEvaluateLater = backgrounded && isFinished()
        guard shouldEvaluateLater || eligibility.isEligible(isTimerFinished: isFinished()) else {
            return
        }
        pendingReview = true
        finishedCheck = isFinished
        attemptPendingReview()
    }

    func cancelPendingReview() {
        pendingTask?.cancel()
        pendingTask = nil
        pendingReview = false
        finishedCheck = nil
    }

    func didEnterBackground() {
        backgrounded = true
        pendingTask?.cancel()
        pendingTask = nil
    }

    func beginForegroundSessionIfNeeded() {
        guard backgrounded else { return }
        backgrounded = false
        eligibility.recordSession()
    }

    func attemptPendingReview() {
        guard pendingReview, !backgrounded else { return }
        pendingTask?.cancel()
        pendingTask = Task { [weak self] in
            // Let the finished state render before presenting the system prompt.
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled, let self, self.pendingReview, !self.backgrounded else {
                return
            }
            guard self.finishedCheck?() == true else {
                self.cancelPendingReview()
                return
            }
            let requested = self.eligibility.requestReviewIfEligible(isTimerFinished: true) {
                self.presentReview()
            }
            if requested {
                self.pendingReview = false
                self.finishedCheck = nil
            }
        }
    }

    private static func presentNativeReview() -> Bool {
        guard UIApplication.shared.applicationState == .active else { return false }
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
        guard let scene = scenes.first(where: { scene in
            scene.windows.contains(where: { $0.isKeyWindow })
        }) ?? scenes.first else {
            return false
        }

        // Avoid covering Settings, purchases, or another presented sheet.
        guard let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first,
              let root = window.rootViewController,
              root.presentedViewController == nil else {
            return false
        }

        AppStore.requestReview(in: scene)
        return true
    }
}
