import AppKit
import SwiftUI

struct ArcadeBackdrop: View {
    var body: some View {
        ZStack {
            Palette.bg
            LinearGradient(
                colors: [Color(hex: 0x0B241E), Color(hex: 0x061512), Color(hex: 0x030D0B)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Palette.mint.opacity(0.13), .clear],
                center: .topLeading,
                startRadius: 20,
                endRadius: 760
            )
            RadialGradient(
                colors: [Palette.amber.opacity(0.085), .clear],
                center: .bottomTrailing,
                startRadius: 20,
                endRadius: 700
            )

            GeometryReader { proxy in
                Canvas { context, size in
                    let step: CGFloat = 30
                    var dots = Path()
                    var column = 0
                    var x: CGFloat = 10
                    while x < size.width {
                        var row = 0
                        var y: CGFloat = 8
                        while y < size.height {
                            if (column * 7 + row * 3) % 5 == 0 {
                                dots.addEllipse(in: CGRect(x: x, y: y, width: 1.3, height: 1.3))
                            }
                            y += step
                            row += 1
                        }
                        x += step
                        column += 1
                    }
                    context.fill(dots, with: .color(Color.white.opacity(0.055)))

                    // A quiet beam of concentric arcs behind the cabinet.
                    let center = CGPoint(x: size.width * 0.5, y: size.height * 0.48)
                    for index in 0..<4 {
                        let radius = min(size.width, size.height) * (0.43 + CGFloat(index) * 0.11)
                        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                        context.stroke(
                            Path(ellipseIn: rect),
                            with: .color(Palette.cream.opacity(0.028)),
                            lineWidth: 1
                        )
                    }
                }
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea()
    }
}

struct LampSeal: View {
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle().fill(Palette.panelInset)
            Circle().strokeBorder(Palette.amber.opacity(0.5), lineWidth: 1)

            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let radius = canvasSize.width * 0.325
                for index in 0..<12 {
                    let angle = Double(index) / 12 * Double.pi * 2 - Double.pi / 2
                    let point = CGPoint(
                        x: center.x + CGFloat(cos(angle)) * radius,
                        y: center.y + CGFloat(sin(angle)) * radius
                    )
                    let dotSize = canvasSize.width * 0.075
                    let rect = CGRect(x: point.x - dotSize / 2, y: point.y - dotSize / 2, width: dotSize, height: dotSize)
                    let tint = index.isMultiple(of: 3) ? Palette.coral : Palette.amber
                    context.fill(Path(ellipseIn: rect), with: .color(tint))
                }
            }

            Text("12")
                .font(.numeric(size * 0.36, weight: .heavy))
                .foregroundStyle(Palette.cream)
                .offset(y: -0.5)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct HeaderView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        HStack(spacing: 12) {
            LampSeal(size: 44)
                .shadow(color: Palette.amber.opacity(0.42), radius: 12)

            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("十二灯")
                        .font(.display(28))
                        .foregroundStyle(Palette.cream)
                        .shadow(color: Palette.amber.opacity(0.28), radius: 12)
                    Text("三维弹珠台")
                        .font(.ui(16, weight: .semibold))
                        .foregroundStyle(Palette.cream.opacity(0.76))
                }
                EyebrowText(text: "LUCKY TWELVE · 3D PINBALL", tint: Palette.inkFaint)
            }

            Spacer(minLength: 16)

            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Circle().fill(Palette.mint).frame(width: 5, height: 5)
                    Text("每局存档")
                        .font(.ui(11, weight: .medium))
                        .foregroundStyle(Palette.inkMuted)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.045)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))

                Button {
                    store.showHelp()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "questionmark.circle")
                        Text("玩法")
                    }
                }
                .buttonStyle(OutlineButtonStyle(radius: 11, horizontalPadding: 12, verticalPadding: 8))
                .accessibilityIdentifier("help-button")

                Button {
                    store.toggleSound()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: store.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        Text(store.soundOn ? "音效 开" : "音效 关")
                    }
                }
                .buttonStyle(OutlineButtonStyle(
                    tint: store.soundOn ? Palette.cream : Palette.inkMuted,
                    radius: 11,
                    horizontalPadding: 12,
                    verticalPadding: 8
                ))
                .accessibilityLabel("音效")
                .accessibilityValue(store.soundOn ? "已开启" : "已关闭")
                .accessibilityIdentifier("sound-toggle")
            }
        }
        .padding(.leading, 72)
        .frame(height: 48)
    }
}

struct FooterView: View {
    var body: some View {
        HStack(spacing: 8) {
            Keycap(text: "空格")
            Text("落灯 · 锁定 · 按住拉杆 · 再来一局")
                .font(.ui(11, weight: .medium))
            Spacer()
            Text("纯娱乐机台 · 体验珠不可兑换 · 存档仅在本机")
                .font(.ui(11, weight: .medium))
        }
        .foregroundStyle(Palette.inkFaint)
        .frame(height: 20)
        .accessibilityElement(children: .combine)
    }
}

struct WindowConfigurator: NSViewRepresentable {
    final class Coordinator {
        var configuredWindowID: ObjectIdentifier?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        WindowProbeView(coordinator: context.coordinator)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                configure(window, coordinator: context.coordinator)
            }
        }
    }

    private func configure(_ window: NSWindow, coordinator: Coordinator) {
        let id = ObjectIdentifier(window)
        guard coordinator.configuredWindowID != id else { return }
        coordinator.configuredWindowID = id

        window.title = "十二灯 · 三维弹珠台"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isOpaque = true
        window.backgroundColor = NSColor(srgbRed: 0.024, green: 0.078, blue: 0.066, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua)
        window.tabbingMode = .disallowed
        window.minSize = NSSize(width: 1360, height: 880)
        window.collectionBehavior.insert(.fullScreenPrimary)

        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: "LuckyTwelve.didPlaceWindow") {
            window.setFrameAutosaveName("LuckyTwelveMainWindow")
            window.center()
            defaults.set(true, forKey: "LuckyTwelve.didPlaceWindow")
        } else {
            window.setFrameAutosaveName("LuckyTwelveMainWindow")
        }
    }
}

private final class WindowProbeView: NSView {
    weak var coordinator: WindowConfigurator.Coordinator?

    init(coordinator: WindowConfigurator.Coordinator) {
        self.coordinator = coordinator
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, let coordinator else { return }
        window.title = "十二灯 · 三维弹珠台"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isOpaque = true
        window.backgroundColor = NSColor(srgbRed: 0.024, green: 0.078, blue: 0.066, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua)
        window.tabbingMode = .disallowed
        window.minSize = NSSize(width: 1360, height: 880)
        window.collectionBehavior.insert(.fullScreenPrimary)

        _ = coordinator
    }
}

@MainActor
final class KeyboardMonitor {
    static let shared = KeyboardMonitor()
    private var monitor: Any?
    private weak var store: GameStore?

    func attach(store: GameStore) {
        self.store = store
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            let keyCode = event.keyCode
            let isRepeat = event.isARepeat
            let isKeyUp = event.type == .keyUp
            let hasCommandModifier = !event.modifierFlags.intersection([.command, .control, .option]).isEmpty
            let swallow = MainActor.assumeIsolated {
                self?.route(
                    keyCode: keyCode,
                    isRepeat: isRepeat,
                    hasCommandModifier: hasCommandModifier,
                    isKeyUp: isKeyUp
                ) ?? false
            }
            return swallow ? nil : event
        }
    }

    private func route(keyCode: UInt16, isRepeat: Bool, hasCommandModifier: Bool, isKeyUp: Bool) -> Bool {
        guard let store else { return false }
        if keyCode == 53 {
            if !isKeyUp, store.isHelpPresented {
                store.isHelpPresented = false
                return true
            }
            return false
        }

        guard keyCode == 49, !hasCommandModifier else { return false }
        if store.isHelpPresented { return false }
        if isKeyUp {
            if store.isCharging {
                store.releaseCharge()
                return true
            }
            return false
        }
        if !isRepeat {
            if store.phase == .armed {
                store.beginCharge()
            } else {
                store.primaryAction()
            }
        }
        return true
    }
}
