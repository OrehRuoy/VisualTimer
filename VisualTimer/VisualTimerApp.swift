import SwiftUI

@main
struct VisualTimerApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var settingsStore: SettingsStore
    @StateObject private var storeKitManager: StoreKitManager
    @StateObject private var alertScheduler: AlertScheduler
    @StateObject private var timerStore: TimerStore

    @State private var showingSettings = false
    @State private var showingPaywall = false
    #if DEBUG
    private let screenshotPaywallMode: Bool
    private let screenshotHighlightsMode: Bool
    #endif

    init() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--reset-state") {
            let defaults = UserDefaults.standard
            for key in [
                "visualtimer.selectedStyleID",
                "visualtimer.selectedSoundID",
                "visualtimer.soundEnabled",
                "visualtimer.hapticsEnabled",
                "visualtimer.showNumeric",
                "visualtimer.customPresets"
            ] {
                defaults.removeObject(forKey: key)
            }
            ReviewPromptEligibility().reset()
        }
        #endif

        let settings = SettingsStore()
        let storeKit = StoreKitManager()
        let alerts = AlertScheduler()
        var reviewPrompter: ReviewPrompter? = ReviewPrompter(eligibility: ReviewPromptEligibility())
        #if DEBUG
        if args.contains("--disable-review-prompts") || args.contains("--screenshot-screen") {
            reviewPrompter = nil
        }
        #endif
        let timer = TimerStore(
            settingsStore: settings,
            storeKitManager: storeKit,
            alertScheduler: alerts,
            reviewPrompter: reviewPrompter
        )
        timer.beginReviewSessionOnLaunch()

        var openSettingsOnLaunch = false
        #if DEBUG
        var openPaywallOnLaunch = false
        var openHighlightsOnLaunch = false
        if let screenIdx = args.firstIndex(of: "--screenshot-screen"),
           args.indices.contains(screenIdx + 1) {
            let screen = args[screenIdx + 1].lowercased()
            if let styleIdx = args.firstIndex(of: "--screenshot-style"),
               args.indices.contains(styleIdx + 1) {
                settings.selectedStyleID = args[styleIdx + 1]
            }
            if screen == "running" {
                let totalSeconds: TimeInterval = {
                    if let idx = args.firstIndex(of: "--screenshot-seconds"),
                       args.indices.contains(idx + 1),
                       let parsed = Double(args[idx + 1]) {
                        return parsed
                    }
                    return 25 * 60
                }()
                let elapsedSeconds: TimeInterval = {
                    if let idx = args.firstIndex(of: "--screenshot-elapsed"),
                       args.indices.contains(idx + 1),
                       let parsed = Double(args[idx + 1]) {
                        return parsed
                    }
                    return 7.5 * 60
                }()
                let presetIndex: Int = {
                    if let idx = args.firstIndex(of: "--screenshot-preset-index"),
                       args.indices.contains(idx + 1),
                       let parsed = Int(args[idx + 1]),
                       TimerPreset.starterPresets.indices.contains(parsed) {
                        return parsed
                    }
                    return 2
                }()
                let label = TimerPreset.starterPresets[presetIndex].displayLabel
                timer.configureForScreenshot(
                    totalDuration: totalSeconds,
                    elapsed: elapsedSeconds,
                    label: label
                )
            } else if screen == "settings" {
                openSettingsOnLaunch = true
            } else if screen == "paywall" {
                openPaywallOnLaunch = true
            } else if screen == "highlights" {
                openHighlightsOnLaunch = true
            }
        }
        self.screenshotPaywallMode = openPaywallOnLaunch
        self.screenshotHighlightsMode = openHighlightsOnLaunch
        #endif

        _settingsStore = StateObject(wrappedValue: settings)
        _storeKitManager = StateObject(wrappedValue: storeKit)
        _alertScheduler = StateObject(wrappedValue: alerts)
        _timerStore = StateObject(wrappedValue: timer)
        _showingSettings = State(initialValue: openSettingsOnLaunch)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if screenshotHighlightsMode {
                    HighlightsScreenshotView(
                        settingsStore: settingsStore,
                        storeKitManager: storeKitManager
                    )
                } else if screenshotPaywallMode {
                    PaywallScreenshotView(
                        settingsStore: settingsStore,
                        storeKitManager: storeKitManager
                    )
                } else if timerStore.isSessionActive {
                    RunningView(
                        timerStore: timerStore,
                        settingsStore: settingsStore,
                        storeKitManager: storeKitManager,
                        onOpenSettings: { showingSettings = true }
                    )
                } else {
                    SetupView(
                        timerStore: timerStore,
                        settingsStore: settingsStore,
                        storeKitManager: storeKitManager,
                        onOpenSettings: { showingSettings = true },
                        onOpenPaywall: { showingPaywall = true }
                    )
                }
                #else
                if timerStore.isSessionActive {
                    RunningView(
                        timerStore: timerStore,
                        settingsStore: settingsStore,
                        storeKitManager: storeKitManager,
                        onOpenSettings: { showingSettings = true }
                    )
                } else {
                    SetupView(
                        timerStore: timerStore,
                        settingsStore: settingsStore,
                        storeKitManager: storeKitManager,
                        onOpenSettings: { showingSettings = true },
                        onOpenPaywall: { showingPaywall = true }
                    )
                }
                #endif
            }
            .tint(settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked).accentColor)
            .sheet(isPresented: $showingSettings, onDismiss: {
                timerStore.retryPendingReview()
            }) {
                SettingsView(
                    settingsStore: settingsStore,
                    storeKitManager: storeKitManager,
                    alertScheduler: alertScheduler,
                    timerStore: timerStore
                )
            }
            .sheet(isPresented: $showingPaywall, onDismiss: {
                timerStore.retryPendingReview()
            }) {
                ProPaywallSheet(
                    settingsStore: settingsStore,
                    storeKitManager: storeKitManager
                )
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    timerStore.handleSceneDidBecomeActive()
                } else if newPhase == .background {
                    timerStore.reviewSessionDidEnterBackground()
                }
            }
        }
    }
}

#if DEBUG
private struct HighlightsScreenshotView: View {
    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var storeKitManager: StoreKitManager
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var activeStyle: TimerStyle {
        settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 18) {
                        VisualDiscView(progress: 0.70, style: activeStyle, showNumerals: false)
                            .frame(maxWidth: 148, maxHeight: 148)
                            .padding(.top, 8)
                            .accessibilityHidden(true)

                        VStack(spacing: 6) {
                            Text("highlights.title")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(PrecisionTheme.primaryInk)
                                .multilineTextAlignment(.center)
                            Text("highlights.subtitle")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(PrecisionTheme.mutedInk)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.horizontal, 8)

                        // Lock Screen / Live Activity preview card
                        HStack(spacing: 14) {
                            VisualDiscView(progress: 0.70, style: activeStyle, showTicks: false, showNumerals: false)
                                .frame(width: 54, height: 54)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("preset.starter.deep_work")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(.white)
                                Text(String(format: String(localized: "running.of_total_format"), "25:00"))
                                    .font(.caption.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(.white.opacity(0.72))
                            }

                            Spacer()

                            Text("17:30")
                                .font(.system(size: 30, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 16)
                        .background(
                            Color(red: 0.137, green: 0.129, blue: 0.118),
                            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                        )
                        .shadow(color: Color.black.opacity(0.14), radius: 10, x: 0, y: 4)

                        VStack(spacing: 10) {
                            highlightRow(
                                icon: "platter.filled.top.and.arrow.up.iphone",
                                titleKey: "highlights.live_activity.title",
                                bodyKey: "highlights.live_activity.body"
                            )
                            highlightRow(
                                icon: "bell.badge.fill",
                                titleKey: "highlights.silent_alerts.title",
                                bodyKey: "highlights.silent_alerts.body"
                            )
                            highlightRow(
                                icon: "lock.shield.fill",
                                titleKey: "highlights.private.title",
                                bodyKey: "highlights.private.body"
                            )
                        }
                    }
                    .frame(maxWidth: horizontalSizeClass == .regular ? 520 : .infinity)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity)
                    .frame(
                        minHeight: proxy.size.height,
                        alignment: horizontalSizeClass == .regular ? .center : .top
                    )
                }
            }
            .background(PrecisionTheme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: ""))
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("highlights.screen")
        }
    }

    private func highlightRow(icon: String, titleKey: LocalizedStringKey, bodyKey: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(activeStyle.accentColor.opacity(0.12))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(activeStyle.accentColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(titleKey)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(PrecisionTheme.primaryInk)
                Text(bodyKey)
                    .font(.footnote)
                    .foregroundStyle(PrecisionTheme.mutedInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .precisionCard(cornerRadius: 16)
    }
}

private struct PaywallScreenshotView: View {
    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var storeKitManager: StoreKitManager

    private var activeStyle: TimerStyle {
        settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked)
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    paywallContent
                        .frame(maxWidth: horizontalSizeClass == .regular ? 520 : .infinity)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 32)
                        .frame(maxWidth: .infinity)
                        .frame(
                            minHeight: proxy.size.height,
                            alignment: horizontalSizeClass == .regular ? .center : .top
                        )
                }
            }
            .background(PrecisionTheme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: ""))
            .navigationBarTitleDisplayMode(.inline)
            .task {
                if storeKitManager.proProduct == nil {
                    await storeKitManager.loadProducts()
                }
            }
        }
    }

    private var paywallContent: some View {
        VStack(spacing: 22) {
            VisualDiscView(progress: 0.72, style: activeStyle)
                .frame(maxWidth: 150, maxHeight: 150)
                .padding(.top, 12)

            VStack(spacing: 10) {
                Text("pro.section.title")
                    .font(.title.weight(.bold))
                Text("pro.headline")
                    .font(.headline)
                    .foregroundStyle(activeStyle.accentColor)
                    .multilineTextAlignment(.center)
                Text("pro.description")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            VStack(spacing: 12) {
                Button {
                    Task {
                        await storeKitManager.purchasePro()
                    }
                } label: {
                    HStack {
                        Spacer()
                        if let price = storeKitManager.displayPrice {
                            Text(String(format: String(localized: "pro.unlock_with_price_format"), price))
                                .font(.headline)
                        } else {
                            Text("pro.unlock_button")
                                .font(.headline)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("pro.purchase.button")

                Text("pro.family_sharing_note")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button("pro.restore_button") {
                    Task {
                        await storeKitManager.restorePurchases()
                    }
                }
                .buttonStyle(.bordered)
                .padding(.top, 4)
            }
            .padding(18)
            .precisionCard(cornerRadius: 18)
        }
    }
}
#endif
