import Foundation

/// Loads level JSON from the app bundle (Levels/E{episode}M{level}.json).
class LevelLoader {
    static func loadLevel(episode: Int, level: Int) -> LevelData? {
        let name = "E\(episode)M\(level)"
        // Look anywhere in the main bundle (don't require a Levels/ subfolder),
        // so as long as E1M1.json is in the target's resources it will be found.
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            print("LevelLoader: \(name).json not found in app bundle resources.")
            return nil
        }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let levelData = try decoder.decode(LevelData.self, from: data)
            print("LevelLoader: loaded \(name) (\(levelData.width)x\(levelData.height)) from JSON.")
            return levelData
        } catch {
            print("LevelLoader: failed to decode \(name): \(error)")
            return nil
        }
    }
}

