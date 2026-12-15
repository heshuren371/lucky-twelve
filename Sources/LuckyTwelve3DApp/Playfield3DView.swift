import LuckyTwelveCore
import SceneKit
import SwiftUI

struct PlayfieldView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        ZStack {
            PinballSceneHost(scene: store.stage.scene, camera: store.stage.cameraNode)
                .frame(width: 760, height: 580)

            if let outcome = store.outcome, outcome.isWin, store.isResultAnimating {
                WinCelebrationOverlay(outcome: outcome)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: 760, height: 580)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("三维十二灯弹珠台")
        .accessibilityValue("亮灯 \(store.litLanes.count) 道，共 12 道")
    }
}

private struct PinballSceneHost: NSViewRepresentable {
    let scene: SCNScene
    let camera: SCNNode

    func makeNSView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.scene = scene
        view.pointOfView = camera
        view.backgroundColor = NSColor(calibratedRed: 0.012, green: 0.07, blue: 0.058, alpha: 1)
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isPlaying = true
        view.rendersContinuously = true
        view.preferredFramesPerSecond = 60
        view.wantsLayer = true
        view.layer?.cornerRadius = 18
        view.layer?.masksToBounds = true
        view.setAccessibilityLabel("三维弹珠台")
        return view
    }

    func updateNSView(_ nsView: SCNView, context: Context) {
        if nsView.scene !== scene { nsView.scene = scene }
        if nsView.pointOfView !== camera { nsView.pointOfView = camera }
    }
}

private struct WinCelebrationOverlay: View {
    let outcome: RoundOutcome

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            Canvas { context, size in
                let elapsed = timeline.date.timeIntervalSince(outcome.date)
                draw(&context, size: size, elapsed: elapsed)
            }
        }
        .frame(width: 760, height: 580)
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize, elapsed: Double) {
        let bigWin = outcome.multiplier >= 8 || outcome.payout >= 100
        if elapsed >= 0, elapsed < 0.38 {
            let t = elapsed / 0.38
            let strength = (bigWin ? 0.24 : 0.14) * (1 - t) * (1 - t)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.amber.opacity(strength)))
        }

        guard elapsed >= 0, elapsed < 2.0 else { return }
        let colors = [Palette.amber, Palette.coral, Palette.mint, Palette.cream]
        let count = bigWin ? 112 : 64
        let base = UInt64(outcome.round) &* 7919 &+ 17

        for index in 0..<count {
            let n = base &+ UInt64(index) &* 97
            let delay = randomUnit(n) * 0.28
            let age = elapsed - delay
            guard age > 0 else { continue }
            let life = 1.7
            guard age < life else { continue }

            let startX = 50 + CGFloat(randomUnit(n &+ 1)) * 660
            let startY = 30 + CGFloat(randomUnit(n &+ 2)) * 130
            let velocityX = (CGFloat(randomUnit(n &+ 3)) - 0.5) * 180
            let velocityY = 28 + CGFloat(randomUnit(n &+ 4)) * 130
            let x = startX + velocityX * CGFloat(age) + sin(CGFloat(age) * 7 + CGFloat(index)) * 12
            let y = startY + velocityY * CGFloat(age) + 220 * CGFloat(age * age)
            let fade = max(0, 1 - age / life)
            let width = 4.0 + CGFloat(randomUnit(n &+ 5)) * 5.0
            let height = 7.0 + CGFloat(randomUnit(n &+ 6)) * 6.0
            let angle = CGFloat(age) * (2.5 + CGFloat(randomUnit(n &+ 7)) * 5.0) + CGFloat(index)

            if index.isMultiple(of: 6) {
                // Little gold circle "coin" for a richer arcade payout.
                context.fill(
                    Path(ellipseIn: CGRect(x: x - width * 0.5, y: y - width * 0.5, width: width, height: width)),
                    with: .color(Palette.amber.opacity(fade * 0.85))
                )
                context.stroke(
                    Path(ellipseIn: CGRect(x: x - width * 0.5, y: y - width * 0.5, width: width, height: width)),
                    with: .color(Palette.cream.opacity(fade * 0.65)),
                    lineWidth: 1
                )
            } else {
                var piece = Path(CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
                piece = piece.applying(CGAffineTransform(rotationAngle: angle))
                piece = piece.applying(CGAffineTransform(translationX: x, y: y))
                context.fill(piece, with: .color(colors[index % colors.count].opacity(fade * 0.86)))
            }
        }
    }

    private func randomUnit(_ value: UInt64) -> Double {
        var x = value &+ 0x9E3779B97F4A7C15
        x = (x ^ (x >> 30)) &* 0xBF58476D1CE4E5B9
        x = (x ^ (x >> 27)) &* 0x94D049BB133111EB
        x = x ^ (x >> 31)
        return Double(x & 0xFFFFF) / Double(0xFFFFF)
    }
}
