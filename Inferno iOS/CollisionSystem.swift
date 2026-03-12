import simd

/// Minimal collision system: walls are solid, no doors yet.
class CollisionSystem {

    func moveWithSliding(from: SIMD2<Float>, velocity: SIMD2<Float>, radius: Float, world: World, deltaTime: Float) -> SIMD2<Float> {
        let movement = velocity * deltaTime
        let fullTarget = from + movement

        // If we can move freely, do it
        if !isColliding(position: fullTarget, radius: radius, world: world) {
            return fullTarget
        }

        // Try X-only movement
        let xTarget = SIMD2<Float>(from.x + movement.x, from.y)
        let canMoveX = !isColliding(position: xTarget, radius: radius, world: world)

        // Try Y-only movement
        let yTarget = SIMD2<Float>(from.x, from.y + movement.y)
        let canMoveY = !isColliding(position: yTarget, radius: radius, world: world)

        if canMoveX && canMoveY {
            // Both work; pick the axis with greater motion
            return abs(movement.x) > abs(movement.y) ? xTarget : yTarget
        } else if canMoveX {
            return xTarget
        } else if canMoveY {
            return yTarget
        }

        // Blocked on both axes
        return from
    }

    func isColliding(position: SIMD2<Float>, radius: Float, world: World) -> Bool {
        let corners: [SIMD2<Float>] = [
            SIMD2(position.x - radius, position.y - radius),
            SIMD2(position.x + radius, position.y - radius),
            SIMD2(position.x - radius, position.y + radius),
            SIMD2(position.x + radius, position.y + radius)
        ]

        for corner in corners {
            let tileX = Int(floor(corner.x))
            let tileY = Int(floor(corner.y))

            if tileX < 0 || tileX >= world.mapWidth || tileY < 0 || tileY >= world.mapHeight {
                return true
            }

            if world.wallMap[tileY][tileX] > 0 {
                // Treat open doors as passable
                if let door = world.doorAt(x: tileX, y: tileY), door.isFullyOpen {
                    continue
                }
                return true
            }
        }

        return false
    }
}

