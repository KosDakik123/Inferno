import Foundation

struct PlayerStart: Codable {
    let x: Float
    let y: Float
    let angle: Float
}

struct TileCoord: Codable {
    let x: Int
    let y: Int
}

struct LevelEntity: Codable {
    let type: String
    let x: Float
    let y: Float
    let angle: Float?
}

/// LevelData loaded from JSON for each map.
struct LevelData: Codable {
    let name: String
    let episode: Int
    let level: Int
    let width: Int
    let height: Int
    let playerStart: PlayerStart
    let wallMap: [[Int]]
    let floorMap: [[Int]]?
    let entities: [LevelEntity]?
    let musicTrack: String?
}

