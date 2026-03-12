import Combine

/// Simple input state holder for Phase 3 (touch controls).
final class InputManager: ObservableObject {
    // Movement
    @Published var moveForward: Bool = false
    @Published var moveBackward: Bool = false
    @Published var strafeLeft: Bool = false
    @Published var strafeRight: Bool = false
    @Published var isRunning: Bool = false

    // Actions
    @Published var isFiring: Bool = false
    @Published var usePressed: Bool = false
    @Published var fireRequested: Bool = false
    @Published var switchWeaponRequested: Bool = false

    /// Horizontal turn input in the range roughly -1...1 (negative = left, positive = right).
    @Published var turnAmount: Float = 0.0

    /// Analog joystick axes from -1...1 (x: left/right, y: up/down on screen).
    @Published var moveX: Float = 0.0
    @Published var moveY: Float = 0.0

    /// Reset one-shot inputs that should only last a single frame.
    func consumeFrameInputs() {
        // turnAmount and isFiring can remain continuous while the user is pressing.
        usePressed = false
        fireRequested = false
        switchWeaponRequested = false
    }
}

