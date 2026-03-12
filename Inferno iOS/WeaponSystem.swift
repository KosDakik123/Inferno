import Foundation

/// Minimal dual-weapon system (pistol + fist) with simple pistol idle bob.
final class WeaponSystem {
    enum State {
        case idle
        case firing
    }

    enum WeaponKind {
        case pistol
        case plasma
    }

    private(set) var currentWeapon: WeaponKind = .pistol

    private(set) var state: State = .idle
    private var currentFrameIndex: Int = 0
    private var animationTime: Float = 0

    // Idle bobbing for pistol when walking
    private var idleAnimationTime: Float = 0

    private let frameDuration: Float = 0.08   // seconds per fire frame
    private let fireCooldown: Float = 0.25
    private var cooldownRemaining: Float = 0

    /// Call once per frame to update weapon state.
    /// - Parameters:
    ///   - fireRequested: true exactly on the frame the FIRE button was tapped.
    ///   - isMoving: whether the player is currently moving (kept for future tweaks).
    ///   - hasPlasmaGun: whether plasma has been unlocked via pickup.
    /// - Returns: current sprite name to render.
    func update(deltaTime dt: Float, fireRequested: Bool, isMoving: Bool, hasPlasmaGun: Bool) -> String {
        // Ensure current weapon is valid if plasma is not yet unlocked.
        if currentWeapon == .plasma, !hasPlasmaGun {
            currentWeapon = .pistol
        }

        // Pick sprites based on current weapon
        let idleSprite: String
        let idleSprites: [String]
        let fireSprites: [String]
        switch currentWeapon {
        case .pistol:
            idleSprite = "wpn_pistol_idle1"
            idleSprites = ["wpn_pistol_idle1", "wpn_pistol_idle2"]
            fireSprites = ["wpn_pistol_fire1", "wpn_pistol_fire2"]
        case .plasma:
            idleSprite = "wpn_plasma_idle1"
            idleSprites = ["wpn_plasma_idle1", "wpn_plasma_idle2"]
            fireSprites = ["wpn_plasma_fire1", "wpn_plasma_fire2"]
        }

        cooldownRemaining = max(0, cooldownRemaining - dt)

        switch state {
        case .idle:
            // Start firing when there's a fire request and cooldown is finished.
            if fireRequested, cooldownRemaining == 0 {
                // Start firing animation
                state = .firing
                currentFrameIndex = 0
                animationTime = 0
                idleAnimationTime = 0
                cooldownRemaining = fireCooldown
                return fireSprites[currentFrameIndex]
            }
            // Idle bob: always animate pistol idle a bit, even when standing.
            if currentWeapon == .pistol, idleSprites.count > 1 {
                idleAnimationTime += dt
                let idleFrameDuration: Float = 0.25 // slower, more subtle bob
                let frameIndex = Int(idleAnimationTime / idleFrameDuration) % idleSprites.count
                return idleSprites[frameIndex]
            } else {
                // Fist or missing idle frames → simple single-frame idle.
                idleAnimationTime = 0
                return idleSprite
            }

        case .firing:
            animationTime += dt
            let nextFrame = Int(animationTime / frameDuration)

            if nextFrame >= fireSprites.count {
                // End of firing animation → back to idle
                state = .idle
                currentFrameIndex = 0
                animationTime = 0
                idleAnimationTime = 0
                return idleSprite
            } else {
                currentFrameIndex = nextFrame
                return fireSprites[currentFrameIndex]
            }
        }
    }

    /// Cycle to the next weapon (pistol -> plasma -> pistol), respecting unlocks.
    func switchWeapon(hasPlasmaGun: Bool) {
        switch currentWeapon {
        case .pistol:
            currentWeapon = hasPlasmaGun ? .plasma : .pistol
        case .plasma:
            currentWeapon = .pistol
        }
    }
}

