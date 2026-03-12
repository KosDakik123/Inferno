import simd

/// World state. For Phase 6 this wraps LevelData, but still has a built-in fallback map.
class World {
    private let levelIndex: Int
    private(set) var mapWidth: Int
    private(set) var mapHeight: Int
    private(set) var wallMap: [[Int]]
    private(set) var floorMap: [[Int]]?
    private(set) var playerStart: PlayerStart
    private(set) var musicTrack: String?

    // Doors and static props (sprites) – simple for now.
    private(set) var doors: [Door] = []
    private(set) var props: [Prop] = []
    private(set) var pickups: [Pickup] = []
    private(set) var enemies: [Enemy] = []

    /// Tiles that are NOT solid for collision/LOS even though their value > 0.
    /// 8 = exit marker (walkable), 9 = door (handled separately)
    private static let walkableTiles: Set<Int> = [8, 9]

    init(level: Int) {
        self.levelIndex = level

        if let data = LevelLoader.loadLevel(episode: 1, level: level) {
            mapWidth = data.width
            mapHeight = data.height
            wallMap = data.wallMap
            floorMap = data.floorMap
            playerStart = data.playerStart
            musicTrack = data.musicTrack
            print("World: using JSON level \(levelIndex) with size \(mapWidth)x\(mapHeight)")

            // Spawn doors, props, pickups, enemies based on this layout.
            doors = []
            props = []
            pickups = []
            enemies = []

            // Scan for door tiles (value 9) and create Door objects
            for y in 0..<mapHeight {
                for x in 0..<mapWidth {
                    if wallMap[y][x] == 9 {
                        doors.append(Door(tileX: x, tileY: y))
                    }
                }
            }

            // Place pentagram on exit tile and base decorations.
            // Pass hasJSONEntities so we skip hardcoded enemies/pickups.
            let hasJSONEntities = (data.entities != nil && !(data.entities!.isEmpty))
            setupMainLevelContent(center: SIMD2<Float>(playerStart.x, playerStart.y), skipHardcodedEntities: hasJSONEntities)

            // Apply JSON-defined entities (enemies, pickups, props) on top.
            if let entities = data.entities {
                spawnEntities(entities)
            }

            // DEBUG: Print all props to verify pentagram exists
            print("🔍 WORLD INIT COMPLETE — Total props: \(props.count), enemies: \(enemies.count), pickups: \(pickups.count)")
            for (i, prop) in props.enumerated() {
                if prop.spriteName.contains("pentagram") {
                    print("🔍 PROP[\(i)] = '\(prop.spriteName)' at (\(prop.position.x), \(prop.position.y)) isAlive=\(prop.isAlive)")
                }
            }
            let pentagramCount = props.filter { $0.spriteName.contains("pentagram") }.count
            if pentagramCount == 0 {
                print("🔴🔴🔴 NO PENTAGRAM IN PROPS LIST! Something is very wrong.")
            } else {
                print("🟢 Found \(pentagramCount) pentagram(s) in props list")
            }
        } else {
            // Fallback E1M1-style map so even without JSON we still get the full level layout.
            // 0 = empty, 1 = wall, 2 = variant wall, 9 = door, 8 = exit marker.
            mapWidth = 16
            mapHeight = 16
            wallMap = [
                [1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,2,0,1,0,0,0,0,0,1,0,2,0,0,1],
                [1,0,2,0,1,0,0,0,0,0,1,0,2,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,9,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
                [1,0,0,0,0,0,0,0,0,0,0,0,0,8,0,1],
                [1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1]
            ]

            // Player starts in the southern part of the map, facing north into the level.
            playerStart = PlayerStart(x: 3.5, y: 12.5, angle: -.pi / 2)
            print("World: using built-in fallback layout for level \(levelIndex)")
            // Scan for door tiles (value 9) and create Door objects
            for y in 0..<mapHeight {
                for x in 0..<mapWidth {
                    if wallMap[y][x] == 9 {
                        doors.append(Door(tileX: x, tileY: y))
                    }
                }
            }

            let center = SIMD2<Float>(playerStart.x, playerStart.y)
            setupMainLevelContent(center: center, skipHardcodedEntities: false)
        }
    }

    /// Spawn an endless-mode wave of enemies at random walkable tiles.
    func spawnEndlessWave(wave: Int) {
        // Simple scaling: more enemies each wave, demons every 5th wave.
        let baseCount = 4 + wave * 2
        var spawnPositions: [SIMD2<Float>] = []
        for y in 1..<(mapHeight - 1) {
            for x in 1..<(mapWidth - 1) {
                if wallMap[y][x] == 0 {
                    spawnPositions.append(SIMD2<Float>(Float(x) + 0.5, Float(y) + 0.5))
                }
            }
        }
        guard !spawnPositions.isEmpty else { return }

        for i in 0..<baseCount {
            let idx = Int.random(in: 0..<spawnPositions.count)
            let pos = spawnPositions[idx]
            let kind: EnemyKind
            if wave % 5 == 0 && i < 3 {
                kind = .demon
            } else {
                kind = .zombie
            }
            enemies.append(Enemy(position: pos, kind: kind))
        }
    }

    func floorType(atTileX x: Int, y: Int) -> Int {
        guard let floorMap else { return 0 }
        if y < 0 || y >= floorMap.count { return 0 }
        if x < 0 || x >= floorMap[y].count { return 0 }
        return floorMap[y][x]
    }

    private func spawnEntities(_ entities: [LevelEntity]) {
        for entity in entities {
            let pos = SIMD2<Float>(entity.x, entity.y)

            switch entity.type {
            case "zombie":
                enemies.append(Enemy(position: pos, kind: .zombie))

            case "imp", "demon":
                enemies.append(Enemy(position: pos, kind: .demon))

            case "pick_health_small":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .healthSmall,
                        spriteName: "pick_health_cross"
                    )
                )

            case "pick_health_large":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .healthLarge,
                        spriteName: "pick_health_cross"
                    )
                )

            case "pick_health_super":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .healthLarge,
                        spriteName: "pick_health_cross"
                    )
                )

            case "pick_ammo_clip", "pick_ammo_box":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .ammo,
                        spriteName: "pick_ammo_box"
                    )
                )

            case "pick_ammo_shells", "pick_ammo_shellbox":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .ammo,
                        spriteName: "pick_ammo_box"
                    )
                )

            case "pick_plasma":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .plasmaGun,
                        spriteName: "prop_plasma"
                    )
                )

            case "pick_shotgun":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .shotgunGun,
                        spriteName: "prop_shotgun"
                    )
                )

            case "pick_chaingun":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .ammo,
                        spriteName: "pick_ammo_box"
                    )
                )

            case "pick_armor_green":
                pickups.append(
                    Pickup(
                        position: pos,
                        type: .healthLarge,
                        spriteName: "pick_health_cross"
                    )
                )

            case "prop_barrel":
                let barrelSprites = ["prop_barrel_explode1", "prop_barrel_explode2", "prop_barrel_explode3"]
                props.append(
                    Prop(
                        position: pos,
                        spriteName: "prop_barrel",
                        isAlive: true,
                        explosionSprites: barrelSprites,
                        isExploding: false,
                        explosionFrame: 0,
                        explosionTimer: 0
                    )
                )

            case "prop_lamp_tall":
                props.append(Prop(position: pos, spriteName: "prop_lamp_tall"))

            case "prop_lamp_short":
                props.append(Prop(position: pos, spriteName: "prop_lamp_short"))

            case "prop_crate_large":
                props.append(Prop(position: pos, spriteName: "prop_crate_large"))

            case "prop_crate_small":
                props.append(Prop(position: pos, spriteName: "prop_crate_small"))

            case "prop_chair":
                props.append(Prop(position: pos, spriteName: "prop_chair"))

            case "prop_bed_bunk":
                props.append(Prop(position: pos, spriteName: "prop_bed_bunk"))

            case "prop_locker":
                props.append(Prop(position: pos, spriteName: "prop_locker"))

            case "prop_corpse_floor":
                props.append(Prop(position: pos, spriteName: "prop_corpse_floor"))

            case "prop_corpse_hang":
                props.append(Prop(position: pos, spriteName: "prop_corpse_hang"))

            case "prop_corpse_impaled":
                props.append(Prop(position: pos, spriteName: "prop_corpse_impaled"))

            case "prop_skull_pile":
                props.append(Prop(position: pos, spriteName: "prop_skull_pile"))

            case "prop_blood_pool":
                props.append(Prop(position: pos, spriteName: "prop_blood_pool"))

            case "prop_gore_pile":
                props.append(Prop(position: pos, spriteName: "prop_gore_pile"))

            case "prop_tech_column":
                props.append(Prop(position: pos, spriteName: "prop_tech_column"))

            case "prop_candelabra":
                props.append(Prop(position: pos, spriteName: "prop_candelabra"))

            case "prop_pentagram":
                props.append(Prop(position: pos, spriteName: "prop_pentagram"))

            case "prop_terminal_small":
                props.append(Prop(position: pos, spriteName: "prop_terminal_small"))

            default:
                print("World: unknown entity type '\(entity.type)' at (\(entity.x), \(entity.y))")
                break
            }
        }
    }

    func doorAt(x: Int, y: Int) -> Door? {
        doors.first { $0.tileX == x && $0.tileY == y }
    }

    func updateDoors(deltaTime dt: Float) {
        for door in doors {
            door.update(deltaTime: dt)
        }
    }

    func applyPickupsIfNeeded(player: inout Player) {
        for i in pickups.indices {
            if pickups[i].collected { continue }
            let dist = simd_distance(player.position, pickups[i].position)
            if dist < Constants.pickupRadius {
                pickups[i].apply(to: &player)
            }
        }
    }

    func updateProps(deltaTime dt: Float) {
        // Advance explosion animations and remove finished ones.
        for i in props.indices {
            guard props[i].isExploding, let sprites = props[i].explosionSprites, !sprites.isEmpty else { continue }
            props[i].explosionTimer += dt

            let frameDuration: Float = 0.1
            let newFrame = Int(props[i].explosionTimer / frameDuration)
            if newFrame >= sprites.count {
                // Explosion finished
                props[i].isAlive = false
                props[i].isExploding = false
            } else if newFrame != props[i].explosionFrame {
                props[i].explosionFrame = newFrame
                props[i].spriteName = sprites[newFrame]
            }
        }
    }

    func markPropHit(at index: Int) {
        guard props.indices.contains(index) else { return }

        // If the prop has an explosion sequence, start it; otherwise just remove it.
        if let sprites = props[index].explosionSprites, !sprites.isEmpty {
            props[index].isExploding = true
            props[index].explosionFrame = 0
            props[index].explosionTimer = 0
            props[index].spriteName = sprites[0]
        } else {
            props[index].isAlive = false
        }
    }

    func updateEnemies(deltaTime dt: Float, player: inout Player) {
        for i in enemies.indices {
            enemies[i] = enemies[i].updated(deltaTime: dt, player: &player, world: self)
        }
    }

    /// Check if a tile is solid for collision purposes.
    /// Tiles 0 (empty), 8 (exit), and 9 (door, handled separately) are walkable.
    func isTileSolid(_ tileValue: Int) -> Bool {
        if tileValue == 0 { return false }
        if World.walkableTiles.contains(tileValue) { return false }
        return true
    }

    /// Simple solidity test for enemies and general collision.
    func isSolid(at position: SIMD2<Float>) -> Bool {
        let tileX = Int(floor(position.x))
        let tileY = Int(floor(position.y))
        if tileX < 0 || tileX >= mapWidth || tileY < 0 || tileY >= mapHeight {
            return true
        }
        let tileValue = wallMap[tileY][tileX]

        // Tile 8 (exit) is always walkable
        // Tile 9 (door) is walkable if the door is open
        if tileValue == 8 { return false }
        if tileValue == 9 {
            if let door = doorAt(x: tileX, y: tileY), door.openAmount > 0.8 {
                return false
            }
            return true
        }

        return tileValue > 0
    }

    func markEnemyHit(at index: Int, damage: Int) {
        guard enemies.indices.contains(index) else { return }
        enemies[index].health -= damage

        if enemies[index].health > 0 {
            // Enter pain state
            enemies[index].state = .pain
            enemies[index].animationTimer = 0
            enemies[index].painTimer = 0.3
        } else {
            // Start dying sequence
            enemies[index].health = 0
            enemies[index].state = .dying
            enemies[index].animationTimer = 0
            enemies[index].dyingTimer = 0.6
        }
    }

    // Simple "exit" region: prefer a special tile (8) in the map; fall back to a spot in front of the player.
    private var exitPosition: SIMD2<Float> {
        for y in 0..<mapHeight {
            for x in 0..<mapWidth {
                if wallMap[y][x] == 8 {
                    print("🟢 EXIT TILE FOUND at wallMap[\(y)][\(x)] → world pos (\(Float(x) + 0.5), \(Float(y) + 0.5))")
                    return SIMD2<Float>(Float(x) + 0.5, Float(y) + 0.5)
                }
            }
        }
        print("🔴 EXIT TILE (8) NOT FOUND IN WALLMAP! Falling back to playerStart offset.")
        return SIMD2<Float>(playerStart.x, playerStart.y - 6.0)
    }

    // DEBUG: temporary override so the test pentagram near spawn also triggers exit
    private var debugExitPosition: SIMD2<Float>?

    func isPlayerAtExit(_ position: SIMD2<Float>) -> Bool {
        // Check real exit (tile 8)
        if simd_distance(position, exitPosition) < 0.6 {
            return true
        }
        // Check debug test exit
        if let debugPos = debugExitPosition, simd_distance(position, debugPos) < 0.6 {
            print("⭐ PLAYER HIT DEBUG EXIT at (\(debugPos.x), \(debugPos.y))")
            return true
        }
        return false
    }

    /// Simple line-of-sight check between two positions, blocked by solid wall tiles.
    /// Tile 8 (exit) and open doors do NOT block line of sight.
    func hasLineOfSight(from start: SIMD2<Float>, to target: SIMD2<Float>) -> Bool {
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

            if tileX < 0 || tileX >= mapWidth || tileY < 0 || tileY >= mapHeight {
                return false
            }

            let tileValue = wallMap[tileY][tileX]

            // Skip walkable special tiles
            if tileValue == 0 || tileValue == 8 { continue }

            // Doors: only block if closed
            if tileValue == 9 {
                if let door = doorAt(x: tileX, y: tileY), door.openAmount > 0.8 {
                    continue
                }
                return false
            }

            // Any other non-zero tile is a wall
            if tileValue > 0 {
                return false
            }
        }

        return true
    }

    // MARK: - Content builders

    /// Older small tutorial layout used when no JSON level is found.
    private func setupTutorialContent(center: SIMD2<Float>) {
        // Interior room props around spawn
        props.append(Prop(position: center, spriteName: "prop_pentagram"))
        props.append(Prop(position: center + SIMD2(-0.8, 0.0), spriteName: "prop_lamp_short"))
        props.append(Prop(position: center + SIMD2(0.8, 0.0), spriteName: "prop_lamp_tall"))

        // Corpses near the back wall inside
        props.append(Prop(position: center + SIMD2(-0.5, 0.8), spriteName: "prop_corpse_floor"))
        props.append(Prop(position: center + SIMD2(0.7, 0.9), spriteName: "prop_corpse_impaled"))

        // Outside yard props (north of the building, beyond the door)
        let outsideBase = SIMD2<Float>(playerStart.x, playerStart.y - 3.0)
        props.append(Prop(position: outsideBase + SIMD2(-1.0, -1.0), spriteName: "prop_skull_pile"))
        props.append(Prop(position: outsideBase + SIMD2(1.0, -1.2), spriteName: "prop_corpse_hang"))

        // Explosive barrel in the yard for shooting test
        props.append(
            Prop(
                position: outsideBase + SIMD2(0.0, -0.5),
                spriteName: "prop_barrel",
                isAlive: true,
                explosionSprites: ["prop_barrel_explode1", "prop_barrel_explode2", "prop_barrel_explode3"],
                isExploding: false,
                explosionFrame: 0,
                explosionTimer: 0
            )
        )

        // A single test health pickup directly in front of player
        pickups.append(
            Pickup(
                position: center + SIMD2(0.0, -0.8),
                type: .healthLarge,
                spriteName: "pick_health_cross"
            )
        )

        // Multiple zombies in and around the yard so they are easy to find
        let outsideBase2 = SIMD2<Float>(playerStart.x, playerStart.y - 3.0)
        enemies.append(Enemy(position: center + SIMD2(1.0, -1.0)))
        enemies.append(Enemy(position: outsideBase2 + SIMD2(0.0, -1.5)))
        enemies.append(Enemy(position: outsideBase2 + SIMD2(-1.5, -1.0)))
        enemies.append(Enemy(position: outsideBase2 + SIMD2(1.5, -1.0)))
    }

    /// Main level content: decorations around spawn + exit pentagram.
    /// When `skipHardcodedEntities` is true, only places decorations and the pentagram,
    /// NOT hardcoded enemies/pickups (because JSON entities will handle those).
    private func setupMainLevelContent(center: SIMD2<Float>, skipHardcodedEntities: Bool = false) {
        // Spawn room decoration around player (no exit pentagram here, just lights and gore).
        props.append(Prop(position: center + SIMD2(-0.8, 0.0), spriteName: "prop_lamp_short"))
        props.append(Prop(position: center + SIMD2(0.8, 0.0), spriteName: "prop_lamp_tall"))
        props.append(Prop(position: center + SIMD2(0.0, 0.9), spriteName: "prop_corpse_floor"))

        // ===== DEBUG: Test pentagram at player start to test level exit =====
        // Placing the REAL exit pentagram right next to spawn so you can walk into it
        let testPos = SIMD2<Float>(center.x + 1.5, center.y)
        props.append(Prop(position: testPos, spriteName: "prop_pentagram"))
        debugExitPosition = testPos
        print("⭐ DEBUG TEST PENTAGRAM at (\(testPos.x), \(testPos.y)) — walk into it to test level transition")

        // Extra props near the exit area to draw the eye.
        let exitPos = exitPosition
        print("⭐ PENTAGRAM: exitPosition = (\(exitPos.x), \(exitPos.y))")
        print("⭐ PENTAGRAM: playerStart = (\(playerStart.x), \(playerStart.y))")
        print("⭐ PENTAGRAM: mapSize = \(mapWidth)x\(mapHeight)")

        props.append(Prop(position: exitPos + SIMD2<Float>(-0.8, 0.0), spriteName: "prop_lamp_short"))
        props.append(Prop(position: exitPos + SIMD2<Float>(0.8, 0.0), spriteName: "prop_lamp_short"))
        // Pentagram sits exactly on the exit tile: stepping into it triggers level complete.
        props.append(Prop(position: exitPos, spriteName: "prop_pentagram"))
        print("⭐ PENTAGRAM spawned at exit position (\(exitPos.x), \(exitPos.y))")
        print("⭐ Total props after pentagram: \(props.count)")

        // If JSON entities exist, skip all hardcoded enemies, pickups, and level-specific props.
        // The JSON handles everything.
        if skipHardcodedEntities {
            return
        }

        // ---- Everything below only runs for fallback/legacy levels without JSON entities ----

        if levelIndex == 1 {
            // Bedroom-style room on the upper left wing.
            props.append(Prop(position: SIMD2<Float>(6.5, 9.5), spriteName: "prop_bed_bunk"))
            props.append(Prop(position: SIMD2<Float>(7.5, 9.0), spriteName: "prop_crate_small"))
            props.append(Prop(position: SIMD2<Float>(5.5, 9.0), spriteName: "prop_lamp_short"))

            // Small office with chair and crate.
            props.append(Prop(position: SIMD2<Float>(10.5, 9.5), spriteName: "prop_chair"))
            props.append(Prop(position: SIMD2<Float>(11.5, 9.0), spriteName: "prop_crate_large"))

            // Courtyard center area (fake open-air): grass floor in floorMap, decorate with lamps.
            props.append(Prop(position: SIMD2<Float>(16.5, 12.5), spriteName: "prop_lamp_tall"))
            props.append(Prop(position: SIMD2<Float>(14.5, 13.0), spriteName: "prop_crate_small"))
            props.append(Prop(position: SIMD2<Float>(18.5, 13.0), spriteName: "prop_crate_small"))
        }

        // Small control panels along interior walls.
        props.append(Prop(position: SIMD2<Float>(5.5, 12.5), spriteName: "prop_terminal_small"))
        props.append(Prop(position: SIMD2<Float>(7.5, 12.5), spriteName: "prop_terminal_small"))

        // Corridor leading toward the door: a few lights and a hanging corpse.
        props.append(Prop(position: SIMD2<Float>(3.5, 10.5), spriteName: "prop_lamp_short"))
        props.append(Prop(position: SIMD2<Float>(4.5, 9.5), spriteName: "prop_corpse_hang"))

        // Outside yard (north of the door at tile (4,8)).
        let yardCenter = SIMD2<Float>(4.5, 6.5)

        // Barrels as cover.
        let barrelExplosionSprites = ["prop_barrel_explode1", "prop_barrel_explode2", "prop_barrel_explode3"]
        props.append(
            Prop(
                position: SIMD2<Float>(3.5, 7.5),
                spriteName: "prop_barrel",
                isAlive: true,
                explosionSprites: barrelExplosionSprites,
                isExploding: false,
                explosionFrame: 0,
                explosionTimer: 0
            )
        )
        props.append(
            Prop(
                position: SIMD2<Float>(5.5, 7.5),
                spriteName: "prop_barrel",
                isAlive: true,
                explosionSprites: barrelExplosionSprites,
                isExploding: false,
                explosionFrame: 0,
                explosionTimer: 0
            )
        )
        props.append(
            Prop(
                position: SIMD2<Float>(yardCenter.x + 2.0, yardCenter.y),
                spriteName: "prop_barrel",
                isAlive: true,
                explosionSprites: barrelExplosionSprites,
                isExploding: false,
                explosionFrame: 0,
                explosionTimer: 0
            )
        )

        // Gore and decoration in the yard.
        props.append(Prop(position: SIMD2<Float>(yardCenter.x - 1.5, yardCenter.y - 0.5), spriteName: "prop_skull_pile"))
        props.append(Prop(position: SIMD2<Float>(yardCenter.x + 1.5, yardCenter.y - 0.7), spriteName: "prop_corpse_impaled"))

        // Pickups: health and ammo along the way.
        pickups.append(
            Pickup(
                position: center + SIMD2(0.0, -0.8),
                type: .healthLarge,
                spriteName: "pick_health_cross"
            )
        )
        pickups.append(
            Pickup(
                position: SIMD2<Float>(4.5, 11.5),
                type: .healthLarge,
                spriteName: "pick_health_cross"
            )
        )
        pickups.append(
            Pickup(
                position: SIMD2<Float>(yardCenter.x, yardCenter.y - 1.0),
                type: .ammo,
                spriteName: "pick_ammo_box"
            )
        )

        // Level 2: place plasma gun pickup somewhere deep in the maze.
        if levelIndex == 2 {
            pickups.append(
                Pickup(
                    position: SIMD2<Float>(8.5, 7.5),
                    type: .plasmaGun,
                    spriteName: "wpn_plasma_idle"
                )
            )
        }

        // Enemies: mix of zombies and demons.
        enemies.append(Enemy(position: SIMD2<Float>(3.5, 9.5), kind: .zombie))
        enemies.append(Enemy(position: SIMD2<Float>(4.5, 9.5), kind: .zombie))

        // Yard group: regular zombies.
        enemies.append(Enemy(position: SIMD2<Float>(yardCenter.x - 1.0, yardCenter.y), kind: .zombie))
        enemies.append(Enemy(position: SIMD2<Float>(yardCenter.x + 1.2, yardCenter.y), kind: .zombie))

        // Elite demons in the yard and near the exit.
        enemies.append(Enemy(position: SIMD2<Float>(yardCenter.x, yardCenter.y - 1.5), kind: .demon))
        enemies.append(Enemy(position: exitPos + SIMD2<Float>(-1.4, -0.7), kind: .demon))
        enemies.append(Enemy(position: exitPos + SIMD2<Float>(1.4, -0.7), kind: .demon))
    }
}
