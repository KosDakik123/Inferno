import simd

/// Extremely simple hitscan: checks if a shot hits a prop directly in front of the player.
final class DamageSystem {

    /// Cast a ray from the player in their facing direction and return the index of the first
    /// prop that is close enough to the ray, if any.
    func hitscanProp(from position: SIMD2<Float>, angle: Float, world: World) -> Int? {
        // Simple forward ray for a limited distance.
        let maxDistance: Float = 16.0
        let step: Float = 0.1
        let dir = SIMD2<Float>(cos(angle), sin(angle))

        var traveled: Float = 0
        while traveled < maxDistance {
            traveled += step
            let point = position + dir * traveled

            // Stop if we hit a wall tile
            let tileX = Int(floor(point.x))
            let tileY = Int(floor(point.y))
            if tileX < 0 || tileX >= world.mapWidth || tileY < 0 || tileY >= world.mapHeight {
                break
            }
            if world.wallMap[tileY][tileX] > 0 {
                break
            }

            // Check against props
            for (index, prop) in world.props.enumerated() where prop.isAlive {
                let dist = simd_distance(point, prop.position)
                if dist < 0.3 {
                    return index
                }
            }
        }

        return nil
    }

    /// Cast a ray from the player and return the index of the first enemy hit, if any.
    func hitscanEnemy(from position: SIMD2<Float>, angle: Float, world: World) -> Int? {
        let maxDistance: Float = 16.0
        let step: Float = 0.1
        let dir = SIMD2<Float>(cos(angle), sin(angle))

        var traveled: Float = 0
        while traveled < maxDistance {
            traveled += step
            let point = position + dir * traveled

            // Stop if we hit a wall tile
            let tileX = Int(floor(point.x))
            let tileY = Int(floor(point.y))
            if tileX < 0 || tileX >= world.mapWidth || tileY < 0 || tileY >= world.mapHeight {
                break
            }
            if world.wallMap[tileY][tileX] > 0 {
                break
            }

            // Check against enemies
            for (index, enemy) in world.enemies.enumerated() where enemy.state != .dead {
                let dist = simd_distance(point, enemy.position)
                if dist < 0.4 {
                    return index
                }
            }
        }

        return nil
    }
}

