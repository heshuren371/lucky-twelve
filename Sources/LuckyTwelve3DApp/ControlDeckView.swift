import LuckyTwelveCore
import SwiftUI

struct ControlDeckView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                EyebrowText(text: "操作台 · CONTROL DECK", tint: Palette.inkFaint)
                Spacer()
                Text("单机 · 本地")
                    .font(.ui(10, weight: .medium))
                    .foregroundStyle(Palette.inkFaint)
            }
            .padding(.bottom, 10)

            FlowStepsView(phase: store.phase)
                .padding(.bottom, 16)

            DeckContent()
                .id(store.phase)
                // Do not cross-fade deck swaps. Both decks own a large button in
                // the same place, so an overlap briefly looks like ghosted text.
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panelSurface(radius: 24)
    }
}

struct FlowStepsView: View {
    let phase: GamePhase

    private var states: [FlowStepState] {
        switch phase {
        case .ready, .rolling:
            return [.current, .pending, .pending]
        case .staking:
            return [.done, .current, .pending]
        case .armed, .flight:
            return [.done, .done, .current]
        case .result:
            return [.done, .done, .done]
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { index in
                FlowStepBadge(number: index + 1, title: ["落灯", "加码", "弹射"][index], state: states[index])
                if index < 2 {
                    Rectangle()
                        .fill(states[index] == .done ? Palette.mint.opacity(0.55) : Palette.border.opacity(0.7))
                        .frame(height: 1)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(height: 24)
    }
}

enum FlowStepState {
    case done, current, pending
}

struct FlowStepBadge: View {
    let number: Int
    let title: String
    let state: FlowStepState

    var body: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(circleFill)
                    .frame(width: 20, height: 20)
                    .overlay(Circle().strokeBorder(circleBorder, lineWidth: 1))
                if state == .done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .black))
                        .foregroundStyle(Palette.mint)
                } else {
                    Text("\(number)")
                        .font(.numeric(12, weight: .bold))
                        .foregroundStyle(state == .current ? Palette.inkDark : Palette.inkFaint)
                }
            }
            Text(title)
                .font(.ui(11, weight: .bold))
                .foregroundStyle(labelColor)
                .fixedSize()
        }
    }

    private var circleFill: Color {
        switch state {
        case .done: return Palette.mint.opacity(0.13)
        case .current: return Palette.amber
        case .pending: return Color.white.opacity(0.03)
        }
    }

    private var circleBorder: Color {
        switch state {
        case .done: return Palette.mint.opacity(0.5)
        case .current: return Color.white.opacity(0.35)
        case .pending: return Palette.border.opacity(0.8)
        }
    }

    private var labelColor: Color {
        switch state {
        case .done: return Palette.inkMuted
        case .current: return Palette.cream
        case .pending: return Palette.inkFaint
        }
    }
}

struct DeckContent: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        switch store.phase {
        case .ready: ReadyDeck()
        case .rolling: RollingDeck()
        case .staking: StakingDeck()
        case .armed: ArmedDeck()
        case .flight: FlightDeck()
        case .result: ResultDeck()
        }
    }
}

// MARK: - Shared pieces

struct PrimaryActionButton: View {
    let title: String
    var key: String? = "空格"
    var tint: Color = Palette.coral
    var symbol: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 14, weight: .bold))
                }
                Text(title)
                    .font(.ui(16, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Spacer(minLength: 4)
                if let key {
                    Keycap(
                        text: key,
                        foreground: Palette.cream,
                        fill: Palette.inkDark.opacity(0.94),
                        border: Palette.cream.opacity(0.32),
                        fontSize: 11,
                        horizontalPadding: 9,
                        verticalPadding: 5
                    )
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryArcadeButtonStyle(tint: tint, verticalPadding: 15))
        .accessibilityLabel(title)
        .accessibilityIdentifier("primary-action")
    }
}

struct MiniLampStrip: View {
    let litLanes: Set<Int>
    var landingLane: Int? = nil
    var landedWin: Bool = false

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<BoardGeometry.laneCount, id: \.self) { index in
                let isLit = litLanes.contains(index)
                let isLanding = landingLane == index
                let fill: Color = isLanding
                    ? (landedWin ? Palette.red : Palette.coralDeep)
                    : (isLit ? Palette.red : Color.white.opacity(0.09))
                RoundedRectangle(cornerRadius: 2.6, style: .continuous)
                    .fill(fill)
                    .frame(maxWidth: .infinity)
                    .frame(height: 9)
                    .overlay(
                        RoundedRectangle(cornerRadius: 2.6, style: .continuous)
                            .strokeBorder(isLanding ? Palette.cream.opacity(0.85) : Color.clear, lineWidth: 1.2)
                    )
                    .shadow(color: (isLit || isLanding) ? Palette.red.opacity(0.55) : .clear, radius: 4, x: 0, y: 0)
            }
        }
        .accessibilityHidden(true)
    }
}

struct HeldRoundTicket: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 0) {
                TicketCell(caption: "倍率", value: "×\(store.multiplier ?? 0)", tint: Palette.amber)
                TicketDivider()
                TicketCell(caption: "亮灯", value: "\(store.litLanes.count) 道")
                TicketDivider()
                TicketCell(caption: "总押", value: "\(store.wager) 颗")
            }

            MiniLampStrip(litLanes: store.litLanes)

            HStack(alignment: .firstTextBaseline) {
                Text("落进亮灯道，返还")
                    .font(.ui(11, weight: .medium))
                    .foregroundStyle(Palette.inkMuted)
                Spacer(minLength: 6)
                Text("\(store.possiblePayout) 颗")
                    .font(.numeric(23, weight: .heavy))
                    .foregroundStyle(Palette.amber)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Palette.panelInset)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.075), lineWidth: 1)
        )
    }
}

struct TicketCell: View {
    let caption: String
    let value: String
    var tint: Color = Palette.cream

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(caption)
                .font(.ui(10, weight: .semibold))
                .foregroundStyle(Palette.inkMuted)
            Text(value)
                .font(.numeric(27, weight: .heavy))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TicketDivider: View {
    var body: some View {
        Rectangle()
            .fill(Palette.border.opacity(0.6))
            .frame(width: 1, height: 31)
            .padding(.horizontal, 9)
    }
}

struct WarmNotice: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 11, weight: .bold))
            Text(text)
                .font(.ui(11, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Palette.amber)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Palette.amber.opacity(0.085))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Palette.amber.opacity(0.2), lineWidth: 1)
        )
    }
}

// MARK: - READY

struct ReadyDeck: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            EyebrowText(text: "READY · 第 \(store.nextRound) 局", tint: Palette.inkFaint)
                .padding(.bottom, 9)

            Text("投五颗，开摇。")
                .font(.display(38))
                .foregroundStyle(Palette.cream)
                .padding(.bottom, 10)

            Text("先交 5 颗体验珠入局。倍率灯在 2×–10× 间飞快来回跳；落灯后看准亮起红灯的通道。")
                .font(.ui(13, weight: .medium))
                .foregroundStyle(Palette.inkMuted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 16)

            VStack(spacing: 11) {
                ReadyStepRow(number: "01", title: "五颗入局", detail: "交付 5 颗，倍率灯开跑")
                ReadyStepRow(number: "02", title: "落灯定倍", detail: "看准时机，停在哪格算哪格")
                ReadyStepRow(number: "03", title: "看灯加码", detail: "最高押 99 颗，看准亮红灯的道")
                ReadyStepRow(number: "04", title: "拉杆发射", detail: "按住拉杆往下拉，松手把弹珠弹上弧轨")
            }
            .padding(13)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Palette.panelInset)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
            )

            if store.warmLampActive {
                WarmNotice(text: "暖灯生效中 · 2×–6× 本局停灯后亮灯上限 +1")
                    .padding(.top, 12)
            }

            Spacer(minLength: 16)

            PrimaryActionButton(
                title: store.balance >= RoundRules.baseBet ? "投入 5 颗 · 开始摇灯" : "领取 50 颗补给 · 直接开摇",
                tint: Palette.coral,
                symbol: "play.fill"
            ) {
                store.primaryAction()
            }

            Text(store.balance >= RoundRules.baseBet
                 ? "这一手，从 5 颗开始；押注会在落灯后继续。"
                 : "弹珠不够 5 颗了。点上面的按钮，免费领 50 颗再开摇。")
                .font(.ui(11, weight: .medium))
                .foregroundStyle(Palette.inkFaint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct ReadyStepRow: View {
    let number: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 10) {
            Text(number)
                .font(.mono(9, weight: .bold))
                .foregroundStyle(Palette.amber)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Palette.amber.opacity(0.12)))
                .overlay(Circle().strokeBorder(Palette.amber.opacity(0.25), lineWidth: 1))
            Text(title)
                .font(.ui(12, weight: .bold))
                .foregroundStyle(Palette.cream)
                .frame(width: 56, alignment: .leading)
            Text(detail)
                .font(.ui(11, weight: .medium))
                .foregroundStyle(Palette.inkMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.84)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - ROLLING

struct RollingDeck: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 7) {
                    EyebrowText(text: "STEP 01 · 落灯", tint: Palette.amber)
                    Text("看准，落灯。")
                        .font(.display(34))
                        .foregroundStyle(Palette.cream)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text("现在摇到")
                        .font(.ui(10, weight: .semibold))
                        .foregroundStyle(Palette.inkMuted)
                    Text("×\(store.candidateMultiplier)")
                        .font(.numeric(54, weight: .heavy))
                        .foregroundStyle(Palette.amber)
                        .lineLimit(1)
                }
            }
            .padding(.bottom, 12)

            Text("按「落灯」就定格当前倍率。倍率越高，亮灯越少；停在 10×，通常只剩 1 盏灯。")
                .font(.ui(13, weight: .medium))
                .foregroundStyle(Palette.inkMuted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 16)

            HStack(spacing: 8) {
                Image(systemName: "scope")
                    .font(.system(size: 13, weight: .semibold))
                Text("灯提速了 —— 盯准一格，手快按下。")
                    .font(.ui(11, weight: .semibold))
            }
            .foregroundStyle(Palette.cream.opacity(0.68))
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.white.opacity(0.035))
            )

            if store.warmLampActive {
                WarmNotice(text: "暖灯生效中 · 2×–6× 落灯后亮灯上限 +1")
                    .padding(.top, 10)
            }

            Spacer(minLength: 16)

            PrimaryActionButton(title: "落灯！", tint: Palette.amber, symbol: "stop.fill") {
                store.primaryAction()
            }

            Text("灯很快，看准那一格再按空格落灯。")
                .font(.ui(11, weight: .medium))
                .foregroundStyle(Palette.inkFaint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - STAKING

struct StakingDeck: View {
    @EnvironmentObject private var store: GameStore

    private var multiplier: Int { store.multiplier ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            EyebrowText(text: "STEP 02 · 加码", tint: Palette.mint)
                .padding(.bottom, 8)

            HStack(alignment: .center, spacing: 12) {
                Text("×\(multiplier)")
                    .font(.numeric(68, weight: .heavy))
                    .foregroundStyle(Palette.amber)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                VStack(alignment: .leading, spacing: 6) {
                    Text("亮 \(store.litLanes.count) 道灯")
                        .font(.ui(14, weight: .bold))
                        .foregroundStyle(Palette.cream)
                    MiniLampStrip(litLanes: store.litLanes)
                        .frame(maxWidth: 170)
                }
                Spacer(minLength: 0)
            }
            .padding(.bottom, 6)

            Text("要加，就加到 99。")
                .font(.display(28))
                .foregroundStyle(Palette.cream)
                .padding(.bottom, 5)

            Text("本局押注 5–99 颗。中奖按锁定倍率返还全部押注，落空则本局押注归机台。")
                .font(.ui(12, weight: .medium))
                .foregroundStyle(Palette.inkMuted)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)

            WagerBox()
                .padding(.bottom, 10)

            PayoutPreview(multiplier: multiplier, wager: store.wager)

            Spacer(minLength: 12)

            PrimaryActionButton(title: "锁定押注 · 去弹射", tint: Palette.mint, symbol: "arrow.right") {
                store.primaryAction()
            }

            Text("加码会立刻从余额扣除；锁住之前，可以按 −1 或「重设 5」撤回。")
                .font(.ui(11, weight: .medium))
                .foregroundStyle(Palette.inkFaint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct WagerBox: View {
    @EnvironmentObject private var store: GameStore

    private var canAdd: Bool { store.wager < RoundRules.maxBet && store.balance > 0 }
    private var canSubtract: Bool { store.wager > RoundRules.baseBet }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("本局总押注")
                    .font(.ui(11, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted)
                Spacer()
                Text("余额 \(store.balance) 颗")
                    .font(.ui(10, weight: .medium))
                    .foregroundStyle(Palette.inkFaint)
                if store.wager > RoundRules.baseBet {
                    Button("重设 5") { store.resetWagerToBase() }
                        .buttonStyle(.plain)
                        .font(.ui(10, weight: .semibold))
                        .foregroundStyle(Palette.mint)
                        .accessibilityIdentifier("wager-reset")
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(store.wager)")
                    .font(.numeric(50, weight: .heavy))
                    .foregroundStyle(Palette.cream)
                    .contentTransition(.numericText(value: Double(store.wager)))
                    .animation(.snappy(duration: 0.16), value: store.wager)
                Text("颗")
                    .font(.ui(13, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted)
                Spacer()
                Text("上限 99")
                    .font(.mono(10, weight: .bold))
                    .foregroundStyle(Palette.inkFaint)
            }

            HStack(spacing: 6) {
                WagerButton(label: "−1", disabled: !canSubtract, width: nil) {
                    store.adjustWager(by: -1)
                }
                .accessibilityIdentifier("wager-minus-1")

                WagerButton(label: "+1", disabled: !canAdd, width: nil) {
                    store.adjustWager(by: 1)
                }
                .accessibilityIdentifier("wager-add-1")

                WagerButton(label: "+5", disabled: !canAdd, width: nil) {
                    store.adjustWager(by: 5)
                }
                .accessibilityIdentifier("wager-add-5")

                WagerButton(label: "+10", disabled: !canAdd, width: nil) {
                    store.adjustWager(by: 10)
                }
                .accessibilityIdentifier("wager-add-10")

                WagerButton(label: "押满", disabled: !canAdd, width: 60) {
                    store.maxWager()
                }
                .accessibilityIdentifier("wager-max")
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Palette.panelInset)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.075), lineWidth: 1)
        )
    }
}

struct WagerButton: View {
    let label: String
    let disabled: Bool
    var width: CGFloat?
    let action: () -> Void

    var body: some View {
        Button(label, action: action)
            .buttonStyle(OutlineButtonStyle(
                tint: Palette.cream,
                fill: Color.white.opacity(0.05),
                border: Color.white.opacity(0.115),
                radius: 10,
                horizontalPadding: 7,
                verticalPadding: 8
            ))
            .frame(maxWidth: width == nil ? .infinity : nil)
            .frame(width: width)
            .disabled(disabled)
            .opacity(disabled ? 0.33 : 1)
    }
}

struct PayoutPreview: View {
    let multiplier: Int
    let wager: Int

    private var payout: Int { multiplier * wager }

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text("中奖可得")
                    .font(.ui(10, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted)
                Text("×\(multiplier) × \(wager) 颗")
                    .font(.ui(12, weight: .semibold))
                    .foregroundStyle(Palette.cream.opacity(0.74))
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(payout) 颗")
                    .font(.numeric(35, weight: .heavy))
                    .foregroundStyle(Palette.amber)
                    .contentTransition(.numericText(value: Double(payout)))
                    .animation(.snappy(duration: 0.16), value: payout)
                Text("净赚 +\(payout - wager)")
                    .font(.ui(10, weight: .semibold))
                    .foregroundStyle(Palette.mint)
                    .contentTransition(.numericText(value: Double(payout - wager)))
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.mint.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Palette.mint.opacity(0.16), lineWidth: 1)
        )
    }
}

// MARK: - ARMED

struct ArmedDeck: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            EyebrowText(text: "STEP 03 · 拉杆", tint: Palette.coral)
                .padding(.bottom, 8)

            Text("拉下去，松手发射。")
                .font(.display(34))
                .foregroundStyle(Palette.cream)
                .padding(.bottom, 8)

            Text("按住空格或按钮把右侧拉杆往下拉，松手发射。拉得太轻，弹珠会沿弧形轨道滚回拉杆位，可以再拉一次。落进亮灯通道，就按 ×\(store.multiplier ?? 0) 返还 \(store.possiblePayout) 颗。")
                .font(.ui(13, weight: .medium))
                .foregroundStyle(Palette.inkMuted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)

            if let notice = store.launchNotice {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(notice)
                        .font(.ui(11.5, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Palette.coral)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.coral.opacity(0.1)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.coral.opacity(0.24), lineWidth: 1))
                .padding(.bottom, 10)
                .accessibilityIdentifier("launch-notice")
            }

            HeldRoundTicket()

            PowerGaugeView()
                .padding(.top, 10)

            Spacer(minLength: 12)

            Button {
                store.returnToStaking()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 9, weight: .bold))
                    Text("返回改押注")
                }
            }
            .buttonStyle(OutlineButtonStyle(
                tint: Palette.inkMuted,
                fill: .clear,
                border: Palette.border.opacity(0.75),
                radius: 10,
                horizontalPadding: 11,
                verticalPadding: 7
            ))
            .frame(maxWidth: .infinity)
            .padding(.bottom, 8)
            .accessibilityIdentifier("return-to-staking")

            ChargeLaunchControl()

            Text("拉杆只决定冲劲；一进钉子板，落哪条道全看碰撞。")
                .font(.ui(11, weight: .medium))
                .foregroundStyle(Palette.inkFaint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct PowerGaugeView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !store.isCharging)) { timeline in
            let power = store.isCharging ? store.chargePower(at: timeline.date) : 0
            let minimumPower = PinballTable3D.minimumPowerForPlayfield
            let hasEnoughPower = power >= minimumPower

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(store.isCharging ? (hasEnoughPower ? "够力了 · 松手发射" : "太轻，再压一点") : "按住拉杆蓄力")
                        .font(.ui(11, weight: .bold))
                        .foregroundStyle(store.isCharging ? Palette.amber : Palette.inkMuted)
                    Spacer(minLength: 0)
                    Text("\(Int((power * 100).rounded()))%")
                        .font(.numeric(24, weight: .heavy))
                        .foregroundStyle(store.isCharging ? Palette.amber : Palette.inkFaint)
                }

                GeometryReader { proxy in
                    let width = proxy.size.width
                    let fillWidth = width * CGFloat(power)
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.075))
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Palette.mint, Palette.amber, Palette.coral],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(0, fillWidth))
                        if power > 0.005 {
                            Circle()
                                .fill(Palette.cream)
                                .frame(width: 10, height: 10)
                                .shadow(color: Palette.black.opacity(0.35), radius: 2)
                                .offset(x: min(width - 10, max(0, fillWidth - 5)))
                        }
                    }
                    .frame(height: 12)
                    .overlay {
                        Canvas { context, size in
                            for index in 1..<4 {
                                let x = size.width * CGFloat(index) / 4
                                var tick = Path()
                                tick.move(to: CGPoint(x: x, y: 2))
                                tick.addLine(to: CGPoint(x: x, y: size.height - 2))
                                context.stroke(tick, with: .color(Palette.bg.opacity(0.55)), lineWidth: 1)
                            }
                            let lineX = size.width * CGFloat(minimumPower)
                            var limit = Path()
                            limit.move(to: CGPoint(x: lineX, y: 0))
                            limit.addLine(to: CGPoint(x: lineX, y: size.height))
                            context.stroke(limit, with: .color(Palette.cream.opacity(0.75)), lineWidth: 1.5)
                        }
                        .allowsHitTesting(false)
                    }
                }
                .frame(height: 12)

                HStack {
                    Text("轻拉")
                    Spacer(minLength: 0)
                    Text("够力线 \(Int((minimumPower * 100).rounded()))%")
                        .foregroundStyle(Palette.cream.opacity(0.58))
                    Spacer(minLength: 0)
                    Text("重拉")
                }
                .font(.ui(10, weight: .semibold))
                .foregroundStyle(Palette.inkFaint)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Palette.panelInset)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.075), lineWidth: 1)
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("拉杆蓄力条")
        .accessibilityValue(store.isCharging ? "拉杆蓄力中，松开空格或鼠标即可发射" : "尚未拉动拉杆")
    }
}

struct ChargeLaunchControl: View {
    @EnvironmentObject private var store: GameStore
    @State private var isPressing = false

    private var tint: Color { store.isCharging ? Palette.amber : Palette.coral }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        HStack(spacing: 9) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 14, weight: .bold))
            Text(store.isCharging ? "松开就发射！" : "按住拉杆 · 松手发射")
                .font(.ui(16, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Spacer(minLength: 4)
            Keycap(
                text: "空格",
                foreground: Palette.cream,
                fill: Palette.inkDark.opacity(0.94),
                border: Palette.cream.opacity(0.32),
                fontSize: 11,
                horizontalPadding: 9,
                verticalPadding: 5
            )
        }
        .foregroundStyle(Palette.inkDark)
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .frame(maxWidth: .infinity)
        .background(
            shape.fill(
                LinearGradient(
                    colors: [tint.opacity(0.96), tint],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .shadow(color: Palette.black.opacity(0.6), radius: 0, x: 0, y: isPressing ? 1 : 4)
            .shadow(color: tint.opacity(0.28), radius: 18, x: 0, y: 6)
        )
        .overlay(
            shape.strokeBorder(Color.white.opacity(0.32), lineWidth: 0.8)
                .blendMode(.softLight)
        )
        .offset(y: isPressing ? 3 : 0)
        .scaleEffect(isPressing ? 0.992 : 1)
        .animation(.easeOut(duration: 0.08), value: isPressing)
        .contentShape(shape)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isPressing else { return }
                    isPressing = true
                    store.beginCharge()
                }
                .onEnded { _ in
                    isPressing = false
                    store.releaseCharge()
                }
        )
        .onDisappear {
            if isPressing {
                isPressing = false
                store.cancelCharge()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(store.isCharging ? "松开就发射" : "按住拉杆，松手发射")
        .accessibilityHint("按住空格或鼠标左键把右侧拉杆往下拉，松开后弹射。拉得太轻，弹珠会滚回来。")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("charge-control")
        .accessibilityAction(named: Text("以 75% 力度发射")) {
            store.launch(power: 0.75)
        }
    }
}

// MARK: - FLIGHT

struct FlightDeck: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            EyebrowText(text: "弹珠运行中 · 屏住呼吸", tint: Palette.mint)
                .padding(.bottom, 8)

            Text("落哪一盏？")
                .font(.display(36))
                .foregroundStyle(Palette.cream)
                .padding(.bottom, 8)

            Text("已亮 \(store.litLanes.count) 道红灯，押了 \(store.wager) 颗。\n弹珠在钉子板上自己碰撞——落哪条道，全看钉子。")
                .font(.ui(13, weight: .medium))
                .foregroundStyle(Palette.inkMuted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 14)

            HeldRoundTicket()

            HStack(spacing: 9) {
                ProgressView()
                    .controlSize(.small)
                    .tint(Palette.amber)
                Text("弹珠正在钉子板上噼啪下落…")
                    .font(.ui(12, weight: .semibold))
                    .foregroundStyle(Palette.amber.opacity(0.9))
                Spacer()
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Palette.amber.opacity(0.065))
            )
            .padding(.top, 12)

            Spacer(minLength: 14)

            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                Text("没有瞄准线 · 全看钉子")
            }
            .font(.ui(13, weight: .bold))
            .foregroundStyle(Palette.red.opacity(0.9))
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Palette.red.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Palette.red.opacity(0.22), lineWidth: 1)
            )

            Text("落进亮灯道就中奖；拉得太轻会滚回拉杆。")
                .font(.ui(11, weight: .medium))
                .foregroundStyle(Palette.inkFaint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - RESULT

struct ResultDeck: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        if let outcome = store.outcome {
            ResultDeckContent(outcome: outcome)
        } else {
            EmptyView()
        }
    }
}

struct ResultDeckContent: View {
    @EnvironmentObject private var store: GameStore
    let outcome: RoundOutcome

    private var isBigWin: Bool {
        outcome.isWin && (outcome.payout >= 100 || outcome.multiplier >= 8)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    EyebrowText(text: "第 \(outcome.round) 局 · 结算", tint: Palette.inkFaint)
                    if isBigWin {
                        PillTag(text: "大丰收", tint: Palette.amber, filled: true)
                    }
                    Text(outcome.isWin ? "接住了！" : "差一点。")
                        .font(.display(42))
                        .foregroundStyle(outcome.isWin ? Palette.amber : Palette.cream)
                        .shadow(color: outcome.isWin ? Palette.amber.opacity(0.4) : .clear, radius: 18)
                }
                Spacer(minLength: 5)
                OutcomeStamp(isWin: outcome.isWin)
            }
            .padding(.bottom, 12)

            if outcome.isWin {
                winSummary
            } else {
                lossSummary
            }

            Spacer(minLength: 12)

            PrimaryActionButton(
                title: store.balance >= RoundRules.baseBet ? "再开一局 · 投 5 颗" : "领取补给 · 再来一局",
                tint: outcome.isWin ? Palette.amber : Palette.coral,
                symbol: "arrow.clockwise"
            ) {
                store.primaryAction()
            }

            Text(store.balance >= RoundRules.baseBet
                 ? "下一局，重新摇倍率。"
                 : "余额不足 5 颗时，会自动送你 50 颗补给珠。")
                .font(.ui(11, weight: .medium))
                .foregroundStyle(Palette.inkFaint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var winSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("中奖返还")
                    .font(.ui(10, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("+\(outcome.payout)")
                        .font(.numeric(70, weight: .heavy))
                        .foregroundStyle(Palette.amber)
                        .shadow(color: Palette.amber.opacity(0.36), radius: 16)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .contentTransition(.numericText(value: Double(outcome.payout)))
                    Text("颗")
                        .font(.ui(15, weight: .semibold))
                        .foregroundStyle(Palette.cream.opacity(0.68))
                }
                Text("×\(outcome.multiplier) × \(outcome.wager) 颗押注 = \(outcome.payout) 颗 · 净赚 +\(outcome.net)")
                    .font(.ui(11, weight: .semibold))
                    .foregroundStyle(Palette.mint)
            }

            VStack(alignment: .leading, spacing: 6) {
                MiniLampStrip(litLanes: Set(outcome.litLanes), landingLane: outcome.lane, landedWin: true)
                Text("弹珠落在灯 \(String(format: "%02d", outcome.lane + 1))，正好是亮灯道。")
                    .font(.ui(11, weight: .medium))
                    .foregroundStyle(Palette.inkMuted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Palette.panelInset)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
            )

            if outcome.usedWarmLamp {
                WarmNotice(text: "暖灯生效 · 这一局亮了 \(outcome.litLanes.count) 道灯；连败计数已清零。")
            } else if store.lossStreak == 0 && outcome.multiplier >= 4 {
                Text("连败已清零 · 下一局重新攒暖灯。")
                    .font(.ui(11, weight: .medium))
                    .foregroundStyle(Palette.inkFaint)
            }
        }
    }

    private var lossSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("押注落空")
                        .font(.ui(10, weight: .semibold))
                        .foregroundStyle(Palette.inkMuted)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("−\(outcome.wager)")
                            .font(.numeric(58, weight: .heavy))
                            .foregroundStyle(Palette.inkMuted.opacity(0.84))
                        Text("颗")
                            .font(.ui(14, weight: .semibold))
                            .foregroundStyle(Palette.inkMuted)
                    }
                }
                Spacer(minLength: 0)
                Text("本局已归机台")
                    .font(.ui(11, weight: .semibold))
                    .foregroundStyle(Palette.inkFaint)
            }

            VStack(alignment: .leading, spacing: 6) {
                MiniLampStrip(litLanes: Set(outcome.litLanes), landingLane: outcome.lane, landedWin: false)
                Text("弹珠落在灯 \(String(format: "%02d", outcome.lane + 1))，这一道没亮。")
                    .font(.ui(11, weight: .medium))
                    .foregroundStyle(Palette.inkMuted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Palette.panelInset)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
            )

            WarmResultNotice(streak: store.lossStreak, usedWarmLamp: outcome.usedWarmLamp)
        }
    }
}

struct OutcomeStamp: View {
    let isWin: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isWin ? Palette.amber.opacity(0.12) : Color.white.opacity(0.035))
            Circle()
                .strokeBorder(isWin ? Palette.amber.opacity(0.72) : Palette.inkFaint.opacity(0.7), lineWidth: 2)
            Circle()
                .strokeBorder(isWin ? Palette.amber.opacity(0.3) : Palette.inkFaint.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                .padding(5)
            Text(isWin ? "中" : "空")
                .font(.display(29))
                .foregroundStyle(isWin ? Palette.amber : Palette.inkMuted)
        }
        .frame(width: 64, height: 64)
        .rotationEffect(.degrees(-9))
        .padding(.top, 2)
        .accessibilityHidden(true)
    }
}

struct WarmResultNotice: View {
    let streak: Int
    let usedWarmLamp: Bool

    var body: some View {
        if streak >= RoundRules.streakThreshold {
            HStack(spacing: 9) {
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 15, weight: .bold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(usedWarmLamp ? "暖灯继续生效" : "暖灯点亮了！")
                        .font(.ui(12, weight: .bold))
                    Text("下一局 \(usedWarmLamp ? "继续" : "起") 2×–6× 亮灯上限 +1（8×、10× 固定 1 盏），中奖才清零。")
                        .font(.ui(11, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Palette.amber)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Palette.amber.opacity(0.11))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(Palette.amber.opacity(0.3), lineWidth: 1)
            )
        } else {
            HStack(spacing: 8) {
                WarmLampDots(streak: streak, size: 7)
                Text(streak == 0
                     ? "连输超过 10 局，点亮暖灯：之后 2×–6× 亮灯上限 +1。"
                     : "再连输 \(RoundRules.streakThreshold - streak) 局，下一局起 2×–6× 亮灯上限 +1。")
                    .font(.ui(11, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.white.opacity(0.03))
            )
        }
    }
}