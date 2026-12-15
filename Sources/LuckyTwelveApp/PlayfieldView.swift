import LuckyTwelveCore
import SwiftUI

private enum BoardLayout {
    static let left = CGFloat(BoardGeometry.fieldLeft)
    static let right = CGFloat(BoardGeometry.fieldRight)
    static let top = CGFloat(BoardGeometry.fieldTop)
    static let laneTop = CGFloat(BoardGeometry.laneTop)
    static let floor = CGFloat(BoardGeometry.floorY)
    static let laneWidth = CGFloat(BoardGeometry.laneWidth)
    static let ballRadius = CGFloat(BoardGeometry.ballRadius)
    static let pegRadius = CGFloat(BoardGeometry.pegRadius)
    static let laneCenters = (0..<BoardGeometry.laneCount).map { index in
        CGFloat(BoardGeometry.laneCenter(index))
    }
}

struct PlayfieldView: View {
    @EnvironmentObject private var store: GameStore

    private var wantsAnimation: Bool {
        switch store.phase {
        case .ready, .rolling: return false
        case .staking, .armed, .flight: return true
        case .result: return store.isResultAnimating
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: store.phase == .flight ? 1.0 / 60.0 : 1.0 / 30.0, paused: !wantsAnimation)) { timeline in
            Canvas { context, _ in
                draw(&context, date: timeline.date)
            }
        }
        .frame(width: 760, height: 580)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("十二灯道弹珠台")
        .accessibilityValue("亮灯 \(store.litLanes.count) 道，共 12 道")
    }

    private func draw(_ context: inout GraphicsContext, date: Date) {
        let phase = store.phase
        let result = phase == .result ? store.outcome : nil

        drawBoardBase(&context)
        drawLaunchTube(&context)
        drawChargeMarker(&context, date: date)
        drawLanes(&context, date: date, result: result)
        drawPegs(&context, date: date)
        drawBall(&context, date: date)
        if let result, result.isWin {
            let elapsed = date.timeIntervalSince(result.date)
            let isBigWin = result.multiplier >= 8 || result.payout >= 100
            drawWinFlash(&context, elapsed: elapsed, big: isBigWin)
            drawWinRings(&context, elapsed: elapsed, lane: result.lane, big: isBigWin)
            drawWinRays(&context, elapsed: elapsed, lane: result.lane)
            drawConfetti(&context, elapsed: elapsed, seed: result.round, count: isBigWin ? 112 : 64)
        }
    }

    // MARK: - Board ground and frame

    private func drawBoardBase(_ context: inout GraphicsContext) {
        let panelRect = CGRect(x: 8, y: 48, width: 744, height: 520)
        let panel = Path(roundedRect: panelRect, cornerRadius: 24)
        context.fill(
            panel,
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x0C2D26), Color(hex: 0x061915), Color(hex: 0x04110E)]),
                startPoint: CGPoint(x: 380, y: 48),
                endPoint: CGPoint(x: 380, y: 568)
            )
        )
        context.stroke(panel, with: .color(Palette.cream.opacity(0.11)), lineWidth: 1)

        var pinstripes = Path()
        var stripeY: CGFloat = 112
        while stripeY < 548 {
            pinstripes.move(to: CGPoint(x: 30, y: stripeY))
            pinstripes.addLine(to: CGPoint(x: 710, y: stripeY))
            stripeY += 28
        }
        context.stroke(pinstripes, with: .color(Color.white.opacity(0.023)), lineWidth: 0.7)

        // A faint overhead rail hints at the path the launched ball will take.
        var arc = Path()
        arc.move(to: CGPoint(x: 737, y: 84))
        arc.addCurve(
            to: CGPoint(x: 24, y: 84),
            control1: CGPoint(x: 590, y: 6),
            control2: CGPoint(x: 170, y: 6)
        )
        context.stroke(
            arc,
            with: .color(Palette.cream.opacity(0.065)),
            style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [2, 7])
        )

        let entryY = CGFloat(BoardGeometry.entryY)
        var dropLine = Path()
        dropLine.move(to: CGPoint(x: BoardLayout.left + 10, y: entryY))
        dropLine.addLine(to: CGPoint(x: BoardLayout.right - 10, y: entryY))
        context.stroke(
            dropLine,
            with: .color(Palette.mint.opacity(0.14)),
            style: StrokeStyle(lineWidth: 0.8, dash: [2, 6])
        )

        for centerX in BoardLayout.laneCenters {
            var tick = Path()
            tick.move(to: CGPoint(x: centerX, y: entryY - 4))
            tick.addLine(to: CGPoint(x: centerX, y: entryY + 4))
            context.stroke(tick, with: .color(Palette.mint.opacity(0.20)), lineWidth: 1)
        }

        let dropLabel = Text("落 珠 线")
            .font(.eyebrow(8))
            .foregroundColor(Palette.mint.opacity(0.34))
        context.draw(dropLabel, at: CGPoint(x: BoardLayout.left + 34, y: entryY + 15), anchor: .center)

        var dashes = Path()
        dashes.move(to: CGPoint(x: BoardLayout.left, y: BoardLayout.top))
        dashes.addLine(to: CGPoint(x: BoardLayout.right, y: BoardLayout.top))
        context.stroke(
            dashes,
            with: .color(Palette.cream.opacity(0.12)),
            style: StrokeStyle(lineWidth: 1, dash: [1, 7])
        )

        // Outer side walls.
        var walls = Path()
        walls.move(to: CGPoint(x: BoardLayout.left, y: BoardLayout.top + 3))
        walls.addLine(to: CGPoint(x: BoardLayout.left, y: BoardLayout.floor))
        walls.move(to: CGPoint(x: BoardLayout.right, y: BoardLayout.top + 3))
        walls.addLine(to: CGPoint(x: BoardLayout.right, y: BoardLayout.floor))
        context.stroke(walls, with: .color(Palette.cream.opacity(0.26)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
    }

    private func drawLaunchTube(_ context: inout GraphicsContext) {
        let tubeRect = CGRect(x: 725, y: 94, width: 24, height: 466)
        let tube = Path(roundedRect: tubeRect, cornerRadius: 12)
        context.fill(tube, with: .color(Color(hex: 0x04110E)))
        context.stroke(tube, with: .color(Palette.cream.opacity(0.16)), lineWidth: 1)

        var glint = Path()
        glint.move(to: CGPoint(x: 730, y: 108))
        glint.addLine(to: CGPoint(x: 730, y: 535))
        context.stroke(glint, with: .color(Palette.mint.opacity(0.085)), lineWidth: 1.2)

        var coil = Path()
        for index in 0..<7 {
            let y = 535 + CGFloat(index) * 3.2
            coil.move(to: CGPoint(x: 731, y: y))
            coil.addLine(to: CGPoint(x: 742, y: y + (index.isMultiple(of: 2) ? 2 : -2)))
        }
        context.stroke(coil, with: .color(Palette.cream.opacity(0.28)), lineWidth: 1.2)

        let cap = Path(ellipseIn: CGRect(x: 725, y: 549, width: 24, height: 12))
        context.fill(cap, with: .color(Palette.border.opacity(0.9)))
        context.stroke(cap, with: .color(Palette.cream.opacity(0.28)), lineWidth: 0.8)
    }

    private func drawChargeMarker(_ context: inout GraphicsContext, date: Date) {
        guard store.phase == .armed, store.isCharging else { return }
        let power = store.chargePower(at: date)
        let markerX = CGFloat(BoardGeometry.entryX(forPower: power))
        let markerY = CGFloat(BoardGeometry.entryY)

        context.fill(
            circlePath(center: CGPoint(x: markerX, y: markerY), radius: 15),
            with: .color(Palette.amber.opacity(0.12 + 0.10 * power))
        )

        var arrow = Path()
        arrow.move(to: CGPoint(x: markerX - 6.5, y: markerY - 12))
        arrow.addLine(to: CGPoint(x: markerX, y: markerY + 1))
        arrow.addLine(to: CGPoint(x: markerX + 6.5, y: markerY - 12))
        context.stroke(
            arrow,
            with: .color(Palette.amber.opacity(0.95)),
            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
        )

        let label = Text("落珠口")
            .font(.eyebrow(8))
            .foregroundColor(Palette.amber.opacity(0.9))
        context.draw(label, at: CGPoint(x: markerX, y: markerY - 23), anchor: .center)
    }

    // MARK: - Lanes, lamps, numbers, and dividers

    private func drawLanes(_ context: inout GraphicsContext, date: Date, result: RoundOutcome?) {
        let time = date.timeIntervalSinceReferenceDate
        let laneCount = BoardGeometry.laneCount
        let w = BoardLayout.laneWidth
        let left = BoardLayout.left
        let laneTop = BoardLayout.laneTop
        let floor = BoardLayout.floor

        for index in 0..<laneCount {
            let x = left + CGFloat(index) * w
            let isLit = store.litLanes.contains(index)
            let isOutcomeLane = result?.lane == index
            let isWinLane = isOutcomeLane && (result?.isWin ?? false)
            let isLossLane = isOutcomeLane && !(result?.isWin ?? true)
            let breathe = 0.5 + 0.5 * sin(time * 3.0 + Double(index) * 0.47)
            let laneRect = CGRect(x: x + 4, y: laneTop + 3, width: w - 8, height: floor - laneTop - 5)
            let lanePath = Path(roundedRect: laneRect, cornerRadius: 11)

            if isLit {
                let topOpacity = isWinLane ? 0.27 + 0.11 * breathe : 0.14 + 0.055 * breathe
                context.fill(
                    lanePath,
                    with: .linearGradient(
                        Gradient(colors: [Palette.amber.opacity(topOpacity), Palette.amber.opacity(0.015)]),
                        startPoint: CGPoint(x: x + w / 2, y: laneTop + 3),
                        endPoint: CGPoint(x: x + w / 2, y: floor)
                    )
                )
            } else if isLossLane {
                context.fill(lanePath, with: .color(Palette.coral.opacity(0.12)))
                context.stroke(lanePath, with: .color(Palette.coral.opacity(0.55)), lineWidth: 1.4)
            }
        }

        // Thin dark dividers with a fine metallic highlight.
        var dividers = Path()
        for index in 1..<laneCount {
            let x = left + CGFloat(index) * w
            dividers.move(to: CGPoint(x: x, y: laneTop + 2))
            dividers.addLine(to: CGPoint(x: x, y: floor))
        }
        context.stroke(
            dividers,
            with: .color(Color(hex: 0x03100D)),
            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
        )
        context.stroke(
            dividers,
            with: .color(Palette.cream.opacity(0.14)),
            style: StrokeStyle(lineWidth: 0.9, lineCap: .round)
        )

        var topRail = Path()
        topRail.move(to: CGPoint(x: left, y: laneTop))
        topRail.addLine(to: CGPoint(x: BoardLayout.right, y: laneTop))
        context.stroke(topRail, with: .color(Palette.cream.opacity(0.2)), lineWidth: 1)

        var floorRail = Path()
        floorRail.move(to: CGPoint(x: left, y: floor + 1))
        floorRail.addLine(to: CGPoint(x: BoardLayout.right, y: floor + 1))
        context.stroke(floorRail, with: .color(Palette.cream.opacity(0.28)), style: StrokeStyle(lineWidth: 2, lineCap: .round))

        for index in 0..<laneCount {
            let centerX = BoardLayout.laneCenters[index]
            let lampCenter = CGPoint(x: centerX, y: 466)
            let isLit = store.litLanes.contains(index)
            let isOutcomeLane = result?.lane == index
            let isWinLane = isOutcomeLane && (result?.isWin ?? false)
            let breathe = 0.5 + 0.5 * sin(time * 3.0 + Double(index) * 0.47)

            if isLit {
                let haloRadius: CGFloat = isWinLane ? 30 + breathe * 3 : 25
                context.fill(
                    circlePath(center: lampCenter, radius: haloRadius),
                    with: .color(Palette.amber.opacity(isWinLane ? 0.14 + 0.06 * breathe : 0.075 + 0.025 * breathe))
                )
                context.fill(
                    circlePath(center: lampCenter, radius: 20),
                    with: .color(Palette.amber.opacity(0.14))
                )
            }

            let bulbRadius: CGFloat = 12.2
            let bulbRect = CGRect(
                x: lampCenter.x - bulbRadius,
                y: lampCenter.y - bulbRadius,
                width: bulbRadius * 2,
                height: bulbRadius * 2
            )
            let bulbPath = Path(ellipseIn: bulbRect)

            if isLit {
                context.fill(
                    bulbPath,
                    with: .radialGradient(
                        Gradient(colors: [Color(hex: 0xFFF4CE), Palette.amber, Color(hex: 0xE28F2A)]),
                        center: CGPoint(x: lampCenter.x - 3.6, y: lampCenter.y - 4.2),
                        startRadius: 1,
                        endRadius: 18
                    )
                )
                context.stroke(bulbPath, with: .color(Color(hex: 0xFFF0C9).opacity(0.85)), lineWidth: 1)
                let shine = Path(ellipseIn: CGRect(x: lampCenter.x - 5.6, y: lampCenter.y - 6.7, width: 4.6, height: 3.1))
                context.fill(shine, with: .color(Color.white.opacity(0.62)))
            } else {
                context.fill(bulbPath, with: .color(Color(hex: 0x0D2923)))
                context.stroke(bulbPath, with: .color(Palette.border.opacity(0.92)), lineWidth: 1.2)
                let inner = Path(ellipseIn: bulbRect.insetBy(dx: 4.1, dy: 4.1))
                context.fill(inner, with: .color(Color.white.opacity(0.025)))
            }

            if isWinLane {
                let ringRadius = 17.4 + breathe * 1.8
                context.stroke(
                    circlePath(center: lampCenter, radius: ringRadius),
                    with: .color(Palette.amber.opacity(0.55 + 0.3 * breathe)),
                    lineWidth: 1.2
                )
            }

            let numberColor: Color
            if isWinLane {
                numberColor = Palette.amber
            } else if isLit {
                numberColor = Palette.amber.opacity(0.95)
            } else if isOutcomeLane {
                numberColor = Palette.coral
            } else {
                numberColor = Palette.inkMuted.opacity(0.55)
            }

            let number = Text(String(format: "%02d", index + 1))
                .font(.numeric(18, weight: .bold))
                .foregroundColor(numberColor)
            context.draw(number, at: CGPoint(x: centerX, y: 514), anchor: .center)
        }
    }

    // MARK: - Peg field

    private func drawPegs(_ context: inout GraphicsContext, date: Date) {
        var glowByPeg: [Int: CGFloat] = [:]
        var recentHits: [(pegIndex: Int, age: Double)] = []
        if store.phase == .flight, let flight = store.currentFlight {
            let elapsed = date.timeIntervalSince(flight.startedAt)
            for hit in flight.shot.hits {
                let age = elapsed - hit.time
                if age >= 0, age < 0.24 {
                    recentHits.append((hit.pegIndex, age))
                    let strength = CGFloat(1 - age / 0.24)
                    glowByPeg[hit.pegIndex] = max(glowByPeg[hit.pegIndex] ?? 0, strength)
                }
            }
        }

        let radius = BoardLayout.pegRadius
        for peg in BoardGeometry.pegs {
            let center = CGPoint(x: CGFloat(peg.x), y: CGFloat(peg.y))
            let glow = glowByPeg[peg.index] ?? 0

            if glow > 0 {
                context.fill(
                    circlePath(center: center, radius: radius + 7),
                    with: .color(Palette.amber.opacity(0.18 * glow))
                )
                context.fill(
                    circlePath(center: center, radius: radius + 2.5),
                    with: .color(Palette.amber.opacity(0.35 * glow))
                )
            }

            let shadowRect = CGRect(x: center.x - radius + 0.8, y: center.y - radius + 1.3, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: shadowRect), with: .color(Palette.black.opacity(0.3)))

            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            let path = Path(ellipseIn: rect)
            context.fill(path, with: .color(glow > 0 ? Palette.amber : Palette.cream.opacity(0.62)))
            context.stroke(path, with: .color(Palette.black.opacity(0.38)), lineWidth: 0.8)

            let glintRect = CGRect(x: center.x - 2.4, y: center.y - 3.0, width: 2.4, height: 1.7)
            context.fill(Path(ellipseIn: glintRect), with: .color(Color.white.opacity(0.4)))
        }

        for hit in recentHits {
            drawPegSparks(&context, peg: BoardGeometry.pegs[hit.pegIndex], age: hit.age)
        }
    }

    private func drawPegSparks(_ context: inout GraphicsContext, peg: Peg, age: Double) {
        guard age >= 0, age < 0.24 else { return }
        let center = CGPoint(x: CGFloat(peg.x), y: CGFloat(peg.y))
        let progress = CGFloat(age / 0.24)
        let life = 1 - progress

        context.stroke(
            circlePath(center: center, radius: 8 + progress * 13),
            with: .color(Palette.amber.opacity(0.42 * life)),
            lineWidth: 1.2
        )

        let rotation = Double(peg.index % 7) * 0.6 + age * 4
        for ray in 0..<5 {
            let angle = Double(ray) * 2 * Double.pi / 5 + rotation
            let inner = 7 + progress * 15
            let outer = inner + 3 + progress * 6
            var spark = Path()
            spark.move(to: CGPoint(x: center.x + CGFloat(cos(angle)) * inner, y: center.y + CGFloat(sin(angle)) * inner))
            spark.addLine(to: CGPoint(x: center.x + CGFloat(cos(angle)) * outer, y: center.y + CGFloat(sin(angle)) * outer))
            context.stroke(
                spark,
                with: .color(Palette.amber.opacity(0.85 * life)),
                style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
            )
        }
    }

    // MARK: - Steel ball and trail

    private func drawBall(_ context: inout GraphicsContext, date: Date) {
        let phase = store.phase
        let flight = store.currentFlight
        var point = CGPoint(x: CGFloat(BoardGeometry.launchStart.x), y: CGFloat(BoardGeometry.launchStart.y))
        var elapsed = 0.0

        if let flight, phase == .flight || phase == .result {
            elapsed = phase == .flight ? max(0, date.timeIntervalSince(flight.startedAt)) : flight.shot.totalDuration
            let shotPoint = flight.shot.point(at: min(elapsed, flight.shot.totalDuration))
            point = CGPoint(x: shotPoint.x, y: shotPoint.y)

            if phase == .flight {
                for step in stride(from: 12, through: 1, by: -1) {
                    let trailTime = elapsed - Double(step) * 0.012
                    guard trailTime > 0 else { continue }
                    let trailPoint = flight.shot.point(at: min(trailTime, flight.shot.totalDuration))
                    let ageFraction = CGFloat(step) / 12
                    let radius = 6.4 * (1 - ageFraction) + 1.2
                    context.fill(
                        circlePath(center: CGPoint(x: trailPoint.x, y: trailPoint.y), radius: radius),
                        with: .color(Palette.steel.opacity(0.26 * (1 - ageFraction)))
                    )
                }
            }
        }

        drawSteelBall(&context, center: point)
    }

    private func drawSteelBall(_ context: inout GraphicsContext, center: CGPoint) {
        let radius = BoardLayout.ballRadius

        let shadow = Path(ellipseIn: CGRect(
            x: center.x - radius + 1.8,
            y: center.y + radius * 0.52,
            width: radius * 2.2,
            height: radius * 0.9
        ))
        context.fill(shadow, with: .color(Palette.black.opacity(0.32)))

        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        let ball = Path(ellipseIn: rect)
        context.fill(
            ball,
            with: .radialGradient(
                Gradient(colors: [Color.white, Color(hex: 0xDAE3DE), Color(hex: 0x81918A), Color(hex: 0x3B4A45)]),
                center: CGPoint(x: center.x - 2.5, y: center.y - 3.4),
                startRadius: 0.5,
                endRadius: 16
            )
        )
        context.stroke(ball, with: .color(Palette.black.opacity(0.8)), lineWidth: 1.2)

        let glint = Path(ellipseIn: CGRect(x: center.x - 4.6, y: center.y - 4.9, width: 3.5, height: 2.5))
        context.fill(glint, with: .color(Color.white.opacity(0.78)))
    }

    // MARK: - Win celebration

    private func drawWinRays(_ context: inout GraphicsContext, elapsed: Double, lane: Int) {
        guard elapsed >= 0, elapsed < 0.9, let index = BoardLayout.laneCenters.indices.contains(lane) ? lane : nil else { return }
        let center = CGPoint(x: BoardLayout.laneCenters[index], y: 466)
        let progress = elapsed / 0.9
        let alpha = (1 - progress) * 0.6
        var rays = Path()
        for ray in 0..<10 {
            let angle = Double(ray) / 10 * Double.pi * 2 + 0.12
            let inner: CGFloat = 22 + CGFloat(progress) * 10
            let outer: CGFloat = 32 + CGFloat(progress) * 20
            rays.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
            rays.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
        }
        context.stroke(rays, with: .color(Palette.amber.opacity(alpha)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
    }

    private func drawWinRings(_ context: inout GraphicsContext, elapsed: Double, lane: Int, big: Bool) {
        guard elapsed >= 0, elapsed < 1.45, BoardLayout.laneCenters.indices.contains(lane) else { return }
        let center = CGPoint(x: BoardLayout.laneCenters[lane], y: 466)
        let ringCount = big ? 4 : 3
        for index in 0..<ringCount {
            let local = elapsed - Double(index) * 0.11
            guard local > 0 else { continue }
            let progress = min(1, local / 1.1)
            let radius = 20 + CGFloat(progress) * (big ? 175 : 130)
            let alpha = (1 - progress) * (big ? 0.58 : 0.4)
            context.stroke(
                circlePath(center: center, radius: radius),
                with: .color((index.isMultiple(of: 2) ? Palette.amber : Palette.cream).opacity(alpha)),
                style: StrokeStyle(lineWidth: 2.2 - progress * 1.4, lineCap: .round)
            )
        }
    }

    private func drawWinFlash(_ context: inout GraphicsContext, elapsed: Double, big: Bool) {
        guard elapsed >= 0, elapsed < 0.4 else { return }
        let progress = elapsed / 0.4
        let strength = (big ? 0.22 : 0.12) * pow(1 - progress, 2)
        let rect = CGRect(x: 0, y: 0, width: CGFloat(BoardGeometry.width), height: CGFloat(BoardGeometry.height))
        context.fill(Path(rect), with: .color(Palette.amber.opacity(strength)))
    }

    private func randomUnit(_ value: UInt64) -> Double {
        var x = value &+ 0x9E3779B97F4A7C15
        x = (x ^ (x >> 30)) &* 0xBF58476D1CE4E5B9
        x = (x ^ (x >> 27)) &* 0x94D049BB133111EB
        x = x ^ (x >> 31)
        return Double(x & 0xFFFFF) / Double(0xFFFFF)
    }

    private func drawConfetti(_ context: inout GraphicsContext, elapsed: Double, seed: Int, count: Int = 64) {
        guard elapsed >= 0, elapsed < 2.0 else { return }
        let colors = [Palette.amber, Palette.coral, Palette.mint, Palette.cream]
        let base = UInt64(seed) &* 7919 &+ 17

        for index in 0..<count {
            let n = base &+ UInt64(index) &* 97
            let delay = randomUnit(n) * 0.28
            let age = elapsed - delay
            guard age > 0 else { continue }
            let life = 1.65
            guard age < life else { continue }

            let startX = 46 + CGFloat(randomUnit(n &+ 1)) * 668
            let startY = 50 + CGFloat(randomUnit(n &+ 2)) * 130
            let velocityX = (CGFloat(randomUnit(n &+ 3)) - 0.5) * 170
            let velocityY = 26 + CGFloat(randomUnit(n &+ 4)) * 120
            let x = startX + velocityX * CGFloat(age) + sin(CGFloat(age) * 7 + CGFloat(index)) * 11
            let y = startY + velocityY * CGFloat(age) + 205 * CGFloat(age * age)
            let fade = max(0, 1 - age / life)
            let width = 4.0 + CGFloat(randomUnit(n &+ 5)) * 5.0
            let height = 7.0 + CGFloat(randomUnit(n &+ 6)) * 6.0
            let angle = CGFloat(age) * (2.5 + CGFloat(randomUnit(n &+ 7)) * 5.0) + CGFloat(index)

            var piece = Path(CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
            piece = piece.applying(CGAffineTransform(rotationAngle: angle))
            piece = piece.applying(CGAffineTransform(translationX: x, y: y))
            context.fill(piece, with: .color(colors[index % colors.count].opacity(fade * 0.86)))
        }
    }
}

private func circlePath(center: CGPoint, radius: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
}
