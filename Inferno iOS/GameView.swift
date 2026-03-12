import SwiftUI
import MetalKit

struct GameView: UIViewRepresentable {
    let inputManager: InputManager
    let isGameActive: Bool
    let level: Int
    let isEndless: Bool
    let onVictory: () -> Void
    let onDeath: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MTKView {
        let mtkView = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.framebufferOnly = false
        mtkView.preferredFramesPerSecond = 60
        mtkView.isPaused = false
        mtkView.enableSetNeedsDisplay = false

        let renderer = MetalRenderer(
            mtkView: mtkView,
            inputManager: inputManager,
            level: level,
            isEndless: isEndless,
            onVictory: onVictory,
            onDeath: onDeath
        )
        renderer.isGameActive = isGameActive
        context.coordinator.renderer = renderer

        return mtkView
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        // Keep renderer's pause state in sync with SwiftUI UI state.
        context.coordinator.renderer?.isGameActive = isGameActive
    }

    class Coordinator {
        var renderer: MetalRenderer?
    }
}

