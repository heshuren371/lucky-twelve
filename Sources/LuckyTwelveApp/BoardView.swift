import LuckyTwelveCore
import SwiftUI

struct BoardView: View {
    @EnvironmentObject private var store: GameStore

    private var isShaking: Bool {
        store.phase == .result && store.isResultAnimating && (store.outcome?.isWin ?? false)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isShaking)) { timeline in
            GeometryReader { proxy in
                let scale = min(proxy.size.width / 760, proxy.size.height / 756)
                BoardCardView()
                    .frame(width: 760, height: 756)
                    .scaleEffect(scale, anchor: .center)
                    .offset(shakeOffset(at: timeline.date))
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
            }
        }
    }

    private func shakeOffset(at date: Date) -> CGSize {
        guard isShaking, let outcome = store.outcome else { return .zero }
        let elapsed = date.timeIntervalSince(outcome.date)
        guard elapsed >= 0, elapsed < 0.55 else { return .zero }
        let decay = max(0, 1 - elapsed / 0.55)
        let isBigWin = outcome.multiplier >= 8 || outcome.payout >= 100
        let amplitude = (isBigWin ? 4.6 : 2.1) * CGFloat(decay)
        return CGSize(
            width: sin(CGFloat(elapsed) * 76) * amplitude,
            height: cos(CGFloat(elapsed) * 59) * amplitude * 0.68
        )
    }
}

struct BoardCardView: View {
    @EnvironmentObject private var store: GameStore

    private var auraColor: Color {
        switch store.phase {
        case .ready:
            return Palette.amber.opacity(0.16)
        case .rolling:
            return Palette.amber.opacity(0.56)
        case .staking:
            return Palette.mint.opacity(0.5)
        case .armed:
            return (store.isCharging ? Palette.amber : Palette.coral).opacity(0.55)
        case .flight:
            return Palette.mint.opacity(0.46)
        case .result:
            return (store.outcome?.isWin == true ? Palette.amber : Palette.coral).opacity(0.5)
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        ZStack(alignment: .top) {
            shape.fill(
                LinearGradient(
                    colors: [Color(hex: 0x14372E), Color(hex: 0x0C251F), Color(hex: 0x081B17)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            VStack(spacing: 0) {
                BoardTopBar()
                    .padding(.horizontal, 22)
                    .frame(height: 26)

                MultiplierRailView()
                    .frame(width: 724, height: 100)
                    .padding(.top, 8)

                PlayfieldView()
                    .frame(width: 760, height: 580)
                    .padding(.top, 6)
            }
            .padding(.top, 14)

            shape.strokeBorder(
                LinearGradient(
                    colors: [Palette.cream.opacity(0.26), Palette.border.opacity(0.7)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1
            )

            MarqueeLightsView()
        }
        .frame(width: 760, height: 756)
        .clipShape(shape)
        .shadow(color: Palette.black.opacity(0.35), radius: 28, x: 0, y: 18)
        .shadow(color: auraColor, radius: 30, x: 0, y: 0)
        .animation(.easeInOut(duration: 0.28), value: store.phase)
    }
}

struct MarqueeLightsView: View {
    @EnvironmentObject private var store: GameStore

    private struct Bulb {
        let point: CGPoint
        let index: Int
    }

    private static let bulbs: [Bulb] = {
        var result: [Bulb] = []
        for i in 0..<18 {
            let x = 38 + (760 - 76) * CGFloat(i) / 17
            result.append(Bulb(point: CGPoint(x: x, y: 7), index: result.count))
        }
        for i in 0..<18 {
            let x = 38 + (760 - 76) * CGFloat(i) / 17
            result.append(Bulb(point: CGPoint(x: x, y: 749), index: result.count))
        }
        for i in 0..<12 {
            let y = 54 + (756 - 108) * CGFloat(i) / 11
            result.append(Bulb(point: CGPoint(x: 7, y: y), index: result.count))
            result.append(Bulb(point: CGPoint(x: 753, y: y), index: result.count))
        }
        return result
    }()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { timeline in
            Canvas { context, size in
                draw(&context, size: size, date: timeline.date)
            }
        }
        .frame(width: 760, height: 756)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize, date: Date) {
        let t = date.timeIntervalSinceReferenceDate
        let phase = store.phase
        let speed: Double = phase == .rolling ? 5.2 : 3.2
        let winParty = phase == .result && store.isResultAnimating && (store.outcome?.isWin ?? false)
        let winElapsed = store.outcome.map { max(0, date.timeIntervalSince($0.date)) } ?? 0

        for bulb in Self.bulbs {
            let dx = bulb.point.x - size.width / 2
            let dy = bulb.point.y - size.height / 2
            let angle = atan2(dy, dx)
            let wave = (sin(angle - t * speed) + 1) / 2
            var intensity = 0.14 + 0.86 * pow(wave, 2.8)
            if phase == .ready { intensity = min(intensity, 0.68) }
            if phase == .result && !winParty { intensity *= 0.68 }
            if winParty {
                let beat = sin(winElapsed * 29 + angle * 0.6) > 0 ? 1.0 : 0.22
                intensity = max(intensity, beat)
            }

            let tint = bulb.index % 3 == 0 ? Palette.coral : Palette.amber
            let c = bulb.point
            context.fill(
                Path(ellipseIn: CGRect(x: c.x - 4.8, y: c.y - 4.8, width: 9.6, height: 9.6)),
                with: .color(tint.opacity(0.075 + 0.15 * intensity))
            )
            context.fill(
                Path(ellipseIn: CGRect(x: c.x - 2.35, y: c.y - 2.35, width: 4.7, height: 4.7)),
                with: .color(tint.opacity(0.24 + 0.72 * intensity))
            )
            context.fill(
                Path(ellipseIn: CGRect(x: c.x - 0.9, y: c.y - 1.0, width: 1.7, height: 1.3)),
                with: .color(Palette.cream.opacity(0.22 + 0.58 * intensity))
            )
        }
    }
}

struct BoardTopBar: View {
    @EnvironmentObject private var store: GameStore

    private var status: (text: String, tint: Color) {
        switch store.phase {
        case .ready:
            return ("等待开局", Palette.inkMuted)
        case .rolling:
            return ("倍率灯运行中", Palette.amber)
        case .staking:
            return ("已落灯 · 可加码", Palette.mint)
        case .armed:
            return store.isCharging
                ? ("蓄力中 · 松手弹射", Palette.amber)
                : ("已上膛 · 按住蓄力", Palette.coral)
        case .flight:
            return ("弹珠运行中", Palette.mint)
        case .result:
            return (store.outcome?.isWin == true ? "接住了！" : "没接住", store.outcome?.isWin == true ? Palette.amber : Palette.coral)
        }
    }

    private var showsWarmTag: Bool {
        if store.phase == .result { return store.outcome?.usedWarmLamp == true }
        return store.warmLampActive
    }

    var body: some View {
        HStack(spacing: 9) {
            Text("第 \(store.displayRound) 局")
                .font(.numeric(19, weight: .bold))
                .foregroundStyle(Palette.cream)
                .contentTransition(.numericText())
                .animation(.snappy(duration: 0.2), value: store.displayRound)

            Rectangle().fill(Palette.border.opacity(0.65)).frame(width: 1, height: 12)

            Circle().fill(status.tint).frame(width: 5, height: 5)
            Text(status.text)
                .font(.ui(11, weight: .semibold))
                .foregroundStyle(status.tint)
                .contentTransition(.opacity)

            Spacer(minLength: 6)

            if showsWarmTag {
                HStack(spacing: 4) {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 8, weight: .bold))
                    Text("暖灯 上限+1")
                }
                .font(.ui(10, weight: .bold))
                .foregroundStyle(Palette.amber)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Palette.amber.opacity(0.11)))
                .overlay(Capsule().strokeBorder(Palette.amber.opacity(0.25), lineWidth: 1))
                .transition(.opacity)
            }

            if store.phase == .ready || store.phase == .rolling {
                Text("12 灯道")
                    .font(.ui(10, weight: .semibold))
                    .foregroundStyle(Palette.inkFaint)
            } else {
                Text("亮 \(store.litLanes.count) / 12")
                    .font(.numeric(14, weight: .bold))
                    .foregroundStyle(store.litLanes.isEmpty ? Palette.inkFaint : Palette.amber)
                    .contentTransition(.numericText())
            }
        }
        .frame(height: 26)
        .animation(.easeInOut(duration: 0.16), value: store.phase)
        .accessibilityElement(children: .combine)
    }
}

enum MultiplierTileState: Equatable {
    case idle, sweeping, locked, dimmed
}

struct MultiplierRailView: View {
    @EnvironmentObject private var store: GameStore

    private func state(for index: Int, option: Int) -> MultiplierTileState {
        switch store.phase {
        case .ready:
            return .idle
        case .rolling:
            return store.rollIndex == index ? .sweeping : .idle
        case .staking, .armed, .flight, .result:
            return store.multiplier == option ? .locked : .dimmed
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(RoundRules.multiplierOptions.enumerated()), id: \.offset) { index, option in
                MultiplierTile(
                    option: option,
                    lightRange: store.lightCountRange(for: option),
                    state: state(for: index, option: option)
                )
            }
        }
    }
}

struct MultiplierTile: View {
    let option: Int
    let lightRange: ClosedRange<Int>
    let state: MultiplierTileState

    private var lightCountText: String {
        lightRange.lowerBound == lightRange.upperBound
            ? "亮 \(lightRange.lowerBound) 灯"
            : "亮 \(lightRange.lowerBound)–\(lightRange.upperBound) 灯"
    }

    private var isHot: Bool { state == .sweeping || state == .locked }
    private var topLabel: String {
        switch state {
        case .sweeping: return "现在"
        case .locked: return "本局"
        case .idle, .dimmed: return "倍率"
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let topColor = state == .locked ? Color(hex: 0xFFD278) : Palette.amber
        let bottomColor = state == .locked ? Color(hex: 0xF1A73F) : Color(hex: 0xF8B74B)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Text(topLabel)
                    .font(.eyebrow(9))
                    .tracking(1.5)
                Spacer(minLength: 0)
                Circle()
                    .fill(isHot ? Palette.inkDark.opacity(0.68) : Palette.amber.opacity(0.38))
                    .frame(width: 6, height: 6)
                    .shadow(color: isHot ? Palette.inkDark.opacity(0.2) : .clear, radius: 2)
            }

            Spacer(minLength: 1)

            Text("\(option)×")
                .font(.numeric(46, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 1)

            HStack(spacing: 4) {
                Text(lightCountText)
                    .font(.ui(11, weight: .bold))
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(isHot ? Palette.inkDark : Palette.cream.opacity(0.86))
        .background(
            shape.fill(
                LinearGradient(
                    colors: isHot
                        ? [topColor, bottomColor]
                        : [Color(hex: 0x0C2620), Color(hex: 0x091E19)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        )
        .overlay(
            shape.strokeBorder(
                isHot ? Color.white.opacity(0.3) : Color.white.opacity(0.10),
                lineWidth: 1
            )
        )
        .overlay(alignment: .top) {
            if isHot {
                Capsule()
                    .fill(Color.white.opacity(0.25))
                    .frame(width: 54, height: 3)
                    .offset(y: 5)
            }
        }
        .scaleEffect(state == .sweeping ? 1.03 : 1)
        .opacity(state == .dimmed ? 0.53 : 1)
        .shadow(color: isHot ? Palette.amber.opacity(0.24) : .clear, radius: 20, x: 0, y: 6)
        .animation(.easeOut(duration: 0.035), value: state)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((lightRange.lowerBound == lightRange.upperBound
            ? "倍率 \(option) 倍，亮 \(lightRange.lowerBound) 盏灯"
            : "倍率 \(option) 倍，随机亮 \(lightRange.lowerBound) 到 \(lightRange.upperBound) 盏灯"))
        .accessibilityValue(topLabel)
    }
}