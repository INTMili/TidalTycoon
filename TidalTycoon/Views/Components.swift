import SwiftUI
import TycoonCore

enum Theme {
    static let background = Color(hex: 0x05303F)
    static let deep = Color(hex: 0x042431)
    static let panel = Color(hex: 0x0A4557)
    static let panelRaised = Color(hex: 0x0E5368)
    static let ink = Color(hex: 0xEAF8F7)
    static let soft = Color(hex: 0xA5D3D3)
    static let aqua = Color(hex: 0x5FD4C4)
    static let coral = Color(hex: 0xFF7A59)
    static let onCoral = Color(hex: 0x2A0C04)
    static let gold = Color(hex: 0xFFC83D)
    static let disabledInk = Color(hex: 0x7FB2B6)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension BusinessSpec {
    var spriteName: String { "Sprite-\(id)" }
}

extension UpgradeSpec {
    var spriteName: String {
        businessIndex.map { Balance.businesses[$0].spriteName } ?? "Sprite-moon"
    }
}

extension BuyAmount {
    var label: String {
        switch self {
        case .one: return "×1"
        case .ten: return "×10"
        case .hundred: return "×100"
        case .nextMilestone: return "Next"
        case .max: return "Max"
        }
    }
}

/// Shrinks a little while pressed.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A business or manager picture on a rounded water tile, with an optional count badge.
struct SpriteTile: View {
    let imageName: String
    var count: Int = 0
    var locked = false
    var highlighted = false

    var body: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(RadialGradient(
                    colors: [Color(hex: 0x1B8AA3), Color(hex: 0x0B5468)],
                    center: UnitPoint(x: 0.35, y: 0.3), startRadius: 2, endRadius: 56))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Theme.gold, lineWidth: highlighted ? 3 : 0)
                }
            Image(imageName)
                .resizable()
                .scaledToFit()
                .padding(7)
                .opacity(locked ? 0.25 : 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if count > 0 {
                Text("\(count)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.deep))
                    .offset(y: 8)
            }
        }
        .frame(width: 72, height: 72)
    }
}

/// Coral price button. Turns grey when the player can't afford it.
struct PriceButton: View {
    let caption: String
    let price: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(caption)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                Text(price)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(minWidth: 92, minHeight: 56)
            .padding(.horizontal, 8)
            .foregroundStyle(enabled ? Theme.onCoral : Theme.disabledInk)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(enabled ? Theme.coral : Theme.panelRaised)
            )
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
    }
}

/// "+12.3K" that rises off a business tile and fades when a cycle pays out.
struct FloatingAmount: View {
    let text: String
    @State private var risen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(Theme.gold)
            .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
            .fixedSize()
            .offset(y: risen ? -34 : -4)
            .opacity(risen ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeOut(duration: reduceMotion ? 0.3 : 0.9)) { risen = true }
            }
    }
}

/// A ring of gold sparks that bursts off a business tile when it reaches a milestone.
struct MilestoneBurst: View {
    @State private var burst = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Theme.gold, lineWidth: burst ? 1 : 5)
                .scaleEffect(reduceMotion ? 1 : (burst ? 1.7 : 0.7))
            if !reduceMotion {
                ForEach(0..<8, id: \.self) { k in
                    Circle()
                        .fill(Theme.gold)
                        .frame(width: 7, height: 7)
                        .offset(y: burst ? -62 : -26)
                        .rotationEffect(.degrees(Double(k) * 45 + 22.5))
                }
            }
        }
        .frame(width: 72, height: 72)
        .opacity(burst ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.easeOut(duration: reduceMotion ? 0.4 : 0.8)) { burst = true }
        }
    }
}

/// Small aqua "Hired" / "Owned" label that takes the price button's place.
struct DoneLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.aqua)
            .frame(minWidth: 92, minHeight: 56)
    }
}

/// The cycle progress bar with time left on the right.
struct CycleBar: View {
    let fraction: Double
    let label: String

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.deep)
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: 0x3CB8B0), Theme.aqua],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: CGFloat(max(0, min(1, fraction))) * geo.size.width)
                Text(label)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, 10)
            }
        }
        .frame(height: 22)
    }
}

/// A rounded panel row used by every list.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 12) { content }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.panel))
    }
}

/// Dashed note at the end of a list ("3 more businesses lie deeper").
struct TeaserRow: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.soft)
            .frame(maxWidth: .infinity)
            .padding(14)
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color(hex: 0x17677D), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            }
    }
}

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 24, weight: .bold, design: .rounded))
            if let subtitle {
                Text(subtitle).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.soft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
