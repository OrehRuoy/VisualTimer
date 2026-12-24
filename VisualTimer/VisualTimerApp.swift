import SwiftUI

@main
struct VisualTimerApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var settingsStore: SettingsStore
    @StateObject private var storeKitManager: StoreKitManager
    @StateObject private var alertScheduler: AlertScheduler
    @StateObject private var timerStore: TimerStore

    @State private var showingSettings = false

    init() {
        let settings = SettingsStore()
        let storeKit = StoreKitManager()
        let alerts = AlertScheduler()
        let timer = TimerStore(
            settingsStore: settings,
            storeKitManager: storeKit,
            alertScheduler: alerts
        )

        var openSettingsOnLaunch = false
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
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
            }
        }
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
                        onOpenSettings: { showingSettings = true }
                    )
                }
            }
            .tint(settingsStore.resolvedStyle(isProUnlocked: storeKitManager.isProUnlocked).accentColor)
            .sheet(isPresented: $showingSettings) {
                SettingsView(
                    settingsStore: settingsStore,
                    storeKitManager: storeKitManager,
                    alertScheduler: alertScheduler,
                    timerStore: timerStore
                )
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    timerStore.handleSceneDidBecomeActive()
                }
            }
        }
    }
}
