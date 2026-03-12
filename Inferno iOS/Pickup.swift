import simd

enum PickupType {
    case healthSmall   // +10 HP
    case healthLarge   // +25 HP
    case ammo          // +20 pistol ammo
    case plasmaGun     // unlock plasma weapon (future use)
    case shotgunGun    // unlock shotgun (future use)
}

struct Pickup {
    var position: SIMD2<Float>
    var type: PickupType
    var spriteName: String
    var collected: Bool = false

    mutating func apply(to player: inout Player) {
        switch type {
        case .healthSmall:
            player.health = min(player.health + 10, 100)
            SoundEffects.shared.playOneShot("pick_up.mp3", volume: 0.7)
        case .healthLarge:
            player.health = min(player.health + 25, 100)
            SoundEffects.shared.playOneShot("pick_up.mp3", volume: 0.9)
        case .ammo:
            player.pistolAmmo += 20
            SoundEffects.shared.playOneShot("pick_up.mp3", volume: 0.8)
        case .plasmaGun:
            player.hasPlasmaGun = true
            SoundEffects.shared.playOneShot("plasma.mp3", volume: 0.9)
        case .shotgunGun:
            // For now just unlock the shotgun; ammo handling will come later.
            // (Shotgun weapon switching will use this flag once implemented.)
            SoundEffects.shared.playOneShot("pick_up.mp3", volume: 0.9)
        }
        collected = true
    }
}

