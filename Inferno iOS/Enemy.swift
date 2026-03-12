import simd

enum EnemyState {
    case idle
    case chasing
    case attacking
    case pain
    case dying
    case dead
}

enum EnemyKind {
    case zombie
    case demon
}

/// Enemy that can be either a zombie or a pink demon.
struct Enemy {
    var position: SIMD2<Float>
    var angle: Float
    var health: Int
    var state: EnemyState
    var kind: EnemyKind

    // Animation
    var animationTimer: Float
    var attackCooldown: Float
    var painTimer: Float
    var dyingTimer: Float

    // Current sprite name to render
    var currentSpriteName: String

    init(position: SIMD2<Float>, kind: EnemyKind = .zombie) {
        self.position = position
        self.angle = 0
        self.kind = kind
        switch kind {
        case .zombie:
            self.health = 30
        case .demon:
            self.health = 80
        }
        self.state = .idle
        self.animationTimer = 0
        self.attackCooldown = 0
        self.painTimer = 0
        self.dyingTimer = 0
        self.currentSpriteName = kind == .zombie ? "zombie_front" : "demon_front"
    }

    /// Returns a mutated copy after updating behaviour.
    func updated(deltaTime dt: Float, player: inout Player, world: World) -> Enemy {
        var e = self
        guard e.state != .dead else { return e }

        e.animationTimer += dt
        e.attackCooldown = max(0, e.attackCooldown - dt)
        e.painTimer = max(0, e.painTimer - dt)
        e.dyingTimer = max(0, e.dyingTimer - dt)

        let toPlayer = player.position - e.position
        let dist = simd_length(toPlayer)
        if dist > 0.001 {
            e.angle = atan2(toPlayer.y, toPlayer.x)
        }

        // Per-kind parameters
        let wakeDistance: Float
        let moveSpeed: Float
        let attackRange: Float
        let attackDamage: Int
        let attackCooldownTime: Float
        switch e.kind {
        case .zombie:
            wakeDistance = 8.0
            moveSpeed = 1.2
            attackRange = 1.2
            attackDamage = 10
            attackCooldownTime = 1.2
        case .demon:
            wakeDistance = 10.0
            moveSpeed = 1.6
            attackRange = 1.4
            attackDamage = 20
            attackCooldownTime = 1.0
        }

        switch e.state {
        case .idle:
            // Only wake up if player is close AND visible
            if dist < wakeDistance, world.hasLineOfSight(from: e.position, to: player.position) {
                e.state = .chasing
            }
        case .chasing:
            // Move toward player
            if dist > attackRange {
                let dir = simd_normalize(toPlayer)
                let target = e.position + dir * moveSpeed * dt
                if !world.isSolid(at: target) {
                    e.position = target
                }
            } else if e.attackCooldown == 0,
                      world.hasLineOfSight(from: e.position, to: player.position) {
                e.state = .attacking
                e.animationTimer = 0
                // Deal immediate damage
                player.health = max(0, player.health - attackDamage)
                e.attackCooldown = attackCooldownTime
            }
        case .attacking:
            // Short attack pose, then back to chasing
            if e.animationTimer > 0.4 {
                e.state = .chasing
                e.animationTimer = 0
            }
        case .pain:
            if e.painTimer <= 0 {
                e.state = .chasing
                e.animationTimer = 0
            }
        case .dying:
            if e.dyingTimer <= 0 {
                e.state = .dead
            }
        case .dead:
            break
        }

        // Animation / sprite selection
        switch e.kind {
        case .zombie:
            switch e.state {
            case .idle:
                e.currentSpriteName = "zombie_front"
            case .chasing:
                let frameIndex = Int(e.animationTimer / 0.25) % 2
                e.currentSpriteName = frameIndex == 0 ? "zombie_walk1" : "zombie_walk2"
            case .attacking:
                // Alternate between attack1 and attack2 while attacking
                let frameIndex = Int(e.animationTimer / 0.15) % 2
                e.currentSpriteName = frameIndex == 0 ? "zombie_attack1" : "zombie_attack2"
            case .pain:
                e.currentSpriteName = "zombie_pain"
            case .dying:
                let frameIndex = min(2, Int(e.animationTimer / 0.2))
                switch frameIndex {
                case 0: e.currentSpriteName = "zombie_die1"
                case 1: e.currentSpriteName = "zombie_die2"
                default: e.currentSpriteName = "zombie_die3"
                }
            case .dead:
                e.currentSpriteName = "zombie_back"
            }
        case .demon:
            switch e.state {
            case .idle:
                e.currentSpriteName = "demon_front"
            case .chasing:
                let frameIndex = Int(e.animationTimer / 0.25) % 2
                e.currentSpriteName = frameIndex == 0 ? "demon_walk1" : "demon_walk2"
            case .attacking:
                let frameIndex = Int(e.animationTimer / 0.15) % 2
                e.currentSpriteName = frameIndex == 0 ? "demon_attack1" : "demon_attack2"
            case .pain:
                e.currentSpriteName = "demon_pain"
            case .dying:
                let frameIndex = min(3, Int(e.animationTimer / 0.18))
                switch frameIndex {
                case 0: e.currentSpriteName = "demon_die1"
                case 1: e.currentSpriteName = "demon_die2"
                case 2: e.currentSpriteName = "demon_die3"
                default: e.currentSpriteName = "demon_die4"
                }
            case .dead:
                e.currentSpriteName = "demon_die4"
            }
        }

        if e.health <= 0 {
            if e.state != .dying && e.state != .dead {
                e.state = .dying
                e.animationTimer = 0
                e.dyingTimer = 0.6
            }
        }

        return e
    }
}

