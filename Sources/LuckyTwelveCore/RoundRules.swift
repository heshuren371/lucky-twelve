import Foundation

public struct RoundRules {
    public static let baseBet = 5
    public static let maxBet = 99
    public static let streakThreshold = 11
    public static let warmCapBonus = 1
    public static let laneCount = 12
    public static let multiplierOptions = [2, 4, 6, 8, 10]

    /// The multiplier rail goes out and back, lingering on each end.
    public static let sweepSequence = [0, 1, 2, 3, 4, 4, 3, 2, 1, 0]
    public static let sweepStep: TimeInterval = 0.04

    /// One weighted bucket of possible lit-lane counts for one multiplier.
    public struct LightCountChoice: Equatable, Sendable {
        public let count: Int
        public let weight: Int

        public init(count: Int, weight: Int) {
            self.count = count
            self.weight = weight
        }
    }

    /// 8× and 10× are locked to one lamp. For the other multipliers the number
    /// of lit lanes is drawn per round; a bigger result has a smaller weight.
    public static let lightCountDistribution: [Int: [LightCountChoice]] = [
        2: [LightCountChoice(count: 3, weight: 30),
            LightCountChoice(count: 4, weight: 25),
            LightCountChoice(count: 5, weight: 20),
            LightCountChoice(count: 6, weight: 15),
            LightCountChoice(count: 7, weight: 10)],
        4: [LightCountChoice(count: 2, weight: 40),
            LightCountChoice(count: 3, weight: 30),
            LightCountChoice(count: 4, weight: 20),
            LightCountChoice(count: 5, weight: 10)],
        6: [LightCountChoice(count: 1, weight: 75),
            LightCountChoice(count: 2, weight: 25)],
        8: [LightCountChoice(count: 1, weight: 100)],
        10: [LightCountChoice(count: 1, weight: 100)]
    ]

    /// After more than ten losses the light cap goes up by one for 2×/4×/6×
    /// only. The top bucket is still the rarest.
    public static let warmLightCountDistribution: [Int: [LightCountChoice]] = [
        2: [LightCountChoice(count: 3, weight: 22),
            LightCountChoice(count: 4, weight: 20),
            LightCountChoice(count: 5, weight: 19),
            LightCountChoice(count: 6, weight: 16),
            LightCountChoice(count: 7, weight: 13),
            LightCountChoice(count: 8, weight: 10)],
        4: [LightCountChoice(count: 2, weight: 30),
            LightCountChoice(count: 3, weight: 25),
            LightCountChoice(count: 4, weight: 20),
            LightCountChoice(count: 5, weight: 15),
            LightCountChoice(count: 6, weight: 10)],
        6: [LightCountChoice(count: 1, weight: 55),
            LightCountChoice(count: 2, weight: 30),
            LightCountChoice(count: 3, weight: 15)],
        8: [LightCountChoice(count: 1, weight: 100)],
        10: [LightCountChoice(count: 1, weight: 100)]
    ]

    public static let oneLightLockedMultipliers: Set<Int> = [8, 10]

    /// The largest base count for a multiplier (also shown as the max end of
    /// the range in the UI).
    public static func baseLights(for multiplier: Int) -> Int {
        lightCountDistribution[multiplier]?.map(\.count).max() ?? 0
    }

    public static func hasWarmLamp(lossStreak: Int) -> Bool {
        lossStreak >= streakThreshold
    }

    public static func lightCountChoices(for multiplier: Int, lossStreak: Int) -> [LightCountChoice] {
        if hasWarmLamp(lossStreak: lossStreak) {
            return warmLightCountDistribution[multiplier] ?? []
        }
        return lightCountDistribution[multiplier] ?? []
    }

    public static func lightCountRange(for multiplier: Int, lossStreak: Int) -> ClosedRange<Int> {
        let choices = lightCountChoices(for: multiplier, lossStreak: lossStreak)
        guard
              let low = choices.map(\.count).min(),
              let high = choices.map(\.count).max() else { return 0...0 }
        return low...min(laneCount, high)
    }

    /// Draw the lit-lane count for the multiplier that the player just locked.
    /// The draw uses the same RNG as the lane-position draw so QA remains seeded.
    public static func randomLitCount(for multiplier: Int, lossStreak: Int, using rng: inout some RandomNumberGenerator) -> Int {
        let choices = lightCountChoices(for: multiplier, lossStreak: lossStreak)
        guard !choices.isEmpty else { return 0 }
        let total = choices.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return 0 }
        var ticket = Int.random(in: 0..<total, using: &rng)
        for choice in choices {
            if ticket < choice.weight {
                return min(laneCount, choice.count)
            }
            ticket -= choice.weight
        }
        return min(laneCount, choices[choices.count - 1].count)
    }

    public static func payout(multiplier: Int, wager: Int) -> Int {
        multiplier * wager
    }

    public static func sweepIndex(at elapsed: TimeInterval) -> Int {
        let step = max(0, Int(floor(elapsed / sweepStep)))
        return sweepSequence[step % sweepSequence.count]
    }

    public static func sweepStepNumber(at elapsed: TimeInterval) -> Int {
        max(0, Int(floor(elapsed / sweepStep)))
    }

    public static func multiplier(at elapsed: TimeInterval) -> Int {
        multiplierOptions[sweepIndex(at: elapsed)]
    }

    /// Returns all lit-lane patterns for a count. Patterns up to six lamps never
    /// place two lamps in adjacent lanes, which keeps the light board legible.
    public static func lanePatterns(count: Int) -> [[Int]] {
        guard count > 0, count <= laneCount else { return [] }
        if count > 6 {
            return combinations(range: 0..<laneCount, count: count)
        }
        return nonAdjacentPatterns(start: 0, remaining: count)
    }

    public static func randomLitLanes(count: Int, using rng: inout some RandomNumberGenerator) -> Set<Int> {
        let all = lanePatterns(count: count)
        guard let chosen = all.isEmpty ? nil : all.randomElement(using: &rng) else { return [] }
        return Set(chosen)
    }

    private static func combinations(range: Range<Int>, count: Int) -> [[Int]] {
        guard count > 0 else { return [[]] }
        guard let first = range.first else { return [] }
        let tail = (first + 1)..<range.upperBound
        return combinations(range: tail, count: count - 1).map { [first] + $0 }
            + combinations(range: tail, count: count)
    }

    private static func nonAdjacentPatterns(start: Int, remaining: Int) -> [[Int]] {
        if remaining == 0 { return [[]] }
        if laneCount - start < remaining { return [] }
        var result: [[Int]] = []
        for first in start..<laneCount {
            guard laneCount - first >= remaining else { break }
            let tailStart = first + 2
            for tail in nonAdjacentPatterns(start: tailStart, remaining: remaining - 1) {
                result.append([first] + tail)
            }
        }
        return result
    }
}

public struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed &+ 0x9E3779B97F4A7C15
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
