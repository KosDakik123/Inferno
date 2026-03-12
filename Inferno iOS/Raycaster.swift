import simd

struct WallStripe {
    let screenX: Int
    let drawStart: Int
    let drawEnd: Int
    let tileValue: Int
    let perpDistance: Float
    let side: Int  // 0 = hit vertical gridline, 1 = horizontal
    let textureX: Int
}

struct CastResult {
    let stripes: [WallStripe]
}

/// Phase 2 raycaster: untextured walls, hardcoded world.
class Raycaster {

    func castAllRays(from position: SIMD2<Float>, angle: Float, in world: World) -> CastResult {
        let screenWidth = Constants.screenWidth
        let screenHeight = Constants.screenHeight

        let dirX = cos(angle)
        let dirY = sin(angle)
        let planeLength: Float = 0.66  // ≈66° FOV
        let planeX = -dirY * planeLength
        let planeY = dirX * planeLength

        var stripes: [WallStripe] = []
        stripes.reserveCapacity(screenWidth)

        for x in 0..<screenWidth {
            let cameraX: Float = 2.0 * Float(x) / Float(screenWidth) - 1.0
            let rayDirX = dirX + planeX * cameraX
            let rayDirY = dirY + planeY * cameraX

            var mapX = Int(position.x)
            var mapY = Int(position.y)

            let deltaDistX: Float = rayDirX == 0 ? .greatestFiniteMagnitude : abs(1.0 / rayDirX)
            let deltaDistY: Float = rayDirY == 0 ? .greatestFiniteMagnitude : abs(1.0 / rayDirY)

            var stepX: Int
            var stepY: Int
            var sideDistX: Float
            var sideDistY: Float

            if rayDirX < 0 {
                stepX = -1
                sideDistX = (position.x - Float(mapX)) * deltaDistX
            } else {
                stepX = 1
                sideDistX = (Float(mapX) + 1.0 - position.x) * deltaDistX
            }

            if rayDirY < 0 {
                stepY = -1
                sideDistY = (position.y - Float(mapY)) * deltaDistY
            } else {
                stepY = 1
                sideDistY = (Float(mapY) + 1.0 - position.y) * deltaDistY
            }

            var hit = false
            var side = 0
            var tileValue = 0

            while !hit {
                if sideDistX < sideDistY {
                    sideDistX += deltaDistX
                    mapX += stepX
                    side = 0
                } else {
                    sideDistY += deltaDistY
                    mapY += stepY
                    side = 1
                }

                if mapX < 0 || mapX >= world.mapWidth || mapY < 0 || mapY >= world.mapHeight {
                    hit = true
                    tileValue = 1
                    break
                }

                tileValue = world.wallMap[mapY][mapX]
                if tileValue > 0 {
                    if let door = world.doorAt(x: mapX, y: mapY) {
                        // If door is fully open, let ray pass through; otherwise hit.
                        if !door.isFullyOpen {
                            hit = true
                        }
                    } else {
                        hit = true
                    }
                }
            }

            let perpWallDist: Float
            if side == 0 {
                perpWallDist = (Float(mapX) - position.x + (1.0 - Float(stepX)) / 2.0) / rayDirX
            } else {
                perpWallDist = (Float(mapY) - position.y + (1.0 - Float(stepY)) / 2.0) / rayDirY
            }

            let lineHeight = Int(Float(screenHeight) / max(perpWallDist, 0.0001))
            var drawStart = -lineHeight / 2 + screenHeight / 2
            if drawStart < 0 { drawStart = 0 }
            var drawEnd = lineHeight / 2 + screenHeight / 2
            if drawEnd >= screenHeight { drawEnd = screenHeight - 1 }

            // If this is a door tile, apply a simple "lift" animation based on openAmount.
            if let door = world.doorAt(x: mapX, y: mapY) {
                let factor = max(0.0, 1.0 - door.openAmount) // 1 -> closed (full height), 0 -> invisible
                let adjustedHeight = max(1, Int(Float(lineHeight) * factor))
                let top = -lineHeight / 2 + screenHeight / 2
                drawStart = max(0, top)
                drawEnd = min(screenHeight - 1, top + adjustedHeight)
            }

            // Texture X coordinate
            var wallX: Float
            if side == 0 {
                wallX = position.y + perpWallDist * rayDirY
            } else {
                wallX = position.x + perpWallDist * rayDirX
            }
            wallX -= floor(wallX)

            var texX = Int(wallX * Float(Constants.textureSize))
            if texX < 0 { texX = 0 }
            if texX >= Constants.textureSize { texX = Constants.textureSize - 1 }

            if side == 0 && rayDirX > 0 { texX = Constants.textureSize - texX - 1 }
            if side == 1 && rayDirY < 0 { texX = Constants.textureSize - texX - 1 }

            let stripe = WallStripe(
                screenX: x,
                drawStart: drawStart,
                drawEnd: drawEnd,
                tileValue: tileValue,
                perpDistance: perpWallDist,
                side: side,
                textureX: texX
            )
            stripes.append(stripe)
        }

        return CastResult(stripes: stripes)
    }
}

