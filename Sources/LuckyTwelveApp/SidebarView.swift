import LuckyTwelveCore
import SwiftUI

func groupedNumber(_ value: Int) -> String {
    value.formatted(.number.grouping(.automatic))
}

func signedNumber(_ value: Int) -> String {
    if value > 0 { return "+" + groupedNumber(value) }
    if value < 0 { return "−" + groupedNumber(-value) }
    return "0"
}

struct SidebarView: View {
    var body: some View {
        VStack(spacing: 12) {
            WalletCard()
            StatsCard()
            HistoryCard()
        }
    }
}

struct WalletCard: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                EyebrowText(text: "我的弹珠", tint: Palette.inkDark.opacity(0.62))
                Spacer()
                Text("PLAYER 01")
                    .font(.mono(9, weight: .bold))
                    .tracking(1.25)
                    .foregroundStyle(Palette.inkDark.opacity(0.42))
            }

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(groupedNumber(store.balance))
                    .font(.numeric(64, weight: .heavy))
                    .foregroundStyle(Palette.inkDark)
                    .contentTransition(.numericText(value: Double(store.balance)))
                    .animation(.snappy(duration: 0.28), value: store.balance)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                Text("颗")
                    .font(.ui(13, weight: .semibold))
                    .foregroundStyle(Palette.inkDark.opacity(0.55))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 1)

            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("生涯净收")
                        .font(.ui(10, weight: .semibold))
                        .foregroundStyle(Palette.inkDark.opacity(0.48))
                    Text(signedNumber(store.stats.net) + " 颗")
                        .font(.numeric(19, weight: .bold))
                        .foregroundStyle(store.stats.net < 0 ? Palette.coralDeep : Color(hex: 0x1F5C4D))
                        .contentTransition(.numericText(value: Double(store.stats.net)))
                        .animation(.snappy(duration: 0.24), value: store.stats.net)
                }

                Spacer(minLength: 0)

                Button {
                    store.claimTopUp()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .black))
                        Text("补给 50")
                    }
                }
                .buttonStyle(OutlineButtonStyle(
                    tint: Palette.cream,
                    fill: Palette.inkDark.opacity(0.92),
                    border: Color.clear,
                    radius: 12,
                    horizontalPadding: 10,
                    verticalPadding: 7
                ))
                .disabled(!store.canTopUp)
                .opacity(store.canTopUp ? 1 : 0.35)
                .accessibilityLabel("领取 50 颗补给珠")
                .accessibilityIdentifier("top-up-button")
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 15)
        .background(
            shape.fill(
                LinearGradient(
                    colors: [Color(hex: 0xF3E6C8), Color(hex: 0xE6D5B0)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        )
        .overlay(alignment: .bottomTrailing) {
            Text("12")
                .font(.numeric(96, weight: .heavy))
                .foregroundStyle(Palette.inkDark.opacity(0.05))
                .offset(x: 18, y: 38)
                .accessibilityHidden(true)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
        .shadow(color: Palette.black.opacity(0.2), radius: 18, x: 0, y: 10)
    }
}

struct StatsCard: View {
    @EnvironmentObject private var store: GameStore

    private let columns = [
        GridItem(.flexible(minimum: 0), spacing: 8),
        GridItem(.flexible(minimum: 0), spacing: 8)
    ]

    private var hitRateText: String {
        guard store.stats.played > 0 else { return "—" }
        return "\(Int((store.stats.hitRate * 100).rounded()))%"
    }

    private var warmMessage: String {
        if store.warmLampActive {
            return "生效中 · 2×–6× 下局亮灯上限 +1"
        }
        if store.lossStreak == 0 {
            return "连输 11 局后，下局起 2×–6× 上限 +1"
        }
        return "已连败 \(store.lossStreak) 局 · 再输 \(max(0, RoundRules.streakThreshold - store.lossStreak)) 局点亮暖灯"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                EyebrowText(text: "机台记录", tint: Palette.inkFaint)
                Spacer()
                Text("已玩 \(store.stats.played) 局")
                    .font(.ui(10, weight: .medium))
                    .foregroundStyle(Palette.inkFaint)
            }

            LazyVGrid(columns: columns, spacing: 8) {
                StatTile(label: "命中率", value: hitRateText)
                StatTile(label: "最高倍率", value: store.stats.bestMultiplier > 0 ? "×\(store.stats.bestMultiplier)" : "—")
                StatTile(label: "最佳单局", value: store.stats.bestWin > 0 ? groupedNumber(store.stats.bestWin) : "—")
                StatTile(label: "胜场", value: "\(store.stats.wins)")
            }

            Hairline()

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text("连败暖灯")
                        .font(.ui(11, weight: .bold))
                        .foregroundStyle(store.warmLampActive ? Palette.amber : Palette.inkMuted)
                    Spacer(minLength: 0)
                    WarmLampDots(streak: store.lossStreak, size: 6.5)
                }
                Text(warmMessage)
                    .font(.ui(11, weight: .medium))
                    .foregroundStyle(store.warmLampActive ? Palette.amber : Palette.inkMuted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
        }
        .padding(16)
        .panelSurface(radius: 24)
    }
}

struct StatTile: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.ui(10, weight: .medium))
                .foregroundStyle(Palette.inkMuted)
            Text(value)
                .font(.numeric(24, weight: .bold))
                .foregroundStyle(Palette.cream)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.055), lineWidth: 1)
        )
    }
}

struct HistoryCard: View {
    @EnvironmentObject private var store: GameStore
    private let maxVisibleRows = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                EyebrowText(text: "最近结果", tint: Palette.inkFaint)
                Spacer()
                Text("LAST \(maxVisibleRows)")
                    .font(.eyebrow(9))
                    .tracking(1.6)
                    .foregroundStyle(Palette.inkFaint)
            }

            if store.history.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.history.prefix(maxVisibleRows).enumerated()), id: \.element.id) { index, entry in
                        HistoryRow(entry: entry)
                        if index < min(store.history.count, maxVisibleRows) - 1 {
                            Hairline().opacity(0.65)
                        }
                    }
                }
                .padding(.top, 8)
                .animation(.snappy(duration: 0.22), value: store.history.first?.id)
            }

            Spacer(minLength: 0)

            if store.history.count > maxVisibleRows {
                Text("还有 \(store.history.count - maxVisibleRows) 局记录已存在本机")
                    .font(.ui(10, weight: .medium))
                    .foregroundStyle(Palette.inkFaint)
                    .padding(.top, 8)
            } else if !store.history.isEmpty {
                HStack(spacing: 5) {
                    Circle().fill(Palette.mint.opacity(0.7)).frame(width: 4, height: 4)
                    Text("最近 \(min(store.history.count, maxVisibleRows)) 局 · 本机记录")
                        .font(.ui(10, weight: .medium))
                        .foregroundStyle(Palette.inkFaint)
                }
                .padding(.top, 8)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 15)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .panelSurface(radius: 24)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Circle().fill(Palette.panelInset).frame(width: 44, height: 44)
                Circle().strokeBorder(Palette.amber.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [3, 4])).frame(width: 44, height: 44)
                Text("12").font(.numeric(18, weight: .bold)).foregroundStyle(Palette.amber.opacity(0.7))
            }
            Text("还没开张。")
                .font(.displayBold(19))
                .foregroundStyle(Palette.cream)
            Text("落下第一盏灯，这里就会留下你的战绩。")
                .font(.ui(11, weight: .medium))
                .foregroundStyle(Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 18)
    }
}

struct HistoryRow: View {
    let entry: RoundHistoryEntry

    var body: some View {
        HStack(spacing: 8) {
            Text(String(format: "%02d", entry.id))
                .font(.mono(10, weight: .bold))
                .foregroundStyle(Palette.inkFaint)
                .frame(width: 19, alignment: .leading)

            Text("×\(entry.multiplier)")
                .font(.numeric(20, weight: .heavy))
                .foregroundStyle(entry.isWin ? Palette.amber : Palette.inkMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 43, alignment: .leading)

            VStack(alignment: .leading, spacing: 0) {
                Text("押 \(entry.wager) 颗")
                    .font(.ui(10, weight: .medium))
                    .foregroundStyle(Palette.inkMuted)
                Text("灯 \(String(format: "%02d", entry.lane + 1))\(entry.isWin ? " · 中" : " · 空")")
                    .font(.ui(10, weight: .medium))
                    .foregroundStyle(entry.isWin ? Palette.cream.opacity(0.8) : Palette.inkFaint)
            }

            Spacer(minLength: 0)

            Text(entry.isWin ? "+\(entry.payout)" : "−\(entry.wager)")
                .font(.mono(13, weight: .bold))
                .foregroundStyle(entry.isWin ? Palette.mint : Palette.inkFaint)
                .lineLimit(1)
        }
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
    }
}