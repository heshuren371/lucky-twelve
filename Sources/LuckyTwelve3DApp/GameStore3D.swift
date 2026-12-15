import AppKit
import Combine
import Foundation
import LuckyTwelveCore
import SwiftUI

enum GamePhase: String {
    case ready, rolling, staking, armed, flight, result
}

struct GameSaveStore {
    let fileURL: URL

    init(fileURL: URL? = nil) {
        // Optional scratch save for QA runs; normal play still uses the shared LuckyTwelve save.
        if fileURL == nil,
           let override = ProcessInfo.processInfo.environment["LUCKY_TWELVE_SAVE_PATH"],
           !override.isEmpty {
            self.fileURL = URL(fileURLWithPath: override)
            return
        }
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
    let stage = PinballStage3D()
    private let saveStore: GameSaveStore

    @Published private(set) var game: SavedGame
    @Published private(set) var phase: GamePhase = .ready
    @Published private(set) var wager: Int = 0
    @Published private(set) var multiplier: Int?
    @Published private(set) var litLanes: Set<Int> = []
    @Published private(set) var usedWarmLamp = false
    @Published private(set) var rollStart: Date?
    @Published private(set) var rollIndex = 0
    @Published private(set) var outcome: RoundOutcome?
    @Published private(set) var isResultAnimating = false
    @Published private(set) var chargeStartedAt: Date?
    @Published private(set) var shotPower: Double = 0
    @Published private(set) var launchNotice: String?
    @Published var isHelpPresented = false
    @Published private(set) var soundOn: Bool

    private var sweepTask: Task<Void, Never>?
    private var gameTask: Task<Void, Never>?
    private var chargeTask: Task<Void, Never>?
    private var warmSoundTask: Task<Void, Never>?
    private var resultEffectTask: Task<Void, Never>?
    private var simulation: PinballSimulation?
    private var lastTick: Date?
    private var chaseHead = 0
    private var lastPrimaryAction = Date.distantPast
    private var didStartAudio = false

    static let chargeFullDuration: TimeInterval = PinballTable3D.chargeFullDuration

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
        gameTask?.cancel()
        chargeTask?.cancel()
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
            // The armed phase is driven by hold/release charge input.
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
        usedWarmLamp = warmLampActive
        rollStart = Date()
        rollIndex = 0
        chargeStartedAt = nil
        shotPower = 0
        simulation = nil
        launchNotice = nil
        chaseHead = 0
        stage.prepareRound()
        phase = .rolling
        stage.beginChase()
        sound.play("lever_pull")
        haptic(.alignment)
        beginSweepLoop()
    }

    func stopRoll() {
        guard phase == .rolling else { return }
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
        stage.setLitLanes(lanes)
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
        launchNotice = nil
        phase = .armed
        sound.play("tick")
        haptic(.alignment)
    }

    func returnToStaking() {
        guard phase == .armed else { return }
        chargeStartedAt = nil
        chargeTask?.cancel()
        chargeTask = nil
        stage.setCharge(nil)
        launchNotice = nil
        phase = .staking
        sound.play("tick")
    }

    func beginCharge() {
        guard phase == .armed, chargeStartedAt == nil else { return }
        launchNotice = nil
        chargeStartedAt = Date()
        sound.play("tick", gain: 0.8)
        haptic(.alignment)
        startChargeTicker()
    }

    func releaseCharge() {
        guard phase == .armed, let chargeStartedAt else { return }
        let power = max(0.06, min(1, Date().timeIntervalSince(chargeStartedAt) / Self.chargeFullDuration))
        self.chargeStartedAt = nil
        chargeTask?.cancel()
        chargeTask = nil
        stage.setCharge(nil)
        launch(power: power)
    }

    func cancelCharge() {
        chargeStartedAt = nil
        chargeTask?.cancel()
        chargeTask = nil
        stage.setCharge(nil)
    }

    /// A held-space charge would otherwise stay armed if the key-up was lost
    /// while opening the help sheet or switching apps.
    func suspendChargeForContextChange() {
        guard phase == .armed, chargeStartedAt != nil else { return }
        cancelCharge()
        launchNotice = "蓄力已取消，再按住拉杆就能重新蓄力。"
    }

    func showHelp() {
        suspendChargeForContextChange()
        isHelpPresented = true
    }

    func launch(power: Double) {
        guard phase == .armed, multiplier != nil, chargeStartedAt == nil else { return }
        let clampedPower = min(1, max(0, power))
        shotPower = clampedPower
        let seed = UInt64.random(in: UInt64.min...UInt64.max)
        simulation = PinballSimulation.launch(power: clampedPower, seed: seed)
        lastTick = Date()
        phase = .flight
        sound.play("plunger")
        beginGameLoop()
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
        stopSweepLoop()
        gameTask?.cancel(); gameTask = nil
        chargeTask?.cancel(); chargeTask = nil
        warmSoundTask?.cancel(); warmSoundTask = nil
        resultEffectTask?.cancel(); resultEffectTask = nil
        simulation = nil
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
        outcome = nil
        launchNotice = nil
        chaseHead = 0
        game = .fresh
        stage.prepareRound()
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

    // MARK: - Sweep loop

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
                let head = Int(elapsed * 26) % PinballTable3D.laneCount
                if head != self.chaseHead {
                    self.chaseHead = head
                    self.stage.setChaseHead(head)
                }
            }
        }
    }

    private func stopSweepLoop() {
        sweepTask?.cancel()
        sweepTask = nil
    }

    // MARK: - Charge ticker

    private func startChargeTicker() {
        chargeTask?.cancel()
        chargeTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 16_000_000)
                if Task.isCancelled { break }
                guard let self, self.isCharging else { break }
                self.stage.setCharge(self.chargePower(at: Date()))
            }
        }
    }

    // MARK: - Live 3D flight

    private func beginGameLoop() {
        gameTask?.cancel()
        gameTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 16_000_000)
                if Task.isCancelled { break }
                guard let self, self.phase == .flight, var sim = self.simulation else { break }
                let now = Date()

                if self.lastTick == nil { self.lastTick = now }
                let dt = min(0.05, now.timeIntervalSince(self.lastTick ?? now))
                self.lastTick = now
                guard dt > 0 else { continue }

                let steps = max(1, Int((dt * 240.0).rounded()))
                let stepDT = dt / Double(steps)
                var events: [PinballHitEvent] = []
                var landed: Int?
                var rolledBack = false
                for _ in 0..<steps {
                    let step = sim.step(dt: stepDT)
                    events.append(contentsOf: step.events)
                    if let lane = step.landedLane { landed = lane; break }
                    if step.rolledBackToLauncher { rolledBack = true; break }
                }
                self.simulation = sim
                self.stage.showSimulation(sim, events: events)
                self.playEventSounds(events)
                if let landed {
                    self.finishFlight(lane: landed)
                    break
                }
                if rolledBack {
                    self.handleRollback()
                    break
                }
                if sim.phase == .stalled {
                    self.finishFlight(lane: PinballTable3D.lane(atX: sim.ball.x))
                    break
                }
            }
        }
    }

    private func playEventSounds(_ events: [PinballHitEvent]) {
        var played = 0
        for event in events {
            if played >= 2 { break }
            if event.strength > 0.35 {
                sound.play("peg_\(1 + abs(event.pegIndex) % 4)", gain: 0.42)
                played += 1
            }
        }
    }

    private func handleRollback() {
        guard phase == .flight else { return }
        gameTask?.cancel()
        gameTask = nil
        lastTick = nil
        simulation = nil
        chargeStartedAt = nil
        shotPower = 0
        phase = .armed
        launchNotice = "力气太轻，弹珠从弧形轨道滚回了拉杆位。再拉一次，本局押注不变。"
        stage.setCharge(nil)
        sound.play("tick", gain: 0.55)
        haptic(.alignment)
    }

    private func finishFlight(lane: Int) {
        guard phase == .flight, let multiplier else { return }
        gameTask = nil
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
        simulation = nil
        lastTick = nil
        launchNotice = nil
        phase = .result
        stage.showOutcome(lane: lane, isWin: isWin)
        stage.returnBall(lane: lane)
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
        gameTask?.cancel(); gameTask = nil
        chargeTask?.cancel(); chargeTask = nil
        warmSoundTask?.cancel(); warmSoundTask = nil
        resultEffectTask?.cancel(); resultEffectTask = nil
        isResultAnimating = false
        simulation = nil
        lastTick = nil
        phase = .ready
        wager = 0
        multiplier = nil
        litLanes = []
        usedWarmLamp = false
        rollStart = nil
        rollIndex = 0
        chargeStartedAt = nil
        shotPower = 0
        outcome = nil
        launchNotice = nil
        chaseHead = 0
        stage.prepareRound()
    }

    // MARK: - Persistence and feedback

    private func persist() {
        do {
            try saveStore.save(game)
        } catch {
            NSLog("LuckyTwelve3D: save failed: %@", String(describing: error))
        }
    }

    private func haptic(_ pattern: NSHapticFeedbackManager.FeedbackPattern) {
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
}
