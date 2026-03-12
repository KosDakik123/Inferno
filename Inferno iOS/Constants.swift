enum Constants {
    // Internal render resolution for the retro look
    static let screenWidth: Int = 160
    static let screenHeight: Int = 120

    // Player movement
    static let playerSpeed: Float = 3.0      // tiles per second
    static let playerRunSpeed: Float = 5.0
    static let playerTurnSpeed: Float = 2.5  // radians per second
    static let playerRadius: Float = 0.25

    // Texture
    static let textureSize: Int = 64

    // Pickups
    // Slightly larger than player radius so you don't have to be pixel-perfect
    static let pickupRadius: Float = 0.8
}


