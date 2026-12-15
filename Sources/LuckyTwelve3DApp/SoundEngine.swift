import AVFoundation
import Foundation

@MainActor
final class SoundEngine {
    static let shared = SoundEngine()

    private var sfxPlayers: [String: [AVAudioPlayer]] = [:]
    private var sfxCursors: [String: Int] = [:]
    private var musicPlayer: AVAudioPlayer?
    private var prepared = false
    private var musicRequested = false

    var isEnabled = true {
        didSet { applyEnabledState() }
    }

    private let effectNames = [
        "tick", "roll_tick", "stake_tick", "stake_max", "lamp_lock", "warm_lamp",
        "plunger", "lever_pull", "peg_1", "peg_2", "peg_3", "peg_4",
        "win_small", "win_big", "lose"
    ]

    private let baseGain: [String: Float] = [
        "tick": 0.30, "roll_tick": 0.42, "stake_tick": 0.35, "stake_max": 0.56,
        "lamp_lock": 0.66, "warm_lamp": 0.72, "plunger": 0.78, "lever_pull": 0.65,
        "peg_1": 0.48, "peg_2": 0.48, "peg_3": 0.48, "peg_4": 0.48,
        "win_small": 0.80, "win_big": 0.90, "lose": 0.56
    ]

    private init() {
        prepareIfNeeded()
    }

    private func resourceURL(named name: String) -> URL? {
        let bundle = Bundle.module
        return bundle.url(forResource: name, withExtension: "wav", subdirectory: "Sounds")
            ?? bundle.url(forResource: name, withExtension: "wav")
            ?? Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Sounds")
    }

    private func prepareIfNeeded() {
        guard !prepared else { return }
        prepared = true

        for name in effectNames {
            guard let url = resourceURL(named: name) else {
                NSLog("LuckyTwelve: missing sound %@", name)
                continue
            }
            var pool: [AVAudioPlayer] = []
            for _ in 0..<3 {
                if let player = try? AVAudioPlayer(contentsOf: url) {
                    player.prepareToPlay()
                    player.volume = 0
                    pool.append(player)
                }
            }
            if !pool.isEmpty {
                sfxPlayers[name] = pool
                sfxCursors[name] = 0
            }
        }

        if let url = resourceURL(named: "music"), let player = try? AVAudioPlayer(contentsOf: url) {
            player.numberOfLoops = -1
            player.volume = 0
            player.prepareToPlay()
            musicPlayer = player
        }
    }

    func play(_ name: String, gain: Float = 1.0) {
        prepareIfNeeded()
        guard isEnabled, let pool = sfxPlayers[name], !pool.isEmpty else { return }
        let cursor = sfxCursors[name] ?? 0
        let player = pool[cursor % pool.count]
        sfxCursors[name] = (cursor + 1) % pool.count
        player.stop()
        player.currentTime = 0
        player.volume = (baseGain[name] ?? 0.5) * gain
        player.play()
    }

    func startMusic() {
        prepareIfNeeded()
        musicRequested = true
        guard isEnabled, let player = musicPlayer else { return }
        if !player.isPlaying {
            player.currentTime = 0
            player.volume = 0.34
            player.play()
        }
    }

    func stopMusic() {
        musicRequested = false
        musicPlayer?.stop()
    }

    private func applyEnabledState() {
        if isEnabled {
            if musicRequested { startMusic() }
        } else {
            musicPlayer?.stop()
            for pool in sfxPlayers.values {
                for player in pool { player.stop() }
            }
        }
    }
}
