import AVFoundation

final class SoundEffects {
    static let shared = SoundEffects()
    private var players: [String: AVAudioPlayer] = [:]

    private init() {}

    func playOneShot(_ name: String, volume: Float = 1.0) {
        let key = "\(name)_\(UUID().uuidString)"

        // Allow calls like "gun_shot" or "gun_shot.mp3".
        let nsName = name as NSString
        let base = nsName.deletingPathExtension
        let ext = nsName.pathExtension.isEmpty ? "mp3" : nsName.pathExtension

        guard let url = Bundle.main.url(forResource: base, withExtension: ext) else {
            print("SFX: \(name) not found in bundle (looked for \(base).\(ext))")
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            // Apply global SFX volume plus per-call volume.
            player.volume = volume * GameSettings.shared.sfxVolume
            player.prepareToPlay()
            players[key] = player
            player.play()
            DispatchQueue.main.asyncAfter(deadline: .now() + player.duration) { [weak self] in
                self?.players[key] = nil
            }
        } catch {
            print("SFX: failed to play \(name): \(error)")
        }
    }
}

