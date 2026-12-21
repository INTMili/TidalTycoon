import SwiftUI
import TycoonCore

/// The tide surge control in the header: ready, running, or cooling down.
struct SurgeButton: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        let state = store.state
        if state.isSurging {
            pill(icon: "water.waves",
                 title: "×" + Format.number(Balance.surgeMultiplier) + " surge",
                 detail: Format.duration(state.surgeRemaining) + " left",
                 fill: Theme.aqua, ink: Color(hex: 0x032A33))
                .accessibilityLabel("Tide surge running, " + Format.duration(state.surgeRemaining) + " left")
        } else if state.canStartSurge {
            Button {
                store.startSurge()
            } label: {
                pill(icon: "water.waves",
                     title: "Tide surge",
                     detail: "×" + Format.number(Balance.surgeMultiplier) + " for " + String(Int(Balance.surgeDuration / 60)) + " min",
                     fill: Theme.gold, ink: Color(hex: 0x2B1D00))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Start a tide surge")
        } else {
            pill(icon: "hourglass",
                 title: "Next surge",
                 detail: Format.duration(state.surgeCooldownRemaining),
                 fill: Theme.deep.opacity(0.85), ink: Theme.soft)
                .accessibilityLabel("Next tide surge in " + Format.duration(state.surgeCooldownRemaining))
        }
    }

    private func pill(icon: String, title: String, detail: String, fill: Color, ink: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                Text(detail)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .lineLimit(1)
        .foregroundStyle(ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Capsule().fill(fill))
        .fixedSize()
    }
}
