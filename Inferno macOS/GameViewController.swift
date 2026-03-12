//
//  GameViewController.swift
//  Inferno macOS
//
//  Created by 42 on 10.03.26.
//

import Cocoa
import MetalKit

/// MTKView subclass that captures keyboard input and forwards it into the shared `InputManager`.
final class GameMTKView: MTKView {
    weak var inputManager: InputManager?

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard let input = inputManager else { return }
        switch event.keyCode {
        case 13: // W
            input.moveForward = true
        case 1:  // S
            input.moveBackward = true
        case 0:  // A
            input.strafeLeft = true
        case 2:  // D
            input.strafeRight = true
        case 49: // Space
            input.fireRequested = true
            input.isFiring = true
        default:
            break
        }
    }

    override func keyUp(with event: NSEvent) {
        guard let input = inputManager else { return }
        switch event.keyCode {
        case 13: // W
            input.moveForward = false
        case 1:  // S
            input.moveBackward = false
        case 0:  // A
            input.strafeLeft = false
        case 2:  // D
            input.strafeRight = false
        case 49: // Space
            input.isFiring = false
        default:
            break
        }
    }
}

final class GameViewController: NSViewController {
    private let inputManager = InputManager()
    private var renderer: MetalRenderer?

    override func loadView() {
        // Use an empty NSView as the controller's root; we'll add an MTKView inside.
        self.view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        guard let device = MTLCreateSystemDefaultDevice() else {
            fatalError("Metal is not supported on this Mac")
        }

        let mtkView = GameMTKView(frame: view.bounds, device: device)
        mtkView.inputManager = inputManager
        mtkView.enableSetNeedsDisplay = false
        mtkView.isPaused = false
        mtkView.preferredFramesPerSecond = 60
        mtkView.autoresizingMask = [.width, .height]

        view.addSubview(mtkView)

        // Reuse the same MetalRenderer as iOS; start at level 1 and keep game active.
        let renderer = MetalRenderer(
            mtkView: mtkView,
            inputManager: inputManager,
            level: 1,
            onVictory: nil,
            onDeath: nil
        )
        renderer.isGameActive = true
        self.renderer = renderer

        // Make sure the MTKView receives keyboard focus.
        view.window?.makeFirstResponder(mtkView)
    }
}

