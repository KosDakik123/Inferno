import SwiftUI

struct LoadingView: View {
    var imageName: String
    var duration: Double
    var onFinished: () -> Void

    var body: some View {
        ZStack {
            // Cinematic cutscene art, fit entirely on screen with letterboxing.
            Color.black.ignoresSafeArea()
            Image(imageName)
                .resizable()
                .scaledToFit()
                .ignoresSafeArea()
        }
        .onAppear {
            // Hold the cutscene on screen for a few seconds, then enter the level.
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                onFinished()
            }
        }
    }
}

