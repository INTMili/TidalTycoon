import AVFoundation

/// Plays the short sound effects in TidalTycoon/Sounds (made by tools/make-sounds.py).
/// Uses the ambient audio category: the silent switch mutes it and the player's music keeps playing.
@MainActor
final class SoundPlayer {
    enum Effect: String, CaseIterable {
        case tap, buy, hire, milestone, surge, tide
    }

    var isEnabled = true

    /// A few players per effect so quick repeats overlap instead of cutting each other off.
    private var pools: [Effect: [AVAudioPlayer]] = [:]
    private var nextIndex: [Effect: Int] = [:]

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        for effect in Effect.allCases {
            guard let url = Bundle.main.url(forResource: effect.rawValue, withExtension: "wav") else { continue }
            pools[effect] = (0..<3).compactMap { _ in
                guard let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
                player.volume = 0.6
                player.prepareToPlay()
                return player
            }
        }
    }

    func play(_ effect: Effect) {
        guard isEnabled, let pool = pools[effect], !pool.isEmpty else { return }
        let index = nextIndex[effect, default: 0]
        nextIndex[effect] = (index + 1) % pool.count
        let player = pool[index]
        player.currentTime = 0
        player.play()
    }
}
