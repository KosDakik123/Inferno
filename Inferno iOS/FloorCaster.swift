import simd

/// Textured floor & ceiling casting (single texture each for now).
class FloorCaster {

    static func renderFloorAndCeiling(
        into pixelBuffer: inout [UInt32],
        screenWidth: Int,
        screenHeight: Int,
        playerPosition: SIMD2<Float>,
        playerAngle: Float,
        world: World,
        textureManager: TextureManager
    ) {
        let texSize = Constants.textureSize

        let ceilTex = textureManager.ceilingTexturePixels()
        guard !ceilTex.isEmpty else { return }

        let dirX = cos(playerAngle)
        let dirY = sin(playerAngle)
        let planeLength: Float = 0.66
        let planeX = -dirY * planeLength
        let planeY = dirX * planeLength

        let halfHeight = screenHeight / 2

        // For each row, compute world position for left/right and interpolate across.
        for y in 0..<screenHeight {
            let isFloor = y >= halfHeight
            let p = Float(y - halfHeight) / Float(halfHeight)
            if p == 0 { continue }

            let rowDistance = abs(1.0 / p)

            // Direction vectors for left and right edges of the screen.
            let rayDir0 = SIMD2<Float>(dirX - planeX, dirY - planeY)
            let rayDir1 = SIMD2<Float>(dirX + planeX, dirY + planeY)

            let step = (rayDir1 - rayDir0) * (rowDistance / Float(screenWidth))
            var floorPos = playerPosition + rayDir0 * rowDistance

            let rowStart = y * screenWidth
            for x in 0..<screenWidth {
                let cellX = Int(floor(floorPos.x))
                let cellY = Int(floor(floorPos.y))

                let tx = Int(Float(texSize) * (floorPos.x - floor(Float(cellX)))) & (texSize - 1)
                let ty = Int(Float(texSize) * (floorPos.y - floor(Float(cellY)))) & (texSize - 1)
                let texIndex = ty * texSize + tx

                if isFloor {
                    let floorType = world.floorType(atTileX: cellX, y: cellY)
                    let floorTex = textureManager.floorTexturePixels(type: floorType)
                    if texIndex >= 0 && texIndex < floorTex.count {
                        pixelBuffer[rowStart + x] = floorTex[texIndex]
                    }
                } else {
                    if texIndex >= 0 && texIndex < ceilTex.count {
                        pixelBuffer[rowStart + x] = ceilTex[texIndex]
                    }
                }

                floorPos += step
            }
        }
    }
}

