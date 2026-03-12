import AVFoundation

final class MusicPlayer {
    static let shared = MusicPlayer()

    private var player: AVAudioPlayer?

    private init() {}

    func play(trackName: String) {
        // Allow "Inferno", "Inferno.m4a", etc. Default to m4a for music.
        let nsName = trackName as NSString
        let base = nsName.deletingPathExtension
        let ext = nsName.pathExtension.isEmpty ? "m4a" : nsName.pathExtension

        // Avoid restarting the same track.
        if let current = player, current.isPlaying,
           current.url?.lastPathComponent == "\(base).\(ext)" {
            return
        }

        guard let url = Bundle.main.url(forResource: base, withExtension: ext) else {
            print("MusicPlayer: track \(base).\(ext) not found in bundle.")
            return
        }
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.numberOfLoops = -1
            updateVolume()
            player?.prepareToPlay()
            player?.play()
            print("MusicPlayer: playing \(trackName)")
        } catch {
            print("MusicPlayer: failed to play \(trackName): \(error)")
        }
    }

    func stop() {
        guard let player = player else { return }
        player.stop()
        self.player = nil
        print("MusicPlayer: stopped")
    }

    /// Apply the current music volume setting to the active player.
    func updateVolume() {
        player?.volume = GameSettings.shared.musicVolume
    }
}

