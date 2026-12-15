import LuckyTwelveCore
import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Palette {
    static let bg = Color(hex: 0x061411)
    static let bgLift = Color(hex: 0x0A211C)
    static let bgDeep = Color(hex: 0x030C0A)
    static let panel = Color(hex: 0x0E2822)
    static let panelTop = Color(hex: 0x15382F)
    static let panelRaised = Color(hex: 0x183C33)
    static let panelInset = Color(hex: 0x0A1F1A)
    static let border = Color(hex: 0x2C4D43)
    static let borderStrong = Color(hex: 0x3D6456)
    static let cream = Color(hex: 0xF4E7C9)
    static let creamDim = Color(hex: 0xC3BA9F)
    static let inkDark = Color(hex: 0x16190F)
    static let inkMuted = Color(hex: 0x95A99E)
    static let inkFaint = Color(hex: 0x617A70)
    static let red = Color(hex: 0xFF4137)
    static let redHot = Color(hex: 0xFF7A66)
    static let coral = Color(hex: 0xFF6748)
    static let coralDeep = Color(hex: 0xC74B37)
    static let amber = Color(hex: 0xFFC659)
    static let amberDeep = Color(hex: 0xDC9B34)
    static let mint = Color(hex: 0x83E2C5)
    static let mintDeep = Color(hex: 0x2E8B77)
    static let danger = Color(hex: 0xFF8774)
    static let steel = Color(hex: 0xC6D2CC)
    static let black = Color(hex: 0x000000)
}

extension Font {
    static func display(_ size: CGFloat) -> Font {
        .custom("Songti SC", fixedSize: size).weight(.black)
    }

    static func displayBold(_ size: CGFloat) -> Font {
        .custom("Songti SC", fixedSize: size).weight(.bold)
    }

    static func numeric(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .custom("Avenir Next Condensed", fixedSize: size).weight(weight)
    }

    static func ui(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight)
    }

    static func rounded(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func eyebrow(_ size: CGFloat = 10) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }
}

struct PanelSurfaceModifier: ViewModifier {
    var radius: CGFloat = 24
    var top: Color = Palette.panelTop
    var bottom: Color = Palette.panel

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(
                shape.fill(
                    LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
                )
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.14), Palette.border.opacity(0.55)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: Palette.black.opacity(0.28), radius: 22, x: 0, y: 14)
    }
}

extension View {
    func panelSurface(radius: CGFloat = 24, top: Color = Palette.panelTop, bottom: Color = Palette.panel) -> some View {
        modifier(PanelSurfaceModifier(radius: radius, top: top, bottom: bottom))
    }

    func arcadeFocusRing(_ color: Color = Palette.amber) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(color.opacity(0.8), lineWidth: 1.5)
        )
    }
}

struct PrimaryArcadeButtonStyle: ButtonStyle {
    var tint: Color = Palette.coral
    var verticalPadding: CGFloat = 16

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        configuration.label
            .foregroundStyle(Palette.inkDark)
            .padding(.horizontal, 18)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity)
            .background(
                shape.fill(
                    LinearGradient(
                        colors: [tint.opacity(0.96), tint],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                // Shadow only the button face. A shadow on the whole label also
                // stamps a second, offset copy of every glyph.
                .shadow(color: Palette.black.opacity(0.6), radius: 0, x: 0, y: configuration.isPressed ? 1 : 4)
                .shadow(color: tint.opacity(0.28), radius: 18, x: 0, y: 6)
            )
            .overlay(
                shape.strokeBorder(Color.white.opacity(0.32), lineWidth: 0.8)
                    .blendMode(.softLight)
            )
            .offset(y: configuration.isPressed ? 3 : 0)
            .scaleEffect(configuration.isPressed ? 0.992 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct OutlineButtonStyle: ButtonStyle {
    var tint: Color = Palette.cream
    var fill: Color = Color.white.opacity(0.055)
    var border: Color = Color.white.opacity(0.13)
    var radius: CGFloat = 12
    var horizontalPadding: CGFloat = 12
    var verticalPadding: CGFloat = 9

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        configuration.label
            .font(.ui(13, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(border, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.65 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct Keycap: View {
    let text: String
    var foreground: Color = Palette.cream.opacity(0.8)
    var fill: Color = Color.white.opacity(0.075)
    var border: Color = Color.white.opacity(0.15)
    var fontSize: CGFloat = 10
    var horizontalPadding: CGFloat = 8
    var verticalPadding: CGFloat = 4

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .heavy, design: .rounded))
            .tracking(1.5)
            .foregroundStyle(foreground)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(fill)
                    .shadow(color: Palette.black.opacity(0.2), radius: 0, x: 0, y: 1)
            )
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(border, lineWidth: 1))
            .fixedSize()
    }
}

struct EyebrowText: View {
    let text: String
    var tint: Color = Palette.inkMuted

    var body: some View {
        Text(text)
            .font(.eyebrow(10))
            .tracking(2.1)
            .foregroundStyle(tint)
            .lineLimit(1)
    }
}

struct PillTag: View {
    let text: String
    var tint: Color = Palette.amber
    var dot: Bool = true
    var filled: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            if dot {
                Circle().fill(filled ? Palette.inkDark : tint).frame(width: 5, height: 5)
            }
            Text(text)
                .font(.ui(11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(filled ? Palette.inkDark : tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(filled ? tint : tint.opacity(0.09))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(tint.opacity(filled ? 0 : 0.23), lineWidth: 1)
        )
        .fixedSize()
    }
}

struct Hairline: View {
    var body: some View {
        Rectangle().fill(Palette.border.opacity(0.55)).frame(height: 1)
    }
}

struct WarmLampDots: View {
    let streak: Int
    var size: CGFloat = 8

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<RoundRules.streakThreshold, id: \.self) { index in
                let lit = index < min(streak, RoundRules.streakThreshold)
                Circle()
                    .fill(lit ? Palette.amber : Color.white.opacity(0.11))
                    .frame(width: size, height: size)
                    .overlay(Circle().strokeBorder(lit ? Color.white.opacity(0.45) : Palette.border.opacity(0.7), lineWidth: 0.7))
                    .shadow(color: lit ? Palette.amber.opacity(0.55) : .clear, radius: 5)
            }
        }
    }
}
