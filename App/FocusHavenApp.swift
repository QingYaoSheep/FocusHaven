import SwiftUI
import AVFoundation
import Combine

@main struct FocusHavenApp: App {
    @State private var store = StudyStore()
    @State private var sound = AmbientSound()

    var body: some Scene {
        WindowGroup {
            Dashboard(store: store, sound: sound)
                .preferredColorScheme(.dark)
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
