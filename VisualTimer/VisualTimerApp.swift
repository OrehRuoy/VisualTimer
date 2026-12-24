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
        _settingsStore = StateObject(wrappedValue: settings)
        _storeKitManager = StateObject(wrappedValue: storeKit)
        _alertScheduler = StateObject(wrappedValue: alerts)
        _timerStore = StateObject(wrappedValue: timer)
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
