import UIKit

/// Loads 64×64 pixel art textures from the asset catalog and exposes their raw pixels.
class TextureManager {
    private(set) var wallTextures: [[UInt32]] = []
    private(set) var floorTexture: [UInt32] = []
    private(set) var ceilingTexture: [UInt32] = []
    private var floorVariants: [Int: [UInt32]] = [:]
    private var spriteCache: [String: [UInt32]] = [:]

    init() {
        // Use existing floor textures as temporary wall textures.
        let candidateNames = [
            "floor_concrete",
            "floor_stone_grey",
            "floor_tile_brown",
            "floor_wood",
            "door_standard",
        ]

        for name in candidateNames {
            if let pixels = TextureManager.loadPixels(named: name, size: Constants.textureSize) {
                wallTextures.append(pixels)
            }
        }

        // Floor & ceiling base textures (single each for now).
        floorTexture = TextureManager.loadPixels(named: "floor_concrete", size: Constants.textureSize)
            ?? TextureManager.loadPixels(named: "floor_stone_grey", size: Constants.textureSize)
            ?? Array(repeating: 0xFF404040, count: Constants.textureSize * Constants.textureSize)
        ceilingTexture = TextureManager.loadPixels(named: "ceil_stone", size: Constants.textureSize)
            ?? Array(repeating: 0xFF202020, count: Constants.textureSize * Constants.textureSize)

        // Floor variants for per-tile floor zones.
        // 0 = default, others map to specific materials if present.
        func loadFloor(_ name: String) -> [UInt32] {
            TextureManager.loadPixels(named: name, size: Constants.textureSize) ?? floorTexture
        }
        floorVariants[0] = floorTexture
        floorVariants[1] = loadFloor("floor_concrete")
        floorVariants[2] = loadFloor("floor_stone_grey")
        floorVariants[3] = loadFloor("floor_tile_brown")
        floorVariants[4] = loadFloor("floor_marble")
        floorVariants[5] = loadFloor("floor_wood")
        floorVariants[6] = loadFloor("floor_dirt")
        floorVariants[7] = loadFloor("floor_blood")
        floorVariants[8] = loadFloor("floor_water")
        floorVariants[9] = loadFloor("floor_flesh")
        floorVariants[10] = loadFloor("floor_grass")

        // Fallback: if no wall textures loaded, create a few solid-color textures.
        if wallTextures.isEmpty {
            let colors: [UInt32] = [
                0xFFCC0000,
                0xFF00CC00,
                0xFF0000CC,
                0xFFCCCC00
            ]
            for color in colors {
                let count = Constants.textureSize * Constants.textureSize
                wallTextures.append(Array(repeating: color, count: count))
            }
        }
    }

    func floorTexturePixels() -> [UInt32] {
        floorTexture
    }

    func floorTexturePixels(type: Int) -> [UInt32] {
        floorVariants[type] ?? floorTexture
    }

    func ceilingTexturePixels() -> [UInt32] {
        ceilingTexture
    }

    func wallTexturePixels(at index: Int) -> [UInt32] {
        guard !wallTextures.isEmpty else {
            return []
        }
        let safeIndex = max(0, min(index, wallTextures.count - 1))
        return wallTextures[safeIndex]
    }

    func spritePixels(named name: String) -> [UInt32]? {
        if let cached = spriteCache[name] {
            return cached
        }
        // Sprites (weapons, props, pickups) may not be exactly textureSize×textureSize.
        // We resample them into a textureSize×textureSize buffer for simplicity.
        guard let image = UIImage(named: name)?.cgImage else {
            return nil
        }

        let size = Constants.textureSize
        var pixels = [UInt32](repeating: 0, count: size * size)

        pixels.withUnsafeMutableBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let bytesPerRow = size * MemoryLayout<UInt32>.size
            // Use BGRA order to match MTLTexture pixel format .bgra8Unorm
            let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue

            if let context = CGContext(
                data: base,
                width: size,
                height: size,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) {
                // Draw CGImage scaled into our fixed-size buffer.
                context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            }
        }

        spriteCache[name] = pixels
        return pixels
    }

    private static func loadPixels(named name: String, size: Int) -> [UInt32]? {
        guard let image = UIImage(named: name)?.cgImage else {
            return nil
        }

        let width = image.width
        let height = image.height
        guard width == size, height == size else {
            return nil
        }

        var pixels = [UInt32](repeating: 0, count: size * size)

        pixels.withUnsafeMutableBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let bytesPerRow = size * MemoryLayout<UInt32>.size
            // Use BGRA order to match MTLTexture pixel format .bgra8Unorm
            let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue

            if let context = CGContext(
                data: base,
                width: size,
                height: size,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) {
                context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            }
        }

        return pixels
    }
}

