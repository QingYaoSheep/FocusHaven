import SwiftUI
import AVFoundation
import Combine
import UIKit

@main struct FocusHavenApp: App {
    @State private var store = StudyStore()
    @State private var sound = AmbientSound()
    @State private var presets=ScenePresetStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Dashboard(store:store,sound:sound,presets:presets)
                .preferredColorScheme(.dark)
                .onChange(of:scenePhase,initial:true) { _, phase in
                    store.setForeground(phase == .active)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification).receive(on: RunLoop.main)) { _ in
                    store.reconcileClockChange()
                    sound.reconcileClockChange()
                }
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification).receive(on: RunLoop.main)) { note in
                    sound.handleInterruption(note)
                }
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification).receive(on: RunLoop.main)) { note in
                    sound.handleRouteChange(note)
                }
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.mediaServicesWereResetNotification).receive(on: RunLoop.main)) { _ in
                    sound.handleMediaServicesReset()
                }
        }
    }
}
