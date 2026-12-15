import AppKit
import Combine
import Foundation
import LuckyTwelveCore
import SwiftUI

enum GamePhase: String {
    case ready, rolling, staking, armed, flight, result
}

struct ActiveFlight: Identifiable {
    let id: UUID
    let shot: BoardShot
    let startedAt: Date

    func elapsed(at date: Date) -> Double {
        max(0, date.timeIntervalSince(startedAt))
    }
}

struct GameSaveStore {
    let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
            return
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let directory = base.appendingPathComponent("LuckyTwelve", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("save.json")
    }

    func load() -> SavedGame? {
        guard let data = try? Data(contentsOf: fileURL),
              let game = try? JSONDecoder().decode(SavedGame.self, from: data),
              game.balance >= 0,
              game.nextRound >= 1,
              game.lossStreak >= 0,
              game.stats.played >= 0 else { return nil }
        return game
    }

    func save(_ game: SavedGame) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(game)
        try data.write(to: fileURL, options: .atomic)
    }
}

@MainActor
final class GameStore: ObservableObject {
    let sound: SoundEngine
    private let saveStore: GameSaveStore

    @Published private(set) var game: SavedGame
    @Published private(set) var phase: GamePhase = .ready
    @Published private(set) var wager: Int = 0
    @Published private(set) var multiplier: Int?
    @Published private(set) var litLanes: Set<Int> = []
    @Published private(set) var usedWarmLamp = false
    @Published private(set) var rollStart: Date?
    @Published private(set) var rollIndex = 0
    @Published private(set) var chargeStartedAt: Date?
    @Published private(set) var shotPower: Double = 0
    @Published private(set) var currentFlight: ActiveFlight?
    @Published private(set) var outcome: RoundOutcome?
    @Published private(set) var isResultAnimating = false
    @Published var isHelpPresented = false
    @Published private(set) var soundOn: Bool

    private var sweepTask: Task<Void, Never>?
    private var flightTask: Task<Void, Never>?
    private var warmSoundTask: Task<Void, Never>?
    private var resultEffectTask: Task<Void, Never>?
    private var lastPrimaryAction = Date.distantPast
    private var didStartAudio = false
    static let chargeFullDuration: TimeInterval = 1.4

    convenience init(saveStore: GameSaveStore = GameSaveStore()) {
        self.init(saveStore: saveStore, sound: SoundEngine.shared)
    }

    init(saveStore: GameSaveStore, sound: SoundEngine) {
        self.saveStore = saveStore
        self.sound = sound
        let loaded = saveStore.load() ?? SavedGame.fresh
        self.game = loaded
        let storedSound = UserDefaults.standard.object(forKey: "LuckyTwelve.soundOn") as? Bool
        self.soundOn = storedSound ?? true
        self.sound.isEnabled = storedSound ?? true
        if saveStore.load() == nil {
            try? saveStore.save(loaded)
        }
    }

    deinit {
        sweepTask?.cancel()
        flightTask?.cancel()
        warmSoundTask?.cancel()
        resultEffectTask?.cancel()
    }

    // MARK: - Derived state

    var balance: Int { game.balance }
    var nextRound: Int { game.nextRound }
    var lossStreak: Int { game.lossStreak }
    var stats: PlayerStats { game.stats }
    var history: [RoundHistoryEntry] { game.history }
    var warmLampActive: Bool { RoundRules.hasWarmLamp(lossStreak: game.lossStreak) }
    var isCharging: Bool { chargeStartedAt != nil }

    var displayRound: Int {
        if phase == .result, let outcome { return outcome.round }
        return game.nextRound
    }

    var candidateMultiplier: Int {
        RoundRules.multiplierOptions[min(max(rollIndex, 0), 4)]
    }

    var possiblePayout: Int {
        (multiplier ?? 0) * wager
    }

    var canTopUp: Bool {
        phase == .ready || phase == .result
    }

    func lightCountRange(for option: Int) -> ClosedRange<Int> {
        if let multiplier, multiplier == option, phase != .rolling, !litLanes.isEmpty || phase == .result {
            return litLanes.count...litLanes.count
        }
        return RoundRules.lightCountRange(for: option, lossStreak: lossStreak)
    }

    func chargePower(at date: Date) -> Double {
        guard let chargeStartedAt else { return 0 }
        return min(1, max(0, date.timeIntervalSince(chargeStartedAt) / Self.chargeFullDuration))
    }

    // MARK: - Round actions

    func primaryAction() {
        let now = Date()
        if now.timeIntervalSince(lastPrimaryAction) < 0.18 { return }
        lastPrimaryAction = now

        switch phase {
        case .ready:
            if game.balance < RoundRules.baseBet {
                topUpAndStart()
            } else {
                startRound()
            }
        case .rolling:
            stopRoll()
        case .staking:
            lockWager()
        case .armed:
            // The armed stage uses hold/release input (Space down/up or the charge
            // control), so a plain tap must not bypass the player's power choice.
            break
        case .flight:
            break
        case .result:
            playAgain()
        }
    }

    func startRound() {
        guard phase == .ready, game.balance >= RoundRules.baseBet else { return }
        game.balance -= RoundRules.baseBet
        wager = RoundRules.baseBet
        multiplier = nil
        litLanes = []
        outcome = nil
        currentFlight = nil
        chargeStartedAt = nil
        shotPower = 0
        usedWarmLamp = warmLampActive
        rollStart = Date()
        rollIndex = 0
        phase = .rolling
        sound.play("lever_pull")
        haptic(.alignment)
        beginSweepLoop()
    }

    func stopRoll() {
        guard phase == .rolling else { return }
        // Lock exactly the tile the player just saw; timer latency must not hand
        // them a multiplier that was not on screen when they reacted.
        let index = min(max(rollIndex, 0), 4)
        let chosen = RoundRules.multiplierOptions[index]
        var rng = SystemRandomNumberGenerator()
        let count = RoundRules.randomLitCount(for: chosen, lossStreak: lossStreak, using: &rng)
        let lanes = RoundRules.randomLitLanes(count: count, using: &rng)

        stopSweepLoop()
        rollIndex = index
        rollStart = nil
        multiplier = chosen
        litLanes = lanes
        phase = .staking
        sound.play("lamp_lock")
        haptic(.generic)
    }

    func adjustWager(by delta: Int) {
        guard phase == .staking else { return }
        if delta > 0 {
            let ceiling = min(RoundRules.maxBet, wager + game.balance)
            let target = min(ceiling, wager + delta)
            let actual = target - wager
            guard actual > 0 else { return }
            wager = target
            game.balance -= actual
            sound.play(target == RoundRules.maxBet ? "stake_max" : "stake_tick")
            haptic(.alignment)
        } else {
            let target = max(RoundRules.baseBet, wager + delta)
            let actual = wager - target
            guard actual > 0 else { return }
            wager = target
            game.balance += actual
            sound.play("stake_tick", gain: 0.65)
        }
    }

    func maxWager() {
        guard phase == .staking else { return }
        adjustWager(by: RoundRules.maxBet)
    }

    func resetWagerToBase() {
        guard phase == .staking else { return }
        adjustWager(by: RoundRules.baseBet - wager)
    }

    func lockWager() {
        guard phase == .staking, multiplier != nil else { return }
        phase = .armed
        sound.play("tick")
        haptic(.alignment)
    }

    func returnToStaking() {
        guard phase == .armed else { return }
        chargeStartedAt = nil
        phase = .staking
        sound.play("tick")
    }

    func beginCharge() {
        guard phase == .armed, chargeStartedAt == nil else { return }
        chargeStartedAt = Date()
        sound.play("tick", gain: 0.8)
        haptic(.alignment)
    }

    func releaseCharge() {
        guard phase == .armed, let chargeStartedAt else { return }
        let power = max(0.06, min(1, Date().timeIntervalSince(chargeStartedAt) / Self.chargeFullDuration))
        self.chargeStartedAt = nil
        launch(power: power)
    }

    func cancelCharge() {
        chargeStartedAt = nil
    }

    func launch(power: Double) {
        guard phase == .armed, multiplier != nil, chargeStartedAt == nil else { return }
        let clampedPower = min(1, max(0, power))
        shotPower = clampedPower
        let seed = UInt64.random(in: UInt64.min...UInt64.max)
        let shot = BoardSimulator.simulate(seed: seed, power: clampedPower)
        let flight = ActiveFlight(id: UUID(), shot: shot, startedAt: Date())
        currentFlight = flight
        phase = .flight
        sound.play("plunger")
        scheduleFlight(flight)
    }

    func playAgain() {
        guard phase == .result else { return }
        resetActiveRound()
        if game.balance < RoundRules.baseBet {
            game.balance += SavedGame.topUpAmount
            persist()
        }
        if game.balance >= RoundRules.baseBet {
            startRound()
        }
    }

    func claimTopUp() {
        guard canTopUp else { return }
        game.balance += SavedGame.topUpAmount
        persist()
        sound.play("stake_max", gain: 0.75)
    }

    func topUpAndStart() {
        guard phase == .ready else { return }
        if game.balance < RoundRules.baseBet {
            game.balance += SavedGame.topUpAmount
            persist()
        }
        if game.balance >= RoundRules.baseBet { startRound() }
    }

    func resetGame() {
        sweepTask?.cancel()
        flightTask?.cancel()
        warmSoundTask?.cancel()
        resultEffectTask?.cancel()
        sweepTask = nil
        flightTask = nil
        warmSoundTask = nil
        resultEffectTask = nil
        isResultAnimating = false
        phase = .ready
        wager = 0
        multiplier = nil
        litLanes = []
        usedWarmLamp = false
        rollStart = nil
        rollIndex = 0
        chargeStartedAt = nil
        shotPower = 0
        currentFlight = nil
        outcome = nil
        game = .fresh
        persist()
    }

    func toggleSound() {
        soundOn.toggle()
        sound.isEnabled = soundOn
        UserDefaults.standard.set(soundOn, forKey: "LuckyTwelve.soundOn")
        if soundOn { sound.startMusic() } else { sound.stopMusic() }
    }

    func startAmbientAudio() {
        guard !didStartAudio else { return }
        didStartAudio = true
        if soundOn { sound.startMusic() }
    }

    // MARK: - Flight scheduling

    private func beginSweepLoop() {
        stopSweepLoop()
        sweepTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 8_000_000)
                if Task.isCancelled { break }
                guard let self, self.phase == .rolling, let rollStart = self.rollStart else { break }
                let elapsed = Date().timeIntervalSince(rollStart)
                let nextIndex = RoundRules.sweepIndex(at: elapsed)
                if nextIndex != self.rollIndex {
                    self.rollIndex = nextIndex
                    self.sound.play("roll_tick", gain: 0.55)
                }
            }
        }
    }

    private func stopSweepLoop() {
        sweepTask?.cancel()
        sweepTask = nil
    }

    private func scheduleFlight(_ flight: ActiveFlight) {
        flightTask?.cancel()
        flightTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let start = flight.startedAt
            for hit in flight.shot.hits {
                let delay = start.addingTimeInterval(hit.time).timeIntervalSinceNow
                if delay > 0 {
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
                if Task.isCancelled { return }
                guard self.currentFlight?.id == flight.id, self.phase == .flight else { return }
                self.sound.play("peg_\(hit.pegIndex % 4 + 1)", gain: 0.95)
            }

            let tail = start.addingTimeInterval(flight.shot.totalDuration).timeIntervalSinceNow
            if tail > 0 {
                try? await Task.sleep(nanoseconds: UInt64(tail * 1_000_000_000))
            }
            if Task.isCancelled { return }
            guard self.currentFlight?.id == flight.id, self.phase == .flight else { return }
            self.finishFlight(flight)
        }
    }

    private func finishFlight(_ flight: ActiveFlight) {
        guard phase == .flight, currentFlight?.id == flight.id else { return }
        guard let multiplier else { return }

        flightTask = nil
        let lane = flight.shot.landingLane
        let isWin = litLanes.contains(lane)
        let payout = isWin ? RoundRules.payout(multiplier: multiplier, wager: wager) : 0
        let roundOutcome = RoundOutcome(
            round: game.nextRound,
            multiplier: multiplier,
            wager: wager,
            payout: payout,
            lane: lane,
            litLanes: litLanes.sorted(),
            usedWarmLamp: usedWarmLamp,
            date: Date()
        )

        if isWin { game.balance += payout }
        game.record(roundOutcome)
        outcome = roundOutcome
        phase = .result
        persist()
        isResultAnimating = true
        resultEffectTask?.cancel()
        let effectDuration: UInt64 = roundOutcome.isWin ? 2_150_000_000 : 900_000_000
        resultEffectTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: effectDuration)
            if Task.isCancelled { return }
            guard let self, self.phase == .result, self.outcome?.date == roundOutcome.date else { return }
            self.isResultAnimating = false
        }

        if isWin {
            let bigWin = roundOutcome.payout >= 100 || multiplier >= 8
            sound.play(bigWin ? "win_big" : "win_small")
            haptic(bigWin ? .levelChange : .generic)
        } else {
            sound.play("lose")
            if game.lossStreak == RoundRules.streakThreshold {
                warmSoundTask?.cancel()
                warmSoundTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 520_000_000)
                    if Task.isCancelled { return }
                    guard let self, self.phase == .result, self.outcome?.date == roundOutcome.date else { return }
                    self.sound.play("warm_lamp", gain: 0.9)
                }
            }
        }
    }

    private func resetActiveRound() {
        stopSweepLoop()
        flightTask?.cancel()
        flightTask = nil
        warmSoundTask?.cancel()
        warmSoundTask = nil
        resultEffectTask?.cancel()
        resultEffectTask = nil
        isResultAnimating = false
        phase = .ready
        wager = 0
        multiplier = nil
        litLanes = []
        usedWarmLamp = false
        rollStart = nil
        rollIndex = 0
        chargeStartedAt = nil
        shotPower = 0
        currentFlight = nil
        outcome = nil
    }

    // MARK: - Persistence and system feedback

    private func persist() {
        do {
            try saveStore.save(game)
        } catch {
            NSLog("LuckyTwelve: save failed: %@", String(describing: error))
        }
    }

    private func haptic(_ pattern: NSHapticFeedbackManager.FeedbackPattern) {
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
}
