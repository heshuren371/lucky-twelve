import XCTest
@testable import LuckyTwelveCore

final class Pinball3DTests: XCTestCase {
    func testLanePartitionCoversAllTwelveInOrder() {
        for lane in 0..<PinballTable3D.laneCount {
            let center = PinballTable3D.laneCenter(lane)
            XCTAssertEqual(PinballTable3D.lane(atX: center), lane)
            XCTAssertEqual(PinballTable3D.lane(atX: center - PinballTable3D.laneWidth * 0.49), lane)
            XCTAssertEqual(PinballTable3D.lane(atX: center + PinballTable3D.laneWidth * 0.49), lane)
        }
        XCTAssertEqual(PinballTable3D.lane(atX: -100), 0)
        XCTAssertEqual(PinballTable3D.lane(atX: 100), 11)
    }

    func testPullStrengthMapsMonotonicallyToLaunchSpeed() {
        XCTAssertEqual(PinballTable3D.launchSpeed(forPower: 0), PinballTable3D.launchSpeedRange.lowerBound)
        XCTAssertEqual(PinballTable3D.launchSpeed(forPower: 1), PinballTable3D.launchSpeedRange.upperBound)
        XCTAssertLessThan(PinballTable3D.launchSpeed(forPower: 0.2), PinballTable3D.launchSpeed(forPower: 0.6))
        XCTAssertEqual(PinballTable3D.launchSpeed(forPower: 5), PinballTable3D.launchSpeed(forPower: 1))
    }

    func testGuideStartsAtRightLauncherAndExitsThroughTheTopGate() {
        let first = PinballTable3D.guide.first!
        let last = PinballTable3D.guide.last!
        XCTAssertEqual(first.x, PinballTable3D.launchX, accuracy: 0.001)
        XCTAssertEqual(first.y, PinballTable3D.launchStartY, accuracy: 0.001)
        XCTAssertGreaterThan(first.x, PinballTable3D.right)
        XCTAssertEqual(last.x, PinballTable3D.centerX, accuracy: 0.001)
        XCTAssertEqual(last.y, PinballTable3D.guideExitY, accuracy: 0.001)
        XCTAssertGreaterThan(PinballTable3D.guideLength, 10)
        XCTAssertLessThan(PinballTable3D.guidePoint(at: 0).y, 1)
        XCTAssertEqual(PinballTable3D.guideTangent(at: PinballTable3D.guideLength).x, 0, accuracy: 0.001)
    }

    func testReferenceStaggeredPinLayoutIsPreserved() {
        XCTAssertEqual(PinballTable3D.pegs.count, 67)
        XCTAssertEqual(PinballTable3D.pegs.filter { $0.isLarge }.count, 6)
        // The real board's first pin row has 13 narrow-spaced pins and the
        // next row drops to the wider 10-pin stagger (not a uniform grid).
        let topRow = PinballTable3D.pegs.filter { abs($0.y - 7.627) < 0.01 }
        let nextRow = PinballTable3D.pegs.filter { abs($0.y - 6.273) < 0.01 }
        XCTAssertEqual(topRow.count, 13)
        XCTAssertEqual(nextRow.count, 10)
    }

    func testWeakPullRollsBackToTheLauncherWithoutScoring() {
        let sim = PinballSimulation.launch(power: 0.20, seed: 3)
        var rolledBack = false
        var entered = false
        for _ in 0..<(240 * 30) {
            let step = sim.step(dt: 1.0 / 240.0)
            entered = entered || step.enteredPlayfield
            if step.rolledBackToLauncher { rolledBack = true; break }
        }
        XCTAssertTrue(rolledBack)
        XCTAssertFalse(entered)
        XCTAssertEqual(sim.phase, .stalled)
        XCTAssertEqual(sim.ball.x, PinballTable3D.launchX, accuracy: 0.001)
        XCTAssertEqual(sim.ball.y, PinballTable3D.launchStartY, accuracy: 0.001)
    }

    func testStrongPullEntersTheBox2DNailBoardAndResolves() {
        let sim = PinballSimulation.launch(power: 0.8, seed: 123)
        var entered = false
        var landed: Int?
        for _ in 0..<(240 * 60) {
            let step = sim.step(dt: 1.0 / 240.0)
            entered = entered || step.enteredPlayfield
            if let lane = step.landedLane { landed = lane; break }
        }
        XCTAssertTrue(entered)
        XCTAssertNotNil(landed)
        XCTAssertEqual(sim.phase, .landed)
        if let landed { XCTAssertTrue((0..<PinballTable3D.laneCount).contains(landed)) }
        XCTAssertGreaterThan(sim.pegHits, 0)
    }

    func testAllTwelveRedLampLanesAreReachableFromTheBox2DPinBoard() {
        var histogram = [Int](repeating: 0, count: 12)
        var unresolved = 0
        let count = 120

        for seed in 0..<count {
            let power = 0.4 + 0.6 * Double(seed % 5) / 4.0
            let sim = PinballSimulation.launch(power: power, seed: UInt64(seed) * 7919 + 13)
            var landed: Int?
            for _ in 0..<(240 * 40) {
                let step = sim.step(dt: 1.0 / 240.0)
                if let lane = step.landedLane { landed = lane; break }
                if step.rolledBackToLauncher { break }
            }
            if let landed { histogram[landed] += 1 } else { unresolved += 1 }
        }

        XCTAssertEqual(unresolved, 0)
        for lane in 0..<12 {
            XCTAssertGreaterThan(histogram[lane], 0, "lane \(lane + 1) should be reachable")
        }
    }

    func testEnoughPowerLineMatchesTheRollbackBoundary() {
        let line = PinballTable3D.minimumPowerForPlayfield
        let weak = PinballSimulation.launch(power: line - 0.02, seed: 41)
        var weakEntered = false
        for _ in 0..<(240 * 10) {
            let s = weak.step(dt: 1.0 / 240.0)
            weakEntered = weakEntered || s.enteredPlayfield
            if s.rolledBackToLauncher { break }
        }
        XCTAssertFalse(weakEntered)
        let sim = PinballSimulation.launch(power: line + 0.02, seed: 41)
        var entered = false
        for _ in 0..<(240 * 30) {
            let step = sim.step(dt: 1.0 / 240.0)
            entered = entered || step.enteredPlayfield
            if step.rolledBackToLauncher { break }
        }
        XCTAssertTrue(entered, "power just above the marked line should reach the pin board")
    }
}