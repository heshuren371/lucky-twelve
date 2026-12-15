import Foundation
import box2d

public struct PinballPoint: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public static func + (lhs: PinballPoint, rhs: PinballPoint) -> PinballPoint {
        PinballPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y)
    }

    public static func - (lhs: PinballPoint, rhs: PinballPoint) -> PinballPoint {
        PinballPoint(x: lhs.x - rhs.x, y: lhs.y - rhs.y)
    }

    public static func * (lhs: PinballPoint, rhs: Double) -> PinballPoint {
        PinballPoint(x: lhs.x * rhs, y: lhs.y * rhs)
    }

    public static func / (lhs: PinballPoint, rhs: Double) -> PinballPoint {
        PinballPoint(x: lhs.x / rhs, y: lhs.y / rhs)
    }

    public var lengthSquared: Double { x * x + y * y }
    public var length: Double { sqrt(lengthSquared) }
    public var normalized: PinballPoint {
        let len = length
        return len > 1e-12 ? self / len : PinballPoint(x: 0, y: 1)
    }

    public func dot(_ other: PinballPoint) -> Double { x * other.x + y * other.y }
    public var perpendicular: PinballPoint { PinballPoint(x: -y, y: x) }
}

public struct PinballPeg: Equatable, Sendable {
    public let id: Int
    public let x: Double
    public let y: Double
    public let radius: Double
    public let restitution: Double
    public let isLarge: Bool

    public var center: PinballPoint { PinballPoint(x: x, y: y) }
}

public struct PinballWall: Equatable, Sendable {
    public let id: Int
    public let a: PinballPoint
    public let b: PinballPoint
    public let radius: Double
    public let restitution: Double
}

public struct PinballHitEvent: Equatable, Sendable {
    public let pegIndex: Int
    public let strength: Double
    public let position: PinballPoint

    public init(pegIndex: Int, strength: Double, position: PinballPoint) {
        self.pegIndex = pegIndex
        self.strength = strength
        self.position = position
    }
}

public struct PinballStepResult: Sendable {
    public var events: [PinballHitEvent] = []
    public var landedLane: Int?
    public var enteredPlayfield = false
    public var rolledBackToLauncher = false
}

public enum PinballMotionPhase: Equatable, Sendable {
    case onGuide
    case inPlay
    case landed
    case stalled
}

public enum PinballTable3D {
    // Field frame measured from the user's real 弹珠机大师 (Marble Master) photo.
    public static let left: Double = -5.7
    public static let right: Double = 5.8
    public static let centerX: Double = 0.1
    public static let laneCount = 12
    public static let laneWidth: Double = (right - left) / Double(laneCount)
    public static let laneTop: Double = 1.60
    public static let topY: Double = 10.35
    public static let cornerRadius: Double = 1.0

    public static let ballRadius: Double = 0.27
    public static let pegRadius: Double = 0.16
    public static let cornerPegRadius: Double = 0.30
    public static let gravity: Double = 14.0
    public static let airDrag: Double = 0.02
    public static let maxSpeed: Double = 40.0
    public static let maxPlaySeconds: Double = 90.0
    public static let chargeFullDuration: Double = 1.4

    public static func laneCenter(_ lane: Int) -> Double {
        left + (Double(lane) + 0.5) * laneWidth
    }

    public static func lane(atX x: Double) -> Int {
        min(laneCount - 1, max(0, Int((x - left) / laneWidth)))
    }

    // The photo's staggered silver-pin rows, in top-to-bottom order.
    // Row 0 has 13 pins (just under the title), then the row alternates 10/9/10/9/10.
    private static let measuredPinRows: [[Double]] = [
        [-5.284, -4.406, -3.510, -2.614, -1.736, -0.840, 0.056, 0.934, 1.830, 2.726, 3.603, 4.500, 5.396],
        [-5.489, -4.257, -3.025, -1.792, -0.560, 0.672, 1.904, 3.137, 4.350, 5.583],
        [-4.798, -3.585, -2.371, -1.158, 0.056, 1.270, 2.483, 3.697, 4.910],
        [-5.340, -4.145, -2.931, -1.736, -0.541, 0.653, 1.848, 3.062, 4.257, 5.452],
        [-4.649, -3.473, -2.297, -1.120, 0.056, 1.251, 2.427, 3.622, 4.798],
        [-5.191, -4.014, -2.857, -1.680, -0.523, 0.653, 1.830, 2.987, 4.164, 5.321]
    ]
    private static let measuredPinRowY: [Double] = [7.627, 6.273, 5.396, 4.556, 3.734, 2.931]

    private static let cornerPegs:[(Double,Double)] = [
        (-4.90, 10.08), (-5.22, 9.58), (-4.76, 9.22),
        (4.90, 10.08), (5.22, 9.58), (4.76, 9.22)
    ]

    public static let pegs: [PinballPeg] = {
        var result: [PinballPeg] = []
        for row in 0..<measuredPinRows.count {
            for x in measuredPinRows[row] {
                result.append(PinballPeg(id: result.count, x: x, y: measuredPinRowY[row], radius: pegRadius, restitution: 0.55, isLarge: false))
            }
        }
        for (x, y) in cornerPegs {
            result.append(PinballPeg(id: result.count, x: x, y: y, radius: cornerPegRadius, restitution: 0.55, isLarge: true))
        }
        return result
    }()

    // Rounded-square field boundary from the reference table: straight sides and
    // a flat top with big rounded shoulders (no tall circular arch).
    public static let walls: [PinballWall] = {
        var points: [PinballPoint] = []
        let r = cornerRadius
        let topFlatY = topY
        let sideTopY = topY - r
        let l = left
        let rr = right

        let straightSteps = 8
        for i in 0...straightSteps {
            let t = Double(i) / Double(straightSteps)
            points.append(PinballPoint(x: l, y: laneTop + (sideTopY - laneTop) * t))
        }
        for i in 1...14 {
            let a = Double.pi - (Double.pi / 2) * Double(i) / 14
            points.append(PinballPoint(x: l + r + r * cos(a), y: sideTopY + r * sin(a)))
        }
        for i in 1...10 {
            let t = Double(i) / 10
            points.append(PinballPoint(x: l + r + (rr - r - (l + r)) * t, y: topFlatY))
        }
        for i in 1...14 {
            let a = Double.pi / 2 - (Double.pi / 2) * Double(i) / 14
            points.append(PinballPoint(x: rr - r + r * cos(a), y: sideTopY + r * sin(a)))
        }
        for i in 1...straightSteps {
            let t = Double(i) / Double(straightSteps)
            points.append(PinballPoint(x: rr, y: sideTopY - (sideTopY - laneTop) * t))
        }

        var result: [PinballWall] = []
        for i in 0..<(points.count - 1) {
            result.append(PinballWall(id: i, a: points[i], b: points[i + 1], radius: 0.075, restitution: 0.55))
        }
        return result
    }()

    // ── Spring shooter guide ─────────────────────────────────────────────
    // The guide is a 1D friction track for the launch, like the chrome arc on a
    // real Chinese 弹珠机. Once it leaves the top gate, the ball becomes a
    // Box2D rigid body and every further collision is solved by Box2D v3.
    public static let launchX: Double = 6.27
    public static let launchStartY: Double = 0.52
    public static let guideCenterY: Double = 7.43
    public static let guideRadiusX: Double = 6.17
    public static let guideRadiusY: Double = 2.75
    public static let guideExitY: Double = 9.50
    public static let launchSpeedRange: ClosedRange<Double> = 14...24
    // Below this pull the ball cannot clear the top gate and rolls back.
    public static let minimumPowerForPlayfield: Double = 0.27

    public static func launchSpeed(forPower power: Double) -> Double {
        let p = min(1, max(0, power))
        return launchSpeedRange.lowerBound + (launchSpeedRange.upperBound - launchSpeedRange.lowerBound) * p
    }

    public static let guide: [PinballPoint] = {
        var raw: [PinballPoint] = []
        for i in 0...110 {
            let t = Double(i) / 110
            raw.append(PinballPoint(x: launchX, y: launchStartY + (guideCenterY - launchStartY) * t))
        }
        for i in 1...170 {
            let a = (Double.pi / 2) * Double(i) / 170
            raw.append(PinballPoint(x: centerX + guideRadiusX * cos(a), y: guideCenterY + guideRadiusY * sin(a)))
        }
        let p0 = raw[raw.count - 1]
        let p1 = PinballPoint(x: p0.x - 2.35, y: p0.y)
        let p2 = PinballPoint(x: centerX, y: p0.y - 0.55)
        let p3 = PinballPoint(x: centerX, y: guideExitY)
        for i in 1...120 {
            let t = Double(i) / 120
            let u = 1 - t
            let w0 = u * u * u
            let w1 = 3 * u * u * t
            let w2 = 3 * u * t * t
            let w3 = t * t * t
            raw.append(PinballPoint(
                x: p0.x * w0 + p1.x * w1 + p2.x * w2 + p3.x * w3,
                y: p0.y * w0 + p1.y * w1 + p2.y * w2 + p3.y * w3
            ))
        }
        return raw
    }()

    public static let guideCumulative: [Double] = {
        var cumulative: [Double] = [0]
        for i in 1..<guide.count { cumulative.append(cumulative[i - 1] + (guide[i] - guide[i - 1]).length) }
        return cumulative
    }()

    public static let guideLength: Double = guideCumulative.last ?? 0

    public static func guidePoint(at distance: Double) -> PinballPoint {
        let d = min(guideLength, max(0, distance))
        var lo = 0, hi = guideCumulative.count - 1
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            if guideCumulative[mid] <= d { lo = mid } else { hi = mid }
        }
        let span = guideCumulative[hi] - guideCumulative[lo]
        let t = span > 1e-9 ? (d - guideCumulative[lo]) / span : 0
        return guide[lo] + (guide[hi] - guide[lo]) * t
    }

    public static func guideTangent(at distance: Double) -> PinballPoint {
        // The cubic ends with a vertical tangent. A finite chord near the endpoint
        // would falsely add a horizontal kick and bias every shot to the right.
        if distance >= guideLength - 0.02 { return PinballPoint(x: 0, y: -1) }
        let a = guidePoint(at: max(0, distance - 0.05))
        let b = guidePoint(at: min(guideLength, distance + 0.05))
        return (b - a).normalized
    }
}

private func b2v(_ value: Float) -> Float { value }

public final class PinballSimulation {
    public private(set) var ball: PinballPoint
    public private(set) var velocity: PinballPoint
    public private(set) var elapsed: Double = 0
    public private(set) var phase: PinballMotionPhase = .onGuide
    public private(set) var guideDistance: Double = 0
    public private(set) var guideSpeed: Double
    public private(set) var pegHits = 0
    public let launchPower: Double

    private let worldId: b2WorldId
    private let ballBody: b2BodyId
    private let ballShape: b2ShapeId
    private var rng: SeededGenerator
    private var stillTime: Double = 0
    private var didSetExit = false
    private var anchor = PinballPoint(x: 0, y: 0)
    private var dwellTime: Double = 0
    public private(set) var nudgeCount = 0

    public init(power: Double, seed: UInt64) {
        let p = min(1, max(0, power))
        self.launchPower = p
        self.guideSpeed = PinballTable3D.launchSpeed(forPower: p)
        self.ball = PinballTable3D.guide[0]
        self.velocity = PinballPoint(x: 0, y: 0)
        self.rng = SeededGenerator(seed: seed)

        var wd = b2DefaultWorldDef()
        wd.gravity = b2Vec2(x: 0, y: Float(-PinballTable3D.gravity))
        wd.enableSleep = false
        wd.enableContinuous = true
        wd.workerCount = 1
        wd.hitEventThreshold = 1.0
        wd.maximumLinearSpeed = Float(PinballTable3D.maxSpeed)
        let w = b2CreateWorld(&wd)
        self.worldId = w

        var staticDef = b2DefaultBodyDef()
        staticDef.type = b2_staticBody
        let staticBody = b2CreateBody(w, &staticDef)

        for peg in PinballTable3D.pegs {
            var sd = b2DefaultShapeDef()
            sd.material.restitution = Float(peg.restitution)
            sd.material.friction = 0.0
            sd.enableHitEvents = true
            var circle = b2Circle()
            circle.center = b2Vec2(x: Float(peg.x), y: Float(peg.y))
            circle.radius = Float(peg.radius)
            let shape = b2CreateCircleShape(staticBody, &sd, &circle)
            if let pointer = UnsafeMutableRawPointer(bitPattern: peg.id + 1) {
                b2Shape_SetUserData(shape, pointer)
            }
        }

        for wall in PinballTable3D.walls {
            var sd = b2DefaultShapeDef()
            sd.material.restitution = Float(wall.restitution)
            sd.material.friction = 0.0
            var capsule = b2Capsule()
            capsule.center1 = b2Vec2(x: Float(wall.a.x), y: Float(wall.a.y))
            capsule.center2 = b2Vec2(x: Float(wall.b.x), y: Float(wall.b.y))
            capsule.radius = Float(wall.radius)
            _ = b2CreateCapsuleShape(staticBody, &sd, &capsule)
        }

        var bd = b2DefaultBodyDef()
        bd.type = b2_dynamicBody
        bd.position = b2Pos(x: Float(PinballTable3D.guide[0].x), y: Float(PinballTable3D.guide[0].y))
        bd.motionLocks.angularZ = true
        bd.isBullet = true
        bd.allowFastRotation = true
        bd.enableSleep = false
        bd.linearDamping = 0.0
        bd.angularDamping = 0.0

        let body = b2CreateBody(w, &bd)
        var bsd = b2DefaultShapeDef()
        bsd.density = 1.0
        bsd.material.friction = 0.0
        bsd.material.restitution = 0.0
        bsd.enableHitEvents = true
        var bc = b2Circle()
        bc.center = b2Vec2(x: 0, y: 0)
        bc.radius = Float(PinballTable3D.ballRadius)
        let bs = b2CreateCircleShape(body, &bsd, &bc)
        self.ballBody = body
        self.ballShape = bs
    }

    deinit {
        b2DestroyWorld(worldId)
    }

    public static func launch(power: Double, seed: UInt64) -> PinballSimulation {
        PinballSimulation(power: power, seed: seed)
    }

    public func step(dt: Double) -> PinballStepResult {
        var result = PinballStepResult()
        guard dt > 0, phase == .onGuide || phase == .inPlay else { return result }
        elapsed += dt

        if phase == .onGuide {
            let tangent = PinballTable3D.guideTangent(at: guideDistance)
            guideSpeed -= PinballTable3D.gravity * tangent.y * dt
            guideSpeed *= exp(-PinballTable3D.airDrag * dt)
            guideDistance += guideSpeed * dt

            if guideDistance >= PinballTable3D.guideLength {
                guideDistance = PinballTable3D.guideLength
                let exitX = PinballTable3D.centerX + Double.random(in: -0.42...0.42, using: &rng)
                ball = PinballPoint(x: exitX, y: PinballTable3D.guideExitY)
                let exitTangent = PinballTable3D.guideTangent(at: guideDistance)
                let exitSpeed = max(0, guideSpeed)
                velocity = PinballPoint(
                    x: exitTangent.x * exitSpeed + Double.random(in: -1.0...1.0, using: &rng),
                    y: exitTangent.y * exitSpeed
                )
                b2Body_SetTransform(ballBody, b2Pos(x: Float(ball.x), y: Float(ball.y)), b2MakeRot(0))
                b2Body_SetLinearVelocity(ballBody, b2Vec2(x: Float(velocity.x), y: Float(velocity.y)))
                didSetExit = true
                anchor = ball
                dwellTime = 0
                phase = .inPlay
                result.enteredPlayfield = true
                return result
            }

            if guideDistance <= 0 {
                guideDistance = 0
                ball = PinballTable3D.guide[0]
                if guideSpeed < 0 {
                    phase = .stalled
                    result.rolledBackToLauncher = true
                }
                return result
            }

            ball = PinballTable3D.guidePoint(at: guideDistance)
            return result
        }

        // In-play nail-board physics: Box2D v3.2 soft-step solver + CCD ball.
        b2World_Step(worldId, Float(dt), 4)
        let p = b2Body_GetPosition(ballBody)
        let v = b2Body_GetLinearVelocity(ballBody)
        ball = PinballPoint(x: Double(p.x), y: Double(p.y))
        velocity = PinballPoint(x: Double(v.x), y: Double(v.y))

        let contactEvents = b2World_GetContactEvents(worldId)
        if contactEvents.hitCount > 0, let hitEvents = contactEvents.hitEvents {
            var noisyVelocity = velocity
            for i in 0..<Int(contactEvents.hitCount) {
                let h = hitEvents[i]
                var pegIndex: Int?
                if let data = b2Shape_GetUserData(h.shapeIdA) { pegIndex = Int(bitPattern: data) - 1 }
                if pegIndex == nil, let data = b2Shape_GetUserData(h.shapeIdB) { pegIndex = Int(bitPattern: data) - 1 }
                guard let idx = pegIndex, idx >= 0, idx < PinballTable3D.pegs.count else { continue }
                pegHits += 1
                result.events.append(PinballHitEvent(
                    pegIndex: idx,
                    strength: Double(h.approachSpeed),
                    position: PinballPoint(x: Double(h.point.x), y: Double(h.point.y))
                ))
                // Real pins are not mathematically smooth: a nail head imparts a
                // tiny random side-kick. This is also what keeps the fall chaotic.
                let n = PinballPoint(x: Double(h.normal.x), y: Double(h.normal.y)).normalized
                let nudge = Double.random(in: -0.38...0.38, using: &rng)
                noisyVelocity.x += n.y * nudge
                noisyVelocity.y -= n.x * nudge
            }
            if noisyVelocity != velocity {
                velocity = noisyVelocity
                b2Body_SetLinearVelocity(ballBody, b2Vec2(x: Float(noisyVelocity.x), y: Float(noisyVelocity.y)))
            }
        }

        if ball.y <= PinballTable3D.laneTop + PinballTable3D.ballRadius * 0.55 {
            phase = .landed
            result.landedLane = PinballTable3D.lane(atX: ball.x)
            return result
        }

        let speed = velocity.length
        if ball.y > PinballTable3D.laneTop + PinballTable3D.ballRadius {
            if speed < 0.35 {
                stillTime += dt
            } else {
                stillTime = 0
            }
            if (ball - anchor).length > 0.35 {
                anchor = ball
                dwellTime = 0
            } else {
                dwellTime += dt
            }
            if stillTime > 0.75 || dwellTime > 1.25 {
                stillTime = 0
                dwellTime = 0
                nudgeCount += 1
                let towardField: Double = ball.x < PinballTable3D.centerX ? 1 : -1
                let nx = towardField * 2.4 + Double.random(in: -0.25...0.25, using: &rng)
                let ny = max(0, velocity.y) + 4.0
                velocity = PinballPoint(x: nx, y: ny)
                b2Body_SetLinearVelocity(ballBody, b2Vec2(x: Float(nx), y: Float(ny)))
                anchor = ball
            }
        }

        if elapsed > PinballTable3D.maxPlaySeconds {
            phase = .stalled
        }
        return result
    }
}
