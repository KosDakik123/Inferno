import simd

/// Simple static decorative prop rendered as a sprite.
struct Prop {
    var position: SIMD2<Float>
    var spriteName: String

    // Lifecycle
    var isAlive: Bool = true

    // Optional explosion animation
    var explosionSprites: [String]? = nil
    var isExploding: Bool = false
    var explosionFrame: Int = 0
    var explosionTimer: Float = 0
}



