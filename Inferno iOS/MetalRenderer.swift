import MetalKit
import simd

class MetalRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private var pipelineState: MTLRenderPipelineState!

    private let screenWidth: Int = Constants.screenWidth
    private let screenHeight: Int = Constants.screenHeight

    private var pixelBuffer: [UInt32]
    private var texture: MTLTexture?

    let world: World
    private let raycaster = Raycaster()
    private let collisionSystem = CollisionSystem()
    private var player = Player()
    private let textureManager = TextureManager()
    private let weaponSystem = WeaponSystem()
    private let damageSystem = DamageSystem()

    private weak var inputManager: InputManager?
    private let onVictory: (() -> Void)?
    private let onDeath: (() -> Void)?
    private var hasTriggeredVictory = false
    private var hasTriggeredDeath = false

    private var lastFrameTime: CFTimeInterval = CACurrentMediaTime()
    private var currentWeaponSpriteName: String = "wpn_pistol_idle"
    private var shotFlashFramesRemaining: Int = 0
    private var damageFlashFramesRemaining: Int = 0
    private let maxDamageFlashFrames: Int = 6

    // HUD heartbeat animation time accumulator.
    private var hudTime: Float = 0

    // Screen shake after firing.
    private var shakeTimer: Float = 0
    private let shakeDuration: Float = 0.15
    private let shakeAmount: Float = 3.0

    // Endless mode flags.
    private let isEndless: Bool
    private var currentWave: Int = 1

    private var footstepTimer: Float = 0

    // Controlled from SwiftUI to pause game logic while in menus/loading/victory.
    var isGameActive: Bool = false

    init(mtkView: MTKView, inputManager: InputManager, level: Int, isEndless: Bool = false, onVictory: (() -> Void)? = nil, onDeath: (() -> Void)? = nil) {
        guard let device = mtkView.device else {
            fatalError("MTKView must have a Metal device")
        }
        self.device = device
        self.commandQueue = device.makeCommandQueue()!
        self.pixelBuffer = Array(repeating: 0xFF000000, count: screenWidth * screenHeight)
        self.inputManager = inputManager
        self.onVictory = onVictory
        self.onDeath = onDeath
        self.isEndless = isEndless
        self.world = World(level: level)

        super.init()

        player.applyStart(from: world.playerStart)

        mtkView.delegate = self
        mtkView.drawableSize = CGSize(width: screenWidth, height: screenHeight)

        setupPipeline(for: mtkView)
        createTexture()
    }

    private func setupPipeline(for view: MTKView) {
        guard let library = device.makeDefaultLibrary() else {
            fatalError("Unable to create default Metal library")
        }

        let vertexFunction = library.makeFunction(name: "fullscreenVertex")
        let fragmentFunction = library.makeFunction(name: "fullscreenFragment")

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            fatalError("Failed to create pipeline state: \(error)")
        }
    }

    private func createTexture() {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: screenWidth,
            height: screenHeight,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead]
        texture = device.makeTexture(descriptor: descriptor)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // No-op
    }

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let renderPassDescriptor = view.currentRenderPassDescriptor,
              let texture = texture else {
            return
        }

        let currentTime = CACurrentMediaTime()
        let deltaTime = Float(currentTime - lastFrameTime)
        lastFrameTime = currentTime

        if isGameActive {
            if let input = inputManager {
                player.update(deltaTime: deltaTime, input: input)
                let newPos = collisionSystem.moveWithSliding(
                    from: player.position,
                    velocity: player.velocity,
                    radius: Constants.playerRadius,
                    world: world,
                    deltaTime: deltaTime
                )
                player.position = newPos

                // Auto door interaction
                for door in world.doors {
                    let center = SIMD2<Float>(Float(door.tileX) + 0.5, Float(door.tileY) + 0.5)
                    let dist = simd_distance(player.position, center)
                    if dist < 1.5 {
                        if door.state == .closed || door.state == .closing {
                            door.toggle()
                        }
                    } else if dist > 2.5 {
                        if door.state == .open || door.state == .opening {
                            door.toggle()
                        }
                    }
                }

                // Handle weapon switching (pistol <-> plasma when unlocked).
                if input.switchWeaponRequested {
                    weaponSystem.switchWeapon(hasPlasmaGun: player.hasPlasmaGun)
                }

                // Firing
                if input.fireRequested {
                    let weaponKind = weaponSystem.currentWeapon
                    switch weaponKind {
                    case .pistol:
                        if player.pistolAmmo > 0 {
                            player.pistolAmmo -= 1
                            shotFlashFramesRemaining = 3
                            shakeTimer = shakeDuration

                            SoundEffects.shared.playOneShot("gun_shot", volume: 0.9)

                            if let enemyIndex = damageSystem.hitscanEnemy(from: player.position, angle: player.angle, world: world) {
                                // Enemy hit: apply damage and punchy hit sound.
                                world.markEnemyHit(at: enemyIndex, damage: 15)
                                SoundEffects.shared.playOneShot("punch", volume: 0.9)
                            } else if let propIndex = damageSystem.hitscanProp(from: player.position, angle: player.angle, world: world) {
                                world.markPropHit(at: propIndex)
                            }
                        }
                    case .plasma:
                        shotFlashFramesRemaining = 3
                        shakeTimer = shakeDuration

                        SoundEffects.shared.playOneShot("plasma", volume: 0.9)

                        if let enemyIndex = damageSystem.hitscanEnemy(from: player.position, angle: player.angle, world: world) {
                            world.markEnemyHit(at: enemyIndex, damage: 25)
                            SoundEffects.shared.playOneShot("punch", volume: 0.9)
                        } else if let propIndex = damageSystem.hitscanProp(from: player.position, angle: player.angle, world: world) {
                            world.markPropHit(at: propIndex)
                        }
                    }
                }

                let isMoving = length(player.velocity) > 0.01

                // Footstep sounds while moving
                if isMoving {
                    footstepTimer -= deltaTime
                    if footstepTimer <= 0 {
                        SoundEffects.shared.playOneShot("footstep", volume: 0.5)
                        footstepTimer = 0.45
                    }
                } else {
                    footstepTimer = 0
                }
                currentWeaponSpriteName = weaponSystem.update(
                    deltaTime: deltaTime,
                    fireRequested: input.fireRequested,
                    isMoving: isMoving,
                    hasPlasmaGun: player.hasPlasmaGun
                )

                input.consumeFrameInputs()
            } else {
                currentWeaponSpriteName = weaponSystem.update(
                    deltaTime: deltaTime,
                    fireRequested: false,
                    isMoving: false,
                    hasPlasmaGun: player.hasPlasmaGun
                )
            }

            world.applyPickupsIfNeeded(player: &player)
            let previousHealth = player.health
            world.updateProps(deltaTime: deltaTime)
            world.updateEnemies(deltaTime: deltaTime, player: &player)
            world.updateDoors(deltaTime: deltaTime)

            if isEndless {
                // If all enemies are dead, spawn the next wave.
                let alive = world.enemies.filter { $0.state != .dead }.count
                if alive == 0 {
                    currentWave += 1
                    world.spawnEndlessWave(wave: currentWave)
                    // Small reward: top up a bit of health and ammo each wave.
                    player.health = min(player.health + 10, player.maxHealth)
                    player.pistolAmmo += 10
                    if currentWave >= 2 {
                        player.hasPlasmaGun = true
                    }
                }
            }

            if player.health < previousHealth {
                // Player took damage this frame: trigger red damage flash and sound.
                damageFlashFramesRemaining = maxDamageFlashFrames
                SoundEffects.shared.playOneShot("take_damage", volume: 0.9)
            }

            if player.health <= 0, !hasTriggeredDeath {
                hasTriggeredDeath = true
                isGameActive = false
                onDeath?()
            }

            if !isEndless, !hasTriggeredVictory, player.health > 0, world.isPlayerAtExit(player.position) {
                hasTriggeredVictory = true
                onVictory?()
            }
        } else {
            // When paused (menus / loading / victory), keep weapon idle anim smooth but
            // skip world/player updates and all damage.
            currentWeaponSpriteName = weaponSystem.update(
                deltaTime: deltaTime,
                fireRequested: false,
                isMoving: false,
                hasPlasmaGun: player.hasPlasmaGun
            )
        }

        // Advance HUD animation timer (used for heartbeat sweep).
        hudTime += deltaTime

        // Screen shake timer.
        if shakeTimer > 0 {
            shakeTimer = max(0, shakeTimer - deltaTime)
        }

        updatePixelBuffer()
        uploadPixelBuffer(to: texture)

        let commandBuffer = commandQueue.makeCommandBuffer()
        let encoder = commandBuffer?.makeRenderCommandEncoder(descriptor: renderPassDescriptor)
        encoder?.setRenderPipelineState(pipelineState)
        encoder?.setFragmentTexture(texture, index: 0)
        encoder?.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder?.endEncoding()

        commandBuffer?.present(drawable)
        commandBuffer?.commit()
    }

    private func updatePixelBuffer() {
        FloorCaster.renderFloorAndCeiling(
            into: &pixelBuffer,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
            playerPosition: player.position,
            playerAngle: player.angle,
            world: world,
            textureManager: textureManager
        )

        let result = raycaster.castAllRays(from: player.position, angle: player.angle, in: world)
        for stripe in result.stripes {
            drawWallStripe(stripe)
        }

        SpriteRenderer.renderProps(
            world: world,
            player: player,
            textureManager: textureManager,
            into: &pixelBuffer,
            screenWidth: screenWidth,
            screenHeight: screenHeight
        )

        if shotFlashFramesRemaining > 0 {
            drawShotFlash()
            shotFlashFramesRemaining -= 1
        }

        if damageFlashFramesRemaining > 0 {
            drawDamageFlash()
            damageFlashFramesRemaining -= 1
        }

        // Crosshair (use enlarged variant briefly when firing).
        let crosshairName = shotFlashFramesRemaining > 0 ? "prop_crosshair1" : "prop_crosshair"
        drawCrosshair(named: crosshairName)

        drawWeapon(named: currentWeaponSpriteName)
        drawHUD()
    }

    private func uploadPixelBuffer(to texture: MTLTexture) {
        let region = MTLRegionMake2D(0, 0, screenWidth, screenHeight)
        let bytesPerRow = screenWidth * MemoryLayout<UInt32>.size
        pixelBuffer.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            texture.replace(
                region: region,
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: bytesPerRow
            )
        }
    }

    private func drawWallStripe(_ stripe: WallStripe) {
        let textureIndex = max(0, stripe.tileValue - 1)
        let texPixels = textureManager.wallTexturePixels(at: textureIndex)
        guard !texPixels.isEmpty else { return }
        let texSize = Constants.textureSize

        let x = stripe.screenX
        guard x >= 0 && x < screenWidth else { return }

        var startY = stripe.drawStart
        var endY = stripe.drawEnd
        if startY < 0 { startY = 0 }
        if endY >= screenHeight { endY = screenHeight - 1 }
        if startY > endY { return }

        let lineHeight = max(1, endY - startY + 1)

        for y in startY...endY {
            if y < 0 || y >= screenHeight { continue }

            let d = y - startY
            var texY = d * texSize / lineHeight
            if texY < 0 { texY = 0 }
            if texY >= texSize { texY = texSize - 1 }

            let texIndex = texY * texSize + stripe.textureX
            guard texIndex >= 0 && texIndex < texPixels.count else { continue }

            let color = texPixels[texIndex]
            let pixelIndex = y * screenWidth + x
            pixelBuffer[pixelIndex] = color
        }
    }

    private func darken(_ color: UInt32, factor: Float) -> UInt32 {
        let a = (color >> 24) & 0xFF
        let r = Float((color >> 16) & 0xFF) * factor
        let g = Float((color >> 8) & 0xFF) * factor
        let b = Float(color & 0xFF) * factor
        return (a << 24)
            | (UInt32(r) << 16)
            | (UInt32(g) << 8)
            | UInt32(b)
    }

    private func blendWithFog(_ color: UInt32, fogFactor: Float) -> UInt32 {
        let clamped = max(0.0, min(1.0, fogFactor))
        let a = (color >> 24) & 0xFF
        let r = Float((color >> 16) & 0xFF)
        let g = Float((color >> 8) & 0xFF)
        let b = Float(color & 0xFF)

        let rOut = r * (1.0 - clamped)
        let gOut = g * (1.0 - clamped)
        let bOut = b * (1.0 - clamped)

        return (a << 24)
            | (UInt32(rOut) << 16)
            | (UInt32(gOut) << 8)
            | UInt32(bOut)
    }

    private func blendRowColor(top: UInt32, bottom: UInt32, t: Float) -> UInt32 {
        let clamped = max(0.0, min(1.0, t))

        func components(_ c: UInt32) -> (UInt32, Float, Float, Float) {
            let a = (c >> 24) & 0xFF
            let r = Float((c >> 16) & 0xFF)
            let g = Float((c >> 8) & 0xFF)
            let b = Float(c & 0xFF)
            return (a, r, g, b)
        }

        let (aTop, rTop, gTop, bTop) = components(top)
        let (_, rBot, gBot, bBot) = components(bottom)

        let r = rTop * (1 - clamped) + rBot * clamped
        let g = gTop * (1 - clamped) + gBot * clamped
        let b = bTop * (1 - clamped) + bBot * clamped

        return (aTop << 24)
            | (UInt32(r) << 16)
            | (UInt32(g) << 8)
            | UInt32(b)
    }

    // MARK: - Weapon overlay

    private func drawWeapon(named spriteName: String) {
        guard let texPixels = textureManager.spritePixels(named: spriteName) else { return }
        let texSize = Constants.textureSize

        let weaponHeight = screenHeight / 2
        let weaponWidth = screenWidth / 2

        // Apply small screen-shake offsets when firing.
        var startX = (screenWidth - weaponWidth) / 2
        var startY = screenHeight - weaponHeight
        if shakeTimer > 0 {
            let t = shakeTimer / shakeDuration
            let sx = Int(sin(hudTime * 60) * shakeAmount * t)
            let sy = Int(cos(hudTime * 75) * shakeAmount * t)
            startX += sx
            startY += sy
        }
        let endX = startX + weaponWidth
        let endY = startY + weaponHeight

        for y in startY..<endY {
            let ty = (y - startY) * texSize / weaponHeight
            if ty < 0 || ty >= texSize { continue }

            for x in startX..<endX {
                let tx = (x - startX) * texSize / weaponWidth
                if tx < 0 || tx >= texSize { continue }

                let texIndex = ty * texSize + tx
                let color = texPixels[texIndex]

                if (color >> 24) & 0xFF == 0 { continue }

                let pixelIndex = y * screenWidth + x
                if pixelIndex >= 0 && pixelIndex < pixelBuffer.count {
                    pixelBuffer[pixelIndex] = color
                }
            }
        }
    }

    // MARK: - Crosshair

    private func drawCrosshair(named spriteName: String) {
        guard let texPixels = textureManager.spritePixels(named: spriteName) else { return }
        let texSize = Constants.textureSize

        // Slightly larger crosshair for clarity.
        let size = min(screenWidth, screenHeight) / 8
        let centerX = screenWidth / 2
        let centerY = screenHeight / 2
        let startX = centerX - size / 2
        let startY = centerY - size / 2
        let endX = startX + size
        let endY = startY + size

        for y in startY..<endY {
            if y < 0 || y >= screenHeight { continue }
            let ty = (y - startY) * texSize / size
            if ty < 0 || ty >= texSize { continue }

            for x in startX..<endX {
                if x < 0 || x >= screenWidth { continue }
                let tx = (x - startX) * texSize / size
                if tx < 0 || tx >= texSize { continue }

                let texIndex = ty * texSize + tx
                let color = texPixels[texIndex]
                if (color >> 24) & 0xFF == 0 { continue }

                let pixelIndex = y * screenWidth + x
                pixelBuffer[pixelIndex] = color
            }
        }
    }

    // MARK: - Shot flash

    private func drawShotFlash() {
        let cx = screenWidth / 2
        let cy = screenHeight / 2
        let flashColor: UInt32 = 0xFFFFFFFF

        for y in (cy - 6)...(cy + 6) {
            if y < 0 || y >= screenHeight { continue }
            for x in (cx - 1)...(cx + 1) {
                if x < 0 || x >= screenWidth { continue }
                let index = y * screenWidth + x
                pixelBuffer[index] = flashColor
            }
        }
    }

    // MARK: - Damage flash

    private func drawDamageFlash() {
        // Strong red tint over the whole scene (drawn before HUD, so HUD stays readable).
        for y in 0..<screenHeight {
            if y < 0 || y >= screenHeight { continue }
            for x in 0..<screenWidth {
                let idx = y * screenWidth + x
                let color = pixelBuffer[idx]
                let a = (color >> 24) & 0xFF
                let r = Float((color >> 16) & 0xFF)
                let g = Float((color >> 8) & 0xFF)
                let b = Float(color & 0xFF)

                let intensity = 0.6 * Float(damageFlashFramesRemaining) / Float(maxDamageFlashFrames)
                let rOut = min(255.0, r * (1.0 - intensity) + 255.0 * intensity)
                let gOut = g * (1.0 - intensity)
                let bOut = b * (1.0 - intensity)

                pixelBuffer[idx] = (a << 24)
                    | (UInt32(rOut) << 16)
                    | (UInt32(gOut) << 8)
                    | UInt32(bOut)
            }
        }
    }

    // MARK: - HUD

    private func drawHUD() {
        // Compact HUD bar at the top of the screen.
        let hudHeight = 28
        let hudTop = 0

        // Overall bluish metal background with a slight vertical gradient.
        for y in hudTop..<(hudTop + hudHeight) {
            if y < 0 || y >= screenHeight { continue }
            let rowFactor = Float(y - hudTop) / Float(max(1, hudHeight - 1))
            let baseColorTop: UInt32 = 0xFF2A3C5C // lighter blue
            let baseColorBottom: UInt32 = 0xFF182638 // darker blue
            let blended = blendRowColor(top: baseColorTop, bottom: baseColorBottom, t: rowFactor)

            for x in 0..<screenWidth {
                let idx = y * screenWidth + x
                pixelBuffer[idx] = blended
            }
        }

        // Layout: [ heartbeat monitor | weapon + ammo | empty ]
        let monitorWidth = Int(Float(screenWidth) * 0.35)
        let weaponPanelWidth = Int(Float(screenWidth) * 0.30)

        let monitorX = 0
        let weaponX = monitorX + monitorWidth

        // --- Heartbeat monitor (kept from previous UI) ---
        let monitorBg: UInt32 = 0xFF001020
        for y in (hudTop + 3)..<(hudTop + hudHeight - 3) {
            if y < 0 || y >= screenHeight { continue }
            for x in (monitorX + 4)..<(monitorX + monitorWidth - 4) {
                if x < 0 || x >= screenWidth { continue }
                let idx = y * screenWidth + x
                pixelBuffer[idx] = monitorBg
            }
        }
        let healthRatio = max(0.0, min(1.0, Float(player.health) / Float(player.maxHealth)))
        let lineColor: UInt32 = {
            let r = UInt32((1.0 - healthRatio) * 255.0)
            let g = UInt32(healthRatio * 255.0)
            return 0xFF000000 | (r << 16) | (g << 8)
        }()
        let monitorInnerWidth = monitorWidth - 8
        let monitorInnerHeight = hudHeight - 8
        let baseY = hudTop + 3 + monitorInnerHeight / 2
        let scrollSpeed: Float = 40.0
        let phase = Int(hudTime * scrollSpeed)
        for i in 0..<monitorInnerWidth {
            let x = monitorX + 4 + i
            if x < 0 || x >= screenWidth { continue }

            let pattern = (i + phase) % 16
            var offset = 0
            if pattern == 2 { offset = -2 }
            else if pattern == 3 { offset = -4 }
            else if pattern == 4 { offset = -6 }
            else if pattern == 5 { offset = -3 }
            else if pattern == 9 { offset = 1 }
            else if pattern == 10 { offset = 2 }

            let amplitudeScale = 0.4 + (1.0 - healthRatio) * 0.6
            let y = baseY + Int(Float(offset) * amplitudeScale)
            if y >= hudTop + 3 && y < hudTop + hudHeight - 3 && y >= 0 && y < screenHeight {
                let idx = y * screenWidth + x
                pixelBuffer[idx] = lineColor
            }
        }

        // Bold horizontal health bar under the monitor.
        let barMarginX = monitorX + 6
        let barEndX = monitorX + monitorWidth - 6
        let barWidth = max(1, barEndX - barMarginX)
        let barHeight = 4
        let barY = hudTop + hudHeight - barHeight - 2
        let filledWidth = Int(Float(barWidth) * healthRatio)
        for y in barY..<(barY + barHeight) {
            if y < 0 || y >= screenHeight { continue }
            for x in barMarginX..<barEndX {
                if x < 0 || x >= screenWidth { continue }
                let idx = y * screenWidth + x
                let isFilled = x - barMarginX < filledWidth
                pixelBuffer[idx] = isFilled ? 0xFFCC3322 : 0xFF550F10
            }
        }

        // --- Weapon + ammo panel ---
        let weaponPanelBg: UInt32 = 0xFF001848
        let weaponPanelRight = weaponX + weaponPanelWidth
        for y in (hudTop + 3)..<(hudTop + hudHeight - 3) {
            if y < 0 || y >= screenHeight { continue }
            for x in (weaponX + 4)..<(weaponPanelRight - 4) {
                if x < 0 || x >= screenWidth { continue }
                let idx = y * screenWidth + x
                pixelBuffer[idx] = weaponPanelBg
            }
        }

        // Draw small weapon icon on the left side of the panel.
        let iconName: String = {
            if currentWeaponSpriteName.contains("plasma") {
                return "wpn_plasma_idle1"
            } else if currentWeaponSpriteName.contains("shotgun") {
                return "wpn_shotgun_idle"
            } else {
                return "wpn_pistol_idle1"
            }
        }()
        if let iconPixels = textureManager.spritePixels(named: iconName) {
            let texSize = Constants.textureSize
            let iconSize = hudHeight - 8
            let iconStartX = weaponX + 8
            let iconStartY = hudTop + 4
            for y in iconStartY..<(iconStartY + iconSize) {
                if y < 0 || y >= screenHeight { continue }
                let ty = (y - iconStartY) * texSize / iconSize
                if ty < 0 || ty >= texSize { continue }
                for x in iconStartX..<(iconStartX + iconSize) {
                    if x < 0 || x >= screenWidth { continue }
                    let tx = (x - iconStartX) * texSize / iconSize
                    if tx < 0 || tx >= texSize { continue }
                    let texIndex = ty * texSize + tx
                    let color = iconPixels[texIndex]
                    if (color >> 24) & 0xFF == 0 { continue }
                    let idx = y * screenWidth + x
                    pixelBuffer[idx] = color
                }
            }
        }

        // Ammo number using digit sprites (hud_digit_0...hud_digit_9) near right edge of panel.
        let clampedAmmo = max(0, min(999, player.pistolAmmo))
        let ammoString = String(clampedAmmo)
        let digitWidth = 16
        let spacing = 2
        let textPixelWidth = ammoString.count * digitWidth + max(0, ammoString.count - 1) * spacing
        // Draw ammo count in the top-right corner of the screen.
        let ammoTextX = screenWidth - textPixelWidth - 8
        drawAmmoNumber(atX: ammoTextX, hudTop: hudTop, value: clampedAmmo)
    }

    // MARK: - Ammo digits

    private func drawAmmoNumber(atX startX: Int, hudTop: Int, value: Int) {
        let clamped = max(0, min(999, value))
        let text = String(clamped)
        // Larger on-screen digits for readability.
        let digitWidth = 20
        let digitHeight = 26
        let spacing = 2
        var xCursor = startX

        for ch in text {
            guard let d = ch.wholeNumberValue else { continue }
            let name = "hud_digit_\(d)"
            guard let pixels = textureManager.spritePixels(named: name) else {
                xCursor += digitWidth + spacing
                continue
            }
            let texSize = Constants.textureSize
            let startY = hudTop + 2
            let endY = startY + digitHeight

            for y in startY..<endY {
                if y < 0 || y >= screenHeight { continue }
                let ty = (y - startY) * texSize / digitHeight
                if ty < 0 || ty >= texSize { continue }

                for x in xCursor..<(xCursor + digitWidth) {
                    if x < 0 || x >= screenWidth { continue }
                    let tx = (x - xCursor) * texSize / digitWidth
                    if tx < 0 || tx >= texSize { continue }

                    let texIndex = ty * texSize + tx
                    let color = pixels[texIndex]
                    if (color >> 24) & 0xFF == 0 { continue }

                    let idx = y * screenWidth + x
                    pixelBuffer[idx] = color
                }
            }

            xCursor += digitWidth + spacing
        }
    }
}

