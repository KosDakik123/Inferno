import simd

/// Minimal billboard sprite renderer for static props.
class SpriteRenderer {

    static func renderProps(
        world: World,
        player: Player,
        textureManager: TextureManager,
        into pixelBuffer: inout [UInt32],
        screenWidth: Int,
        screenHeight: Int
    ) {
        // Render props
        let propSprites = world.props
            .filter { $0.isAlive }
            .map { ($0.position, $0.spriteName) }
        renderBillboards(
            sprites: propSprites,
            player: player,
            textureManager: textureManager,
            world: world,
            into: &pixelBuffer,
            screenWidth: screenWidth,
            screenHeight: screenHeight
        )

        // Render pickups (same billboard logic)
        let pickupSprites = world.pickups
            .filter { !$0.collected }
            .map { ($0.position, $0.spriteName) }

        renderBillboards(
            sprites: pickupSprites,
            player: player,
            textureManager: textureManager,
            world: world,
            into: &pixelBuffer,
            screenWidth: screenWidth,
            screenHeight: screenHeight
        )

        // Render enemies (zombies)
        let enemySprites = world.enemies
            .filter { $0.state != .dead }
            .map { ($0.position, $0.currentSpriteName) }

        renderBillboards(
            sprites: enemySprites,
            player: player,
            textureManager: textureManager,
            world: world,
            into: &pixelBuffer,
            screenWidth: screenWidth,
            screenHeight: screenHeight
        )
    }

    private static func renderBillboards(
        sprites: [(position: SIMD2<Float>, spriteName: String)],
        player: Player,
        textureManager: TextureManager,
        world: World,
        into pixelBuffer: inout [UInt32],
        screenWidth: Int,
        screenHeight: Int
    ) {
        // Camera basis for billboarding
        let dirX = cos(player.angle)
        let dirY = sin(player.angle)
        let planeLength: Float = 0.66
        let planeX = -dirY * planeLength
        let planeY = dirX * planeLength

        // Sort sprites back-to-front by distance
        let sorted = sprites.sorted {
            simd_distance_squared($0.position, player.position) >
            simd_distance_squared($1.position, player.position)
        }

        for sprite in sorted {
            // Skip sprites that are not in line-of-sight (hidden behind walls)
            if !hasLineOfSight(from: player.position, to: sprite.position, world: world) {
                continue
            }

            guard let texPixels = textureManager.spritePixels(named: sprite.spriteName) else { continue }
            let texSize = Constants.textureSize

            let spriteX = sprite.position.x - player.position.x
            let spriteY = sprite.position.y - player.position.y

            let invDet = 1.0 / (planeX * dirY - dirX * planeY)

            // Transform into camera space
            let transformX = invDet * (dirY * spriteX - dirX * spriteY)
            let transformY = invDet * (-planeY * spriteX + planeX * spriteY)

            if transformY <= 0 { continue } // behind camera

            let spriteScreenX = Int(Float(screenWidth) / 2 * (1 + transformX / transformY))

            // Base sprite size from distance, with a clamp so enemies don't become huge and blurry up close.
            let rawHeight = abs(Int(Float(screenHeight) / transformY))
            let maxHeight = screenHeight * 2 / 3
            let spriteHeight = max(1, min(rawHeight, maxHeight))
            let spriteWidth = spriteHeight

            // Start from classic centered placement...
            var drawStartY = -spriteHeight / 2 + screenHeight / 2
            var drawEndY = spriteHeight / 2 + screenHeight / 2

            // ...then push the sprite downward a bit so it appears to rest closer to the floor.
            let verticalOffset = spriteHeight / 4
            drawStartY += verticalOffset
            drawEndY += verticalOffset
            var drawStartX = -spriteWidth / 2 + spriteScreenX
            var drawEndX = spriteWidth / 2 + spriteScreenX

            if drawStartY < 0 { drawStartY = 0 }
            if drawEndY >= screenHeight { drawEndY = screenHeight - 1 }
            if drawStartX < 0 { drawStartX = 0 }
            if drawEndX >= screenWidth { drawEndX = screenWidth - 1 }

            // If the sprite is completely off-screen, skip to avoid invalid ranges.
            if drawStartX > drawEndX || drawStartY > drawEndY {
                continue
            }

            for x in drawStartX...drawEndX {
                let texX = (x - (-spriteWidth / 2 + spriteScreenX)) * texSize / spriteWidth
                if texX < 0 || texX >= texSize { continue }

                for y in drawStartY...drawEndY {
                    let d = y - drawStartY
                    var texY = d * texSize / (drawEndY - drawStartY + 1)
                    if texY < 0 { texY = 0 }
                    if texY >= texSize { texY = texSize - 1 }

                    let texIndex = texY * texSize + texX
                    var color = texPixels[texIndex]

                    // Skip fully transparent pixels
                    if (color >> 24) & 0xFF == 0 { continue }

                    // Distance-based shading: farther sprites are darker.
                    let dist = transformY
                    let fogFactor = max(0.0, min(1.0, (dist - 1.0) / 10.0))
                    let brightness: Float = 1.0 - fogFactor * 0.6
                    if brightness < 1.0 {
                        let a = (color >> 24) & 0xFF
                        let r = Float((color >> 16) & 0xFF) * brightness
                        let g = Float((color >> 8) & 0xFF) * brightness
                        let b = Float(color & 0xFF) * brightness
                        color = (a << 24)
                            | (UInt32(r) << 16)
                            | (UInt32(g) << 8)
                            | UInt32(b)
                    }

                    let pixelIndex = y * screenWidth + x
                    if pixelIndex >= 0 && pixelIndex < pixelBuffer.count {
                        pixelBuffer[pixelIndex] = color
                    }
                }
            }
        }
    }

    /// Simple grid-based line-of-sight check between player and prop.
    /// If a solid wall tile lies between them, the prop is considered occluded.
    private static func hasLineOfSight(from start: SIMD2<Float>, to target: SIMD2<Float>, world: World) -> Bool {
        let steps = 32
        let dx = (target.x - start.x) / Float(steps)
        let dy = (target.y - start.y) / Float(steps)

        var x = start.x
        var y = start.y
        for _ in 0..<steps {
            x += dx
            y += dy

            let tileX = Int(floor(x))
            let tileY = Int(floor(y))

            if tileX < 0 || tileX >= world.mapWidth || tileY < 0 || tileY >= world.mapHeight {
                return false
            }

            if world.wallMap[tileY][tileX] > 0 {
                return false
            }
        }

        return true
    }
}

