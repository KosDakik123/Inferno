import SwiftUI
import AVFoundation

@main
struct InfernoApp: App {
    init() {
        // Configure audio to play even when the iPhone is in silent mode.
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("AudioSession: failed to activate: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

