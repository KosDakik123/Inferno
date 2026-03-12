import simd

/// Minimal player implementation for Phase 3+: position, angle, velocity.
class Player {
    var position: SIMD2<Float> = SIMD2(3.5, 3.5)
    var angle: Float = 0.0
    var velocity: SIMD2<Float> = .zero

    // Basic stats for pickups
    var health: Int = 100
    var maxHealth: Int = 100

    // Very simple ammo model: pistol ammo only for now.
    var pistolAmmo: Int = 50

    // Future weapon unlocks.
    var hasPlasmaGun: Bool = false

    func applyStart(from start: PlayerStart) {
        position = SIMD2(start.x, start.y)
        angle = start.angle
    }

    func update(deltaTime dt: Float, input: InputManager) {
        // Turning
        angle += input.turnAmount * Constants.playerTurnSpeed * dt
        angle = MathUtils.normalizeAngle(angle)

        // Movement based on directional booleans (as before doors were added)
        let speed: Float = Constants.playerSpeed
        let forward = SIMD2<Float>(cos(angle), sin(angle))
        let right = SIMD2<Float>(-sin(angle), cos(angle))

        var vel = SIMD2<Float>(repeating: 0)
        if input.moveForward { vel += forward * speed }
        if input.moveBackward { vel -= forward * speed }
        if input.strafeLeft { vel -= right * speed }
        if input.strafeRight { vel += right * speed }

        velocity = vel
    }
}

