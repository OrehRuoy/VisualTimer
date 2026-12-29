import Foundation
import Combine
import AVFoundation
import UIKit

@MainActor
public final class TimerStore: ObservableObject {
    public enum Phase: Equatable, Sendable {
        case idle
        case running
        case paused
        case finished
    }

    @Published public private(set) var phase: Phase = .idle
    @Published public private(set) var totalDuration: TimeInterval = 5 * 60
    @Published public private(set) var endDate: Date = Date()
    @Published public private(set) var remainingWhenPaused: TimeInterval = 5 * 60
    @Published public private(set) var activeLabel: String = ""
    @Published public private(set) var activeAlertMode: ActiveAlertMode = .none
    @Published public private(set) var liveActivityCappedOverEightHours: Bool = false

    public let settingsStore: SettingsStore
    public let storeKitManager: StoreKitManager
    public let alertScheduler: AlertScheduler
    private let liveActivityController: LiveActivityController
    private let reviewPrompter: ReviewPrompter?

    private var completionTask: Task<Void, Never>?
    private var audioPlayer: AVAudioPlayer?

    public init(
        settingsStore: SettingsStore,
        storeKitManager: StoreKitManager,
        alertScheduler: AlertScheduler,
        liveActivityController: LiveActivityController? = nil,
        reviewPrompter: ReviewPrompter? = nil
    ) {
        self.settingsStore = settingsStore
        self.storeKitManager = storeKitManager
        self.alertScheduler = alertScheduler
        self.liveActivityController = liveActivityController ?? LiveActivityController()
        self.reviewPrompter = reviewPrompter
    }

    func beginReviewSessionOnLaunch() {
        reviewPrompter?.recordLaunch()
    }

    func reviewSessionDidEnterBackground() {
        reviewPrompter?.didEnterBackground()
    }

    func retryPendingReview() {
        reviewPrompter?.attemptPendingReview()
    }

    public var isSessionActive: Bool {
        phase != .idle
    }

    public func currentRemaining(at date: Date = Date()) -> TimeInterval {
        switch phase {
        case .idle:
            return totalDuration
        case .running:
            return TimerMath.remainingTime(endDate: endDate, now: date)
        case .paused:
            return max(0, remainingWhenPaused)
        case .finished:
            return 0
        }
    }

    public func start(duration: TimeInterval, label: String) {
        reviewPrompter?.cancelPendingReview()
        let clamped = TimerMath.clampDuration(duration)
        let now = Date()
        let targetEnd = now.addingTimeInterval(clamped)

        totalDuration = clamped
        endDate = targetEnd
        remainingWhenPaused = clamped
        activeLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        liveActivityCappedOverEightHours = !TimerMath.supportsLiveActivity(duration: clamped)
        phase = .running

        scheduleCompletionWatcher(for: clamped)

        let style = settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
        let sound = settingsStore.resolvedSound(isProUnlocked: storeKitManager.isProUnlocked)
        let soundEnabled = settingsStore.soundEnabled
        let showNumeric = settingsStore.showNumeric
        let currentLabel = activeLabel

        Task {
            activeAlertMode = await alertScheduler.scheduleCountdown(
                duration: clamped,
                label: currentLabel,
                style: style,
                sound: sound,
                soundEnabled: soundEnabled
            )
            _ = await liveActivityController.start(
                endDate: targetEnd,
                totalDuration: clamped,
                label: currentLabel,
                styleID: style.rawValue,
                showNumeric: showNumeric
            )
        }
    }

    public func pause() {
        guard phase == .running else { return }
        let remaining = TimerMath.remainingTime(endDate: endDate)
        guard remaining > 0 else {
            finishTimer(playInAppAlert: true)
            return
        }

        completionTask?.cancel()
        remainingWhenPaused = remaining
        phase = .paused

        let style = settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
        let showNumeric = settingsStore.showNumeric
        let currentLabel = activeLabel
        let total = totalDuration

        Task {
            await alertScheduler.pauseCountdown()
            await liveActivityController.update(
                endDate: Date().addingTimeInterval(remaining),
                totalDuration: total,
                isPaused: true,
                remainingWhenPaused: remaining,
                label: currentLabel,
                styleID: style.rawValue,
                showNumeric: showNumeric
            )
        }
    }

    public func resume() {
        guard phase == .paused else { return }
        let remaining = max(1, remainingWhenPaused)
        let newEnd = Date().addingTimeInterval(remaining)

        endDate = newEnd
        phase = .running
        scheduleCompletionWatcher(for: remaining)

        let style = settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
        let sound = settingsStore.resolvedSound(isProUnlocked: storeKitManager.isProUnlocked)
        let soundEnabled = settingsStore.soundEnabled
        let showNumeric = settingsStore.showNumeric
        let currentLabel = activeLabel
        let total = totalDuration

        Task {
            activeAlertMode = await alertScheduler.resumeCountdown(
                remainingDuration: remaining,
                label: currentLabel,
                style: style,
                sound: sound,
                soundEnabled: soundEnabled
            )
            await liveActivityController.update(
                endDate: newEnd,
                totalDuration: total,
                isPaused: false,
                remainingWhenPaused: remaining,
                label: currentLabel,
                styleID: style.rawValue,
                showNumeric: showNumeric
            )
        }
    }

    public func reset() {
        stopAudio()
        start(duration: totalDuration, label: activeLabel)
    }

    public func stop() {
        reviewPrompter?.cancelPendingReview()
        completionTask?.cancel()
        stopAudio()
        phase = .idle
        activeAlertMode = .none
        liveActivityCappedOverEightHours = false

        Task {
            await alertScheduler.stopRingingAlarm()
            await alertScheduler.cancelAll()
            await liveActivityController.end()
        }
    }

    public func toggleNumericDisplay() {
        settingsStore.showNumeric.toggle()
        guard phase == .running || phase == .paused else { return }

        let style = settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
        let showNumeric = settingsStore.showNumeric
        let currentLabel = activeLabel
        let isPaused = (phase == .paused)
        let remaining = currentRemaining()
        let end = endDate
        let total = totalDuration

        Task {
            await liveActivityController.update(
                endDate: end,
                totalDuration: total,
                isPaused: isPaused,
                remainingWhenPaused: remaining,
                label: currentLabel,
                styleID: style.rawValue,
                showNumeric: showNumeric
            )
        }
    }

    public func handleSceneDidBecomeActive() {
        Task {
            await alertScheduler.refreshAuthorizationStatuses()
        }
        reviewPrompter?.beginForegroundSessionIfNeeded()
        if phase == .running {
            let remaining = TimerMath.remainingTime(endDate: endDate)
            if remaining <= 0 {
                finishTimer(playInAppAlert: false)
            } else {
                scheduleCompletionWatcher(for: remaining)
            }
        }
        if phase == .finished {
            reviewPrompter?.attemptPendingReview()
        }
    }


    #if DEBUG
    public func configureForScreenshot(totalDuration: TimeInterval, elapsed: TimeInterval, label: String) {
        completionTask?.cancel()
        let clampedTotal = TimerMath.clampDuration(totalDuration)
        let remaining = max(1, clampedTotal - max(0, elapsed))
        self.totalDuration = clampedTotal
        self.endDate = Date().addingTimeInterval(remaining)
        self.remainingWhenPaused = remaining
        self.activeLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        self.activeAlertMode = .alarmKit
        self.liveActivityCappedOverEightHours = false
        self.phase = .running
    }
    #endif

    public func previewSound(_ sound: AlarmSoundOption) {
        playSoundFile(sound)
    }

    private func scheduleCompletionWatcher(for duration: TimeInterval) {
        completionTask?.cancel()
        let nanoseconds = UInt64(max(0.05, duration) * 1_000_000_000)
        completionTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled, let self else { return }
            if self.phase == .running && TimerMath.remainingTime(endDate: self.endDate) <= 0.1 {
                self.finishTimer(playInAppAlert: true)
            }
        }
    }

    private func finishTimer(playInAppAlert: Bool) {
        let wasRunning = phase == .running
        completionTask?.cancel()
        phase = .finished
        remainingWhenPaused = 0

        if playInAppAlert {
            if settingsStore.soundEnabled {
                let sound = settingsStore.resolvedSound(isProUnlocked: storeKitManager.isProUnlocked)
                playSoundFile(sound)
            }
            if settingsStore.hapticsEnabled {
                let generator = UINotificationFeedbackGenerator()
                generator.prepare()
                generator.notificationOccurred(.success)
            }
        }

        Task {
            await liveActivityController.end()
        }

        if wasRunning {
            reviewPrompter?.timerDidFinish(isFinished: { [weak self] in
                self?.phase == .finished
            })
        }
    }

    private func playSoundFile(_ sound: AlarmSoundOption) {
        guard let url = Bundle.main.url(forResource: sound.resourceName, withExtension: sound.fileExtension) else {
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
        } catch {
            audioPlayer = nil
        }
    }

    private func stopAudio() {
        audioPlayer?.stop()
        audioPlayer = nil
    }
}
