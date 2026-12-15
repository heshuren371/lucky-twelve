import LuckyTwelveCore
import SwiftUI

struct HelpOverlay: View {
    @EnvironmentObject private var store: GameStore
    @State private var confirmReset = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.opacity(0.69)
                    .ignoresSafeArea()
                    .onTapGesture { store.isHelpPresented = false }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        Hairline()
                        columns
                        Hairline()
                        footer
                    }
                    .padding(28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: min(860, proxy.size.width - 80), height: min(860, proxy.size.height - 24))
                .background(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0x163C32), Color(hex: 0x0D2721)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(Palette.cream.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: Palette.black.opacity(0.55), radius: 50, x: 0, y: 30)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
        .accessibilityAddTraits(.isModal)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                EyebrowText(text: "HOW TO PLAY · 一分钟上手", tint: Palette.amber)
                Text("这台机，怎么玩")
                    .font(.display(40))
                    .foregroundStyle(Palette.cream)
                Text("参考国内街机厅里那种老式弹珠机：斜俯视的钉子板、右前方拉杆、12 条红灯通道，还有把弹珠送回原位的回球槽。")
                    .font(.ui(13, weight: .medium))
                    .foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Button {
                store.isHelpPresented = false
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .black))
                    Text("关闭")
                }
            }
            .buttonStyle(OutlineButtonStyle(
                tint: Palette.cream,
                fill: Color.white.opacity(0.05),
                border: Color.white.opacity(0.14),
                radius: 11,
                horizontalPadding: 11,
                verticalPadding: 8
            ))
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("help-close")
        }
    }

    private var columns: some View {
        HStack(alignment: .top, spacing: 26) {
            VStack(alignment: .leading, spacing: 14) {
                Text("一局，四步")
                    .font(.displayBold(23))
                    .foregroundStyle(Palette.cream)

                HelpStepRow(number: "01", title: "投 5 颗", detail: "每局先投 5 颗体验珠，机台开始摇倍率灯。余额不足 5 颗时，左侧「补给 50」可以免费补珠。")
                HelpStepRow(number: "02", title: "落灯定倍", detail: "倍率灯在 2× / 4× / 6× / 8× / 10× 之间飞快来回跳。按空格或「落灯！」，盯住屏幕上的那一格，停在哪格就按哪格算。")
                HelpStepRow(number: "03", title: "看灯 · 加码", detail: "落灯后按倍率随机亮灯：倍率越低，灯的上限越多；灯越多越少见。这时可以继续加码，本局总押注 5–99 颗。")
                HelpStepRow(number: "04", title: "拉拉杆 · 看钉阵", detail: "按住空格或按钮拉下右侧拉杆，松手把弹珠弹上弧形轨道。弹珠冲进钉子板后，落哪条红灯道全看碰撞；力气太小会滚回来，可以再拉一次。")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 12) {
                Text("倍率灯与亮灯数")
                    .font(.displayBold(23))
                    .foregroundStyle(Palette.cream)

                VStack(spacing: 0) {
                    ForEach(RoundRules.multiplierOptions, id: \.self) { option in
                        HelpLightRow(multiplier: option, lightRange: RoundRules.lightCountRange(for: option, lossStreak: 0))
                        if option != RoundRules.multiplierOptions.last {
                            Hairline()
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Palette.panelInset.opacity(0.8))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
                )

                Text("2×：3–7 盏（30/25/20/15/10%）；4×：2–5 盏（40/30/20/10%）；6×：1–2 盏（75/25%）；8×、10× 永远 1 盏。灯越多越少见，亮灯位置另行随机。连输超过 10 局（第 11 局起），2×–6× 亮灯上限 +1：2× 最多 8 盏、4× 最多 6 盏、6× 最多 3 盏。")
                    .font(.ui(11, weight: .medium))
                    .foregroundStyle(Palette.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 7) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("连败暖灯")
                            .font(.ui(12, weight: .bold))
                    }
                    .foregroundStyle(Palette.amber)
                    Text("连续输超过 10 局（第 11 局起），2×–6× 的亮灯上限 +1；8×、10× 仍锁 1 盏。中奖才清零，暖灯期间重摇也不会丢。")
                        .font(.ui(11, weight: .medium))
                        .foregroundStyle(Palette.cream.opacity(0.78))
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Palette.amber.opacity(0.09))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Palette.amber.opacity(0.23), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Image(systemName: "scope")
                        Text("物理小抄")
                            .font(.ui(12, weight: .bold))
                    }
                    .foregroundStyle(Palette.mint)
                    Text("没有瞄准线：拉杆的力道只影响弹珠上轨后的冲劲。穿过亮灯道后，弹珠会顺着回球槽滚回右侧拉杆位。")
                        .font(.ui(11, weight: .medium))
                        .foregroundStyle(Palette.inkMuted)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(width: 300, alignment: .leading)

        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            if confirmReset {
                resetConfirmation
            } else {
                HStack(spacing: 12) {
                    Button("重置全部记录") {
                        confirmReset = true
                    }
                    .buttonStyle(OutlineButtonStyle(
                        tint: Palette.danger,
                        fill: Palette.coral.opacity(0.07),
                        border: Palette.coral.opacity(0.25),
                        radius: 10,
                        horizontalPadding: 11,
                        verticalPadding: 8
                    ))
                    .accessibilityIdentifier("help-reset")

                    Text("空格：落灯 / 锁定 / 拉杆 · Esc：关闭")
                        .font(.ui(10, weight: .medium))
                        .foregroundStyle(Palette.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 10)

                    Button {
                        store.isHelpPresented = false
                    } label: {
                        HStack(spacing: 9) {
                            Text("知道了，开玩")
                                .font(.ui(15, weight: .bold))
                            Keycap(
                                text: "ESC",
                                foreground: Palette.cream,
                                fill: Palette.inkDark.opacity(0.94),
                                border: Palette.cream.opacity(0.32),
                                fontSize: 10.5,
                                horizontalPadding: 9,
                                verticalPadding: 5
                            )
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(PrimaryArcadeButtonStyle(tint: Palette.amber, verticalPadding: 0))
                    .accessibilityIdentifier("help-start")
                }
            }

            Text("纯娱乐机台 · 没有真钱投注 · 体验珠不可兑换 · 所有记录只留在这台 Mac")
                .font(.ui(10, weight: .medium))
                .foregroundStyle(Palette.inkFaint)
        }
    }

    private var resetConfirmation: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Palette.danger)
            Text("确定重置？余额、统计、手气和最近结果都会清空，这一步不能撤销。")
                .font(.ui(11, weight: .semibold))
                .foregroundStyle(Palette.cream)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button("取消") { confirmReset = false }
                .buttonStyle(OutlineButtonStyle(tint: Palette.cream, radius: 10, horizontalPadding: 10, verticalPadding: 7))
            Button("确定重置") {
                store.resetGame()
                confirmReset = false
                store.isHelpPresented = false
            }
            .buttonStyle(OutlineButtonStyle(
                tint: Palette.inkDark,
                fill: Palette.coral,
                border: .clear,
                radius: 10,
                horizontalPadding: 11,
                verticalPadding: 7
            ))
            .accessibilityIdentifier("help-reset-confirm")
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.coral.opacity(0.11))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Palette.coral.opacity(0.35), lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.15), value: confirmReset)
    }
}

struct HelpStepRow: View {
    let number: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Text(number)
                .font(.numeric(29, weight: .heavy))
                .foregroundStyle(Palette.amber.opacity(0.86))
                .frame(width: 36, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.ui(14, weight: .bold))
                    .foregroundStyle(Palette.cream)
                Text(detail)
                    .font(.ui(12, weight: .medium))
                    .foregroundStyle(Palette.inkMuted)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

struct HelpLightRow: View {
    let multiplier: Int
    let lightRange: ClosedRange<Int>

    private var rangeText: String {
        lightRange.lowerBound == lightRange.upperBound
            ? "\(lightRange.lowerBound) 盏"
            : "\(lightRange.lowerBound)–\(lightRange.upperBound) 盏"
    }

    var body: some View {
        HStack(spacing: 8) {
            Text("\(multiplier)×")
                .font(.numeric(27, weight: .heavy))
                .foregroundStyle(Palette.amber)
                .frame(width: 55, alignment: .leading)
            Text(rangeText)
                .font(.ui(12, weight: .bold))
                .foregroundStyle(Palette.cream)
                .frame(width: 66, alignment: .leading)
            HStack(spacing: 3) {
                ForEach(0..<12, id: \.self) { index in
                    Circle()
                        .fill(index < lightRange.upperBound ? Palette.amber : Color.white.opacity(0.09))
                        .frame(width: 6.5, height: 6.5)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 7)
    }
}