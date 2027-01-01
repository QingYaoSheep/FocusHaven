import SwiftUI
import AVFoundation
import Combine
import UIKit
import AppIntents
import Observation
import WidgetKit

@main struct FocusHavenApp: App {
    @State private var store = StudyStore()
    @State private var sound = AmbientSound()
    @State private var presets=ScenePresetStore()
    @Environment(\.scenePhase) private var scenePhase

    #if DEBUG && targetEnvironment(simulator)
    init() {
        // These fixtures must EDIT the real persisted preference later.
        // A command-line defaults override takes precedence over the app
        // domain and can mask a real AppStorage write in another view.
        let args=ProcessInfo.processInfo.arguments
        let defaults=UserDefaults.standard
        if args.contains("--preview-snow-bedroom") {
            defaults.set(AmbientScene.snow.rawValue,forKey:"scene.v1")
            defaults.set(false,forKey:"sleep.breathing")
            defaults.set(false,forKey:"appearance.economyRendering")
        }
        if args.contains("--preview-local-movie-fit") || args.contains("--movie-pair-token") ||
            args.contains("--preview-window-glance") || args.contains("--preview-coastal-window") ||
            args.contains("--preview-snow-train-window") {
            defaults.set(false,forKey:"focus.quietWindow")
            defaults.set(false,forKey:"focus.stillScene")
        }
    }
    #endif

    var body: some Scene {
        WindowGroup {
            Dashboard(store:store,sound:sound,presets:presets)
                #if DEBUG && targetEnvironment(simulator)
                .environment(store)
                #endif
                .preferredColorScheme(.dark)
                // With no widgetURL or Link, ActivityKit supplies this system
                // user activity on a tap. Do not register an external URL,
                // expose data or start any timer from the system surface.
                .onContinueUserActivity(NSUserActivityTypeLiveActivity) { _ in
                    if store.liveActivityEnabled {FocusShortcutBridge.shared.enqueue(.showLiveActivity)}
                }
                .onChange(of:scenePhase,initial:true) { _, phase in
                    store.setForeground(phase == .active)
                    if phase != .active {sound.invalidateMixerAudition(relinquish:true)}
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification).receive(on: RunLoop.main)) { _ in
                    store.reconcileClockChange()
                    sound.reconcileClockChange()
                }
                // Lifecycle notifications are posted on the main queue on iOS 27.
                // A merely active session does not grant permission to resume.
                .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.didBecomeInactiveNotification,object:AVAudioSession.sharedInstance())) { note in
                    sound.handleAudioDeactivation(note)
                }
                .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.resumptionRecommendationNotification,object:AVAudioSession.sharedInstance())) { note in
                    sound.handleAudioResumption(note)
                }
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification).receive(on: RunLoop.main)) { note in
                    sound.handleRouteChange(note)
                }
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.mediaServicesWereResetNotification).receive(on: RunLoop.main)) { _ in
                    sound.handleMediaServicesReset()
                }
                .onReceive(NotificationCenter.default.publisher(for:UIAccessibility.monoAudioStatusDidChangeNotification).receive(on:RunLoop.main)) { _ in
                    sound.invalidateStereoBalance()
                }
                .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) { note in
                    sound.stereoWindowLost(note.object as? UIWindow)
                }
                .onReceive(NotificationCenter.default.publisher(for:UIWindow.didBecomeHiddenNotification)) { note in
                    sound.stereoWindowLost(note.object as? UIWindow)
                }
        }
    }
}

/// Intents run in the foreground app, not a second timer process. The pending
/// navigation request is short-lived, RAM-only and consumed once by Dashboard.
@MainActor @Observable final class FocusShortcutBridge {
    static let shared = FocusShortcutBridge()
    private(set) var pending: FocusShortcutRequest?

    func enqueue(_ action: FocusShortcutAction, at now: Date = .now) {
        pending = FocusShortcutRequest(action: action, issuedAt: now)
    }
    func take() -> FocusShortcutRequest? {
        defer { pending = nil }
        return pending
    }
}

struct PlanFocusIntent: AppIntent {
    static var title: LocalizedStringResource = "规划专注旅途"
    static var description = IntentDescription("打开静屿的旅途规划，不更改当前计时。")
    static let supportedModes: IntentModes = [.foreground(.immediate)]

    @MainActor func perform() async throws -> some IntentResult {
        FocusShortcutBridge.shared.enqueue(.plan)
        return .result()
    }
}

struct QuickFocusIntent: AppIntent {
    static var title: LocalizedStringResource = "开启25分钟专注"
    static var description = IntentDescription("开始标准番茄专注。已有运行或未完成的旅途时只返回原旅途，不替换进度。")
    static let supportedModes: IntentModes = [.foreground(.immediate)]

    @MainActor func perform() async throws -> some IntentResult {
        FocusShortcutBridge.shared.enqueue(.startClassic)
        return .result()
    }
}

struct ReturnToFocusIntent: AppIntent {
    static var title: LocalizedStringResource = "返回专注旅途"
    static var description = IntentDescription("显示当前旅途；不自动续程、暂停或更改声音。")
    static let supportedModes: IntentModes = [.foreground(.immediate)]

    @MainActor func perform() async throws -> some IntentResult {
        FocusShortcutBridge.shared.enqueue(.showJourney)
        return .result()
    }
}

struct FocusHavenShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: QuickFocusIntent(),
                    phrases: ["在\(.applicationName)开始专注", "Start focus in \(.applicationName)"],
                    shortTitle: "25分钟专注", systemImageName: "timer")
        AppShortcut(intent: PlanFocusIntent(),
                    phrases: ["用\(.applicationName)规划旅途", "Plan a journey in \(.applicationName)"],
                    shortTitle: "规划旅途", systemImageName: "tram.fill")
        AppShortcut(intent: ReturnToFocusIntent(),
                    phrases: ["返回\(.applicationName)专注旅途", "Return to focus in \(.applicationName)"],
                    shortTitle: "返回旅途", systemImageName: "arrow.uturn.backward")
    }
}
