import XCTest
@testable import LuckyTwelveCore

final class RoundRulesTests: XCTestCase {
    func testBaseLightsFollowMultiplierInverse() {
        XCTAssertEqual(RoundRules.baseLights(for: 2), 7)
        XCTAssertEqual(RoundRules.baseLights(for: 4), 5)
        XCTAssertEqual(RoundRules.baseLights(for: 6), 2)
        XCTAssertEqual(RoundRules.baseLights(for: 8), 1)
        XCTAssertEqual(RoundRules.baseLights(for: 10), 1)
        XCTAssertEqual(RoundRules.baseLights(for: 7), 0)
    }

    func testLightCountRangesAndWarmCapBump() {
        XCTAssertEqual(RoundRules.lightCountRange(for: 2, lossStreak: 0), 3...7)
        XCTAssertEqual(RoundRules.lightCountRange(for: 4, lossStreak: 0), 2...5)
        XCTAssertEqual(RoundRules.lightCountRange(for: 6, lossStreak: 0), 1...2)
        XCTAssertEqual(RoundRules.lightCountRange(for: 8, lossStreak: 0), 1...1)
        XCTAssertEqual(RoundRules.lightCountRange(for: 10, lossStreak: 0), 1...1)
        XCTAssertEqual(RoundRules.lightCountRange(for: 4, lossStreak: 10), 2...5)
        XCTAssertEqual(RoundRules.lightCountRange(for: 4, lossStreak: 11), 2...6)
        XCTAssertEqual(RoundRules.lightCountRange(for: 2, lossStreak: 11), 3...8)
        XCTAssertEqual(RoundRules.lightCountRange(for: 6, lossStreak: 11), 1...3)
        XCTAssertEqual(RoundRules.lightCountRange(for: 8, lossStreak: 100), 1...1)
        XCTAssertEqual(RoundRules.lightCountRange(for: 10, lossStreak: 100), 1...1)
        XCTAssertTrue(RoundRules.hasWarmLamp(lossStreak: 11))
        XCTAssertFalse(RoundRules.hasWarmLamp(lossStreak: 10))
    }

    func testLargerLightCountsAreRarer() {
        for distribution in [RoundRules.lightCountDistribution, RoundRules.warmLightCountDistribution] {
            for option in [2, 4, 6] {
                let choices = distribution[option]!
                for i in 1..<choices.count {
                    XCTAssertLessThan(choices[i].weight, choices[i - 1].weight)
                }
            }
        }
        var rng = SeededGenerator(seed: 41)
        for streak in [0, 11] {
            for option in [2, 4, 6] {
                let allowed = Set(RoundRules.lightCountChoices(for: option, lossStreak: streak).map(\.count))
                for _ in 0..<200 {
                    XCTAssertTrue(allowed.contains(RoundRules.randomLitCount(for: option, lossStreak: streak, using: &rng)))
                }
            }
        }
        for _ in 0..<60 {
            XCTAssertEqual(RoundRules.randomLitCount(for: 8, lossStreak: 100, using: &rng), 1)
            XCTAssertEqual(RoundRules.randomLitCount(for: 10, lossStreak: 100, using: &rng), 1)
        }
    }

    func testSweepVisitsEveryMultiplierEquallyOverCycle() {
        var counts: [Int: Int] = [:]
        for step in 0..<RoundRules.sweepSequence.count {
            let index = RoundRules.sweepIndex(at: Double(step) * RoundRules.sweepStep + 0.001)
            counts[index, default: 0] += 1
        }
        for index in 0..<5 { XCTAssertEqual(counts[index], 2) }
        XCTAssertEqual(RoundRules.multiplier(at: 0), 2)
        XCTAssertEqual(RoundRules.multiplier(at: 4 * RoundRules.sweepStep + 0.01), 10)
        XCTAssertEqual(RoundRules.sweepIndex(at: 11 * RoundRules.sweepStep), 1)
    }

    func testLanePatternsAreUniqueNonAdjacentAndComplete() {
        for count in 1...6 {
            let patterns = RoundRules.lanePatterns(count: count)
            XCTAssertFalse(patterns.isEmpty, "count \(count)")
            XCTAssertEqual(Set(patterns).count, patterns.count)
            for pattern in patterns {
                XCTAssertEqual(pattern.count, count)
                XCTAssertEqual(pattern, pattern.sorted())
                for neighbor in zip(pattern, pattern.dropFirst()) {
                    XCTAssertGreaterThanOrEqual(neighbor.1 - neighbor.0, 2)
                }
            }
        }
        XCTAssertEqual(RoundRules.lanePatterns(count: 0).count, 0)
        XCTAssertEqual(RoundRules.lanePatterns(count: 13).count, 0)
        XCTAssertEqual(RoundRules.lanePatterns(count: 12).first?.count, 12)
    }

    func testRandomLaneSelectionRespectsCount() {
        var rng = SeededGenerator(seed: 19)
        for count in 1...6 {
            for _ in 0..<20 {
                let lanes = RoundRules.randomLitLanes(count: count, using: &rng)
                XCTAssertEqual(lanes.count, count)
                XCTAssertTrue(lanes.allSatisfy { (0..<12).contains($0) })
            }
        }
    }

    func testLedgerAndWarmLampLifecycle() {
        var game = SavedGame.fresh
        XCTAssertEqual(game.balance, 200)
        XCTAssertEqual(game.nextRound, 1)
        for round in 1...11 {
            game.balance -= 5
            let loss = RoundOutcome(round: round, multiplier: 4, wager: 5, payout: 0, lane: 0, litLanes: [2], usedWarmLamp: false)
            game.record(loss)
            XCTAssertEqual(game.lossStreak, round)
        }
        XCTAssertTrue(RoundRules.hasWarmLamp(lossStreak: game.lossStreak))
        XCTAssertEqual(game.nextRound, 12)
        game.balance -= 20
        let win = RoundOutcome(round: 12, multiplier: 6, wager: 20, payout: 120, lane: 3, litLanes: [1, 3, 5, 7], usedWarmLamp: true)
        game.record(win)
        game.balance += 120
        XCTAssertEqual(game.lossStreak, 0)
        XCTAssertEqual(game.stats.played, 12)
        XCTAssertEqual(game.stats.wins, 1)
        XCTAssertEqual(game.stats.bestWin, 120)
        XCTAssertEqual(game.stats.bestMultiplier, 6)
        XCTAssertEqual(game.stats.totalWagered, 75)
        XCTAssertEqual(game.stats.totalWon, 120)
        XCTAssertEqual(game.stats.net, 45)
        XCTAssertEqual(game.history.first?.id, 12)
        XCTAssertEqual(game.history.count, 12)
    }

    func testSavedGameRoundTrip() throws {
        var game = SavedGame.fresh
        game.balance = 42
        game.lossStreak = 3
        game.history = [RoundHistoryEntry(id: 9, multiplier: 8, wager: 21, payout: 168, lane: 5, litLanes: [2, 5, 8], usedWarmLamp: true, date: Date(timeIntervalSince1970: 12345))]
        let data = try JSONEncoder().encode(game)
        let decoded = try JSONDecoder().decode(SavedGame.self, from: data)
        XCTAssertEqual(game, decoded)
    }
}

final class BoardPhysicsTests: XCTestCase {
    func testShotSamplesAreContinuousAndTerminal() {
        for seed in UInt64(0)..<20 {
            let shot = BoardSimulator.simulate(seed: seed)
            XCTAssertGreaterThan(shot.samples.count, 30)
            XCTAssertGreaterThan(shot.totalDuration, shot.introDuration)
            XCTAssertTrue((0..<12).contains(shot.landingLane))
            let first = shot.samples.first!
            let last = shot.samples.last!
            XCTAssertEqual(first.x, BoardGeometry.launchStart.x, accuracy: 0.001)
            XCTAssertEqual(last.time, shot.totalDuration, accuracy: 0.001)
            XCTAssertEqual(last.time, shot.landingTime + BoardGeometry.settlePause, accuracy: 0.001)
            XCTAssertEqual(last.x, shot.point(at: shot.totalDuration).x, accuracy: 0.001)
            for sample in shot.samples {
                XCTAssertTrue(sample.x.isFinite && sample.y.isFinite)
                XCTAssertGreaterThanOrEqual(sample.x, BoardGeometry.fieldLeft - 60)
                XCTAssertLessThanOrEqual(sample.x, BoardGeometry.width)
            }
        }
    }

    func testCenterPowerDistributionAndTiming() {
        let sampleCount = 3000
        var histogram = [Int](repeating: 0, count: 12)
        var totalTime = 0.0
        var maxTime = 0.0
        for seed in 0..<sampleCount {
            let shot = BoardSimulator.simulate(seed: UInt64(seed), power: 0.5)
            histogram[shot.landingLane] += 1
            totalTime += shot.totalDuration
            maxTime = max(maxTime, shot.totalDuration)
        }
        let shares = histogram.map { Double($0) / Double(sampleCount) }
        print("BOARD_CENTER_POWER_DISTRIBUTION", shares.map { String(format: "%.3f", $0) }.joined(separator: " "))
        print("BOARD_AVG_TIME", totalTime / Double(sampleCount), "MAX", maxTime)
        XCTAssertGreaterThan(histogram.reduce(0, +), sampleCount - 20)
        XCTAssertGreaterThan(histogram[4] + histogram[5] + histogram[6] + histogram[7], histogram[0] + histogram[11] + 50)
        XCTAssertTrue(histogram.allSatisfy { $0 > 0 }, "Every lane should be reachable at center power: \(histogram)")
        XCTAssertLessThan(maxTime, 18.0)
    }

    func testStrongerPowerEntersFartherLeftAndShiftsLaneMean() {
        for power in stride(from: 0.0, through: 1.0, by: 0.25) {
            let shot = BoardSimulator.simulate(seed: 7, power: power)
            XCTAssertEqual(shot.entryX, BoardGeometry.entryX(forPower: power), accuracy: BoardGeometry.entryJitter + 0.01)
        }
        let powers = stride(from: 0.0, through: 1.0, by: 0.25).map { $0 }
        let means = powers.map { power -> Double in
            let lanes = (0..<240).map { BoardSimulator.simulate(seed: UInt64($0), power: power).landingLane }
            return Double(lanes.reduce(0, +)) / Double(lanes.count)
        }
        print("BOARD_POWER_LANE_MEANS", means.map { String(format: "%.2f", $0) }.joined(separator: " "))
        for index in 1..<means.count {
            XCTAssertLessThan(means[index], means[index - 1], "Power \(powers[index]) should shift the mean left")
        }
        var lanesAcrossPowers = Set<Int>()
        for power in powers {
            for seed in 0..<240 {
                lanesAcrossPowers.insert(BoardSimulator.simulate(seed: UInt64(seed), power: power).landingLane)
            }
        }
        XCTAssertEqual(lanesAcrossPowers.count, 12, "Every lane should be reachable by choosing power")
    }

    func testSweepSpeedMatchesRequestedFiveTimesBoost() {
        XCTAssertEqual(RoundRules.sweepStep, 0.04, accuracy: 0.0001)
        XCTAssertEqual(RoundRules.sweepIndex(at: 0.039), 0)
        XCTAssertEqual(RoundRules.sweepIndex(at: 0.041), 1)
        XCTAssertEqual(RoundRules.sweepIndex(at: 0.20), 4)
    }
}