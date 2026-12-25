import SwiftUI

@main struct FocusHavenApp: App {
    @State private var store = StudyStore()
    @State private var sound = AmbientSound()

    var body: some Scene {
        WindowGroup {
            Dashboard(store: store, sound: sound)
                .preferredColorScheme(.dark)
        }
    }
}
