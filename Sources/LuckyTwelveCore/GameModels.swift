import Foundation

public struct RoundHistoryEntry: Codable, Equatable, Identifiable, Sendable {
    public let id: Int
    public let multiplier: Int
    public let wager: Int
    public let payout: Int
    public let lane: Int
    public let litLanes: [Int]
    public let usedWarmLamp: Bool
    public let date: Date

    public var isWin: Bool { payout > 0 }

    public init(id: Int, multiplier: Int, wager: Int, payout: Int, lane: Int, litLanes: [Int], usedWarmLamp: Bool, date: Date) {
        self.id = id
        self.multiplier = multiplier
        self.wager = wager
        self.payout = payout
        self.lane = lane
        self.litLanes = litLanes
        self.usedWarmLamp = usedWarmLamp
        self.date = date
    }
}

public struct PlayerStats: Codable, Equatable, Sendable {
    public var played: Int = 0
    public var wins: Int = 0
    public var bestWin: Int = 0
    public var bestMultiplier: Int = 0
    public var totalWagered: Int = 0
    public var totalWon: Int = 0

    public init(played: Int = 0, wins: Int = 0, bestWin: Int = 0, bestMultiplier: Int = 0, totalWagered: Int = 0, totalWon: Int = 0) {
        self.played = played
        self.wins = wins
        self.bestWin = bestWin
        self.bestMultiplier = bestMultiplier
        self.totalWagered = totalWagered
        self.totalWon = totalWon
    }

    public var hitRate: Double {
        played == 0 ? 0 : Double(wins) / Double(played)
    }

    public var net: Int { totalWon - totalWagered }
}

public struct SavedGame: Codable, Equatable, Sendable {
    public static let currentVersion = 1
    public static let startingBalance = 200
    public static let topUpAmount = 50

    public var version: Int = SavedGame.currentVersion
    public var balance: Int = SavedGame.startingBalance
    public var nextRound: Int = 1
    public var lossStreak: Int = 0
    public var stats: PlayerStats = PlayerStats()
    public var history: [RoundHistoryEntry] = []

    public init(
        version: Int = SavedGame.currentVersion,
        balance: Int = SavedGame.startingBalance,
        nextRound: Int = 1,
        lossStreak: Int = 0,
        stats: PlayerStats = PlayerStats(),
        history: [RoundHistoryEntry] = []
    ) {
        self.version = version
        self.balance = balance
        self.nextRound = nextRound
        self.lossStreak = lossStreak
        self.stats = stats
        self.history = history
    }

    public static let fresh = SavedGame()

    public mutating func record(_ outcome: RoundOutcome) {
        stats.played += 1
        stats.totalWagered += outcome.wager
        stats.totalWon += outcome.payout
        if outcome.isWin {
            stats.wins += 1
            stats.bestWin = max(stats.bestWin, outcome.payout)
            stats.bestMultiplier = max(stats.bestMultiplier, outcome.multiplier)
            lossStreak = 0
        } else {
            lossStreak += 1
        }
        let entry = RoundHistoryEntry(
            id: outcome.round,
            multiplier: outcome.multiplier,
            wager: outcome.wager,
            payout: outcome.payout,
            lane: outcome.lane,
            litLanes: outcome.litLanes,
            usedWarmLamp: outcome.usedWarmLamp,
            date: outcome.date
        )
        history.insert(entry, at: 0)
        if history.count > 24 { history.removeLast(history.count - 24) }
        nextRound = outcome.round + 1
    }
}

public struct RoundOutcome: Equatable, Sendable {
    public let round: Int
    public let multiplier: Int
    public let wager: Int
    public let payout: Int
    public let lane: Int
    public let litLanes: [Int]
    public let usedWarmLamp: Bool
    public let date: Date

    public var isWin: Bool { payout > 0 }
    public var net: Int { payout - wager }

    public init(round: Int, multiplier: Int, wager: Int, payout: Int, lane: Int, litLanes: [Int], usedWarmLamp: Bool, date: Date = Date()) {
        self.round = round
        self.multiplier = multiplier
        self.wager = wager
        self.payout = payout
        self.lane = lane
        self.litLanes = litLanes
        self.usedWarmLamp = usedWarmLamp
        self.date = date
    }
}

public extension RoundOutcome {
    func laneIsLit(_ lane: Int) -> Bool {
        litLanes.contains(lane)
    }
}
