import Foundation

public struct BoardPoint: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct Peg: Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let row: Int
    public let index: Int
}

public struct ShotSample: Equatable, Sendable {
    public let time: Double
    public let x: Double
    public let y: Double
}

public struct PegHit: Equatable, Sendable {
    public let time: Double
    public let pegIndex: Int
    public let x: Double
    public let y: Double
}

public struct BoardShot: Sendable {
    public let seed: UInt64
    public let power: Double
    public let entryX: Double
    public let samples: [ShotSample]
    public let hits: [PegHit]
    public let landingLane: Int
    public let landingTime: Double
    public let totalDuration: Double
    public let introDuration: Double

    public func point(at time: Double) -> BoardPoint {
        guard let first = samples.first, let last = samples.last else {
            return BoardPoint(x: BoardGeometry.centerX, y: BoardGeometry.entryY)
        }
        if time <= first.time { return BoardPoint(x: first.x, y: first.y) }
        if time >= last.time { return BoardPoint(x: last.x, y: last.y) }

        var low = 0
        var high = samples.count - 1
        while low + 1 < high {
            let mid = (low + high) / 2
            if samples[mid].time <= time { low = mid } else { high = mid }
        }
        let a = samples[low]
        let b = samples[high]
        let span = max(0.000_001, b.time - a.time)
        let u = (time - a.time) / span
        return BoardPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u)
    }

    public func recentHits(at time: Double, window: Double = 0.16) -> [PegHit] {
        hits.filter { $0.time <= time && time - $0.time <= window }
    }
}

public enum BoardGeometry {
    public static let width: Double = 760
    public static let height: Double = 580
    public static let fieldLeft: Double = 20
    public static let fieldRight: Double = 720
    public static let fieldTop: Double = 64
    public static let laneTop: Double = 438
    public static let floorY: Double = 558
    public static let laneCount = 12
    public static let laneWidth: Double = (fieldRight - fieldLeft) / Double(laneCount)
    public static let centerX: Double = (fieldLeft + fieldRight) / 2

    public static let ballRadius: Double = 8
    public static let pegRadius: Double = 5.5
    public static let laneWallRadius: Double = 2.2

    public static let firstPegY: Double = 160
    public static let pegRowSpacing: Double = 30
    public static let pegRowCount = 8
    public static let entryY: Double = 106
    public static let entrySpread: Double = 180
    public static let entryJitter: Double = 12
    public static let introDuration: Double = 0.56
    public static let settlePause: Double = 0.44

    public static let gravity: Double = 1550
    public static let airDrag: Double = 0.08
    public static let pegRestitution: Double = 0.56
    public static let wallRestitution: Double = 0.62

    public static let launchStart = BoardPoint(x: 737, y: 518)
    public static let laneDividerXs: [Double] = (1..<laneCount).map { fieldLeft + Double($0) * laneWidth }

    public static let pegs: [Peg] = {
        var result: [Peg] = []
        for row in 0..<pegRowCount {
            let y = firstPegY + Double(row) * pegRowSpacing
            if row.isMultiple(of: 2) {
                for i in 1..<laneCount {
                    result.append(Peg(x: fieldLeft + Double(i) * laneWidth, y: y, row: row, index: result.count))
                }
            } else {
                for i in 0..<laneCount {
                    result.append(Peg(x: fieldLeft + (Double(i) + 0.5) * laneWidth, y: y, row: row, index: result.count))
                }
            }
        }
        return result
    }()

    public static let pegRows: [[Peg]] = {
        var rows: [[Peg]] = []
        for row in 0..<pegRowCount {
            rows.append(pegs.filter { $0.row == row })
        }
        return rows
    }()

    public static func laneCenter(_ lane: Int) -> Double {
        fieldLeft + (Double(lane) + 0.5) * laneWidth
    }

    /// Stronger plunger strokes enter from farther left, giving the player an aim.
    public static func entryX(forPower power: Double) -> Double {
        let clamped = min(1, max(0, power))
        return centerX + entrySpread * (1 - 2 * clamped)
    }

    public static func lane(atX x: Double) -> Int {
        min(laneCount - 1, max(0, Int((x - fieldLeft) / laneWidth)))
    }

    public static func lane(ofX x: Double) -> Int { lane(atX: x) }
}

public enum BoardSimulator {
    private struct Ball {
        var x: Double
        var y: Double
        var vx: Double
        var vy: Double
    }

    public static func simulate(seed: UInt64, power: Double = 0.5) -> BoardShot {
        var rng = SeededGenerator(seed: seed)
        let clampedPower = min(1, max(0, power))
        let entryX = BoardGeometry.entryX(forPower: clampedPower)
            + Double.random(in: -BoardGeometry.entryJitter...BoardGeometry.entryJitter, using: &rng)
        // Let a hard stroke lean the entry kick leftward a little as well.
        let directionalKick = (0.5 - clampedPower) * 70
        let initialVX = directionalKick + Double.random(in: -55...55, using: &rng)

        let intro = introSamples(entryX: entryX, duration: BoardGeometry.introDuration)
        var ball = Ball(x: entryX, y: BoardGeometry.entryY, vx: initialVX, vy: 70)
        let dt = 1.0 / 240.0
        let introTime = BoardGeometry.introDuration

        var samples: [ShotSample] = intro
        var hits: [PegHit] = []
        var time = 0.0
        var landingTime = introTime + 12
        var landingLane = BoardGeometry.lane(atX: entryX)
        var recordedLastHit = -1.0
        let maxTime = 18.0
        var stepCount = 0

        stepLoop: while time < maxTime {
            step(&ball, dt: dt)
            time += dt
            stepCount += 1

            // The grid is regular, so only the rows around the ball can collide.
            for (rowIndex, row) in BoardGeometry.pegRows.enumerated() {
                let rowY = BoardGeometry.firstPegY + Double(rowIndex) * BoardGeometry.pegRowSpacing
                if abs(rowY - ball.y) > BoardGeometry.ballRadius + BoardGeometry.pegRadius + 1 { continue }
                for peg in row {
                    if abs(peg.x - ball.x) > BoardGeometry.ballRadius + BoardGeometry.pegRadius { continue }
                    let dx = ball.x - peg.x
                    let dy = ball.y - peg.y
                    let minDistance = BoardGeometry.ballRadius + BoardGeometry.pegRadius
                    let distanceSquared = dx * dx + dy * dy
                    guard distanceSquared < minDistance * minDistance else { continue }

                    let distance = sqrt(distanceSquared)
                    let nx: Double
                    let ny: Double
                    if distance < 0.0001 {
                        nx = 0
                        ny = -1
                    } else {
                        nx = dx / distance
                        ny = dy / distance
                    }
                    ball.x = peg.x + nx * minDistance
                    ball.y = peg.y + ny * minDistance
                    let normalSpeed = ball.vx * nx + ball.vy * ny
                    if normalSpeed < 0 {
                        ball.vx -= (1 + BoardGeometry.pegRestitution) * normalSpeed * nx
                        ball.vy -= (1 + BoardGeometry.pegRestitution) * normalSpeed * ny
                        let absoluteTime = introTime + time
                        if absoluteTime - recordedLastHit > 0.012 {
                            hits.append(PegHit(time: absoluteTime, pegIndex: peg.index, x: peg.x, y: peg.y))
                            recordedLastHit = absoluteTime
                        }
                    }
                }
            }

            collideWithLaneWalls(&ball)

            if ball.y >= BoardGeometry.floorY - BoardGeometry.ballRadius, ball.vy > 0 {
                landingTime = introTime + time
                landingLane = BoardGeometry.lane(atX: ball.x)
                samples.append(ShotSample(time: landingTime, x: ball.x, y: ball.y))
                break stepLoop
            }
            if ball.x.isNaN || ball.y.isNaN { break stepLoop }
            if stepCount.isMultiple(of: 2) {
                samples.append(ShotSample(time: introTime + time, x: ball.x, y: ball.y))
            }
        }

        if landingTime > introTime + 12 {
            // The board is built so a ball always settles. This keeps a rare
            // numeric corner case from stalling the round.
            landingTime = introTime + time
            landingLane = BoardGeometry.lane(atX: ball.x)
            samples.append(ShotSample(time: landingTime, x: ball.x, y: ball.y))
        }

        var finalSamples = samples
        finalSamples.append(ShotSample(time: landingTime + BoardGeometry.settlePause, x: ball.x, y: ball.y))

        return BoardShot(
            seed: seed,
            power: clampedPower,
            entryX: entryX,
            samples: finalSamples,
            hits: hits,
            landingLane: landingLane,
            landingTime: landingTime,
            totalDuration: landingTime + BoardGeometry.settlePause,
            introDuration: introTime
        )
    }

    private static func step(_ ball: inout Ball, dt: Double) {
        ball.vy += BoardGeometry.gravity * dt
        let drag = exp(-BoardGeometry.airDrag * dt)
        ball.vx *= drag
        ball.vy *= drag
        ball.x += ball.vx * dt
        ball.y += ball.vy * dt

        let minX = BoardGeometry.fieldLeft + BoardGeometry.ballRadius
        let maxX = BoardGeometry.fieldRight - BoardGeometry.ballRadius
        if ball.x < minX {
            ball.x = minX
            if ball.vx < 0 { ball.vx = -ball.vx * BoardGeometry.wallRestitution }
        } else if ball.x > maxX {
            ball.x = maxX
            if ball.vx > 0 { ball.vx = -ball.vx * BoardGeometry.wallRestitution }
        }
    }

    private static func collideWithLaneWalls(_ ball: inout Ball) {
        guard ball.y > BoardGeometry.laneTop - BoardGeometry.ballRadius else { return }
        let wallRadius = BoardGeometry.laneWallRadius
        let contact = BoardGeometry.ballRadius + wallRadius

        for dividerX in BoardGeometry.laneDividerXs {
            if abs(ball.x - dividerX) > contact + 0.5 { continue }

            let segmentTop = BoardGeometry.laneTop + wallRadius
            let segmentBottom = BoardGeometry.floorY
            let nearestY = min(max(ball.y, segmentTop), segmentBottom)
            let nearestX = dividerX
            let dx = ball.x - nearestX
            let dy = ball.y - nearestY
            let d2 = dx * dx + dy * dy
            guard d2 < contact * contact else { continue }

            let distance = sqrt(d2)
            let nx: Double
            let ny: Double
            if distance < 0.0001 {
                nx = ball.x < dividerX ? -1 : 1
                ny = 0
            } else {
                nx = dx / distance
                ny = dy / distance
            }
            ball.x = nearestX + nx * contact
            ball.y = nearestY + ny * contact
            let normalSpeed = ball.vx * nx + ball.vy * ny
            if normalSpeed < 0 {
                ball.vx -= (1 + BoardGeometry.wallRestitution) * normalSpeed * nx
                ball.vy -= (1 + BoardGeometry.wallRestitution) * normalSpeed * ny
            }
        }
    }

    private static func introSamples(entryX: Double, duration: Double) -> [ShotSample] {
        // A cubic run from the spring plunger up the right rail and over the
        // top of the board to the randomized entry point.
        let p0 = BoardGeometry.launchStart
        let p1 = BoardPoint(x: 748, y: 190)
        let p2 = BoardPoint(x: entryX + 100, y: 28)
        let p3 = BoardPoint(x: entryX, y: BoardGeometry.entryY)

        let count = 32
        var result: [ShotSample] = []
        result.reserveCapacity(count + 1)
        for i in 0...count {
            let t = Double(i) / Double(count)
            let u = 1 - t
            let b0 = u * u * u
            let b1 = 3 * u * u * t
            let b2 = 3 * u * t * t
            let b3 = t * t * t
            let x = b0 * p0.x + b1 * p1.x + b2 * p2.x + b3 * p3.x
            let y = b0 * p0.y + b1 * p1.y + b2 * p2.y + b3 * p3.y
            let eased = i == count ? 1 : easeInOutCubic(t)
            result.append(ShotSample(time: duration * eased, x: x, y: y))
        }
        return result
    }

    private static func easeInOutCubic(_ t: Double) -> Double {
        t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }
}
