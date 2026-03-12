import Foundation
import Combine

final class GameSettings: ObservableObject {
    static let shared = GameSettings()

    @Published var lookSensitivity: Float = 1.5  // default multiplier for turning
    @Published var musicVolume: Float = 0.6      // 0...1
    @Published var sfxVolume: Float = 0.6        // 0...1

    private init() {}
}

