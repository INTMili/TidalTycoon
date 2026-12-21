import SwiftUI
import TycoonCore

/// The daily tide chest, at the top of the Build tab while it's ready to open.
struct ChestCard: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        let now = Date()
        let state = store.state
        let day = state.nextChestStreak(now: now)
        let detail = day > 1
            ? "Day \(day) streak: " + Format.percent(Balance.chestStreakBonus * Double(day - 1)) + " bonus"
            : "Open one every day for a growing bonus"

        Card {
            Image(systemName: "gift.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color(hex: 0x2B1D00))
                .frame(width: 72, height: 72)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(LinearGradient(colors: [Theme.gold, Color(hex: 0xF2A515)],
                                             startPoint: .top, endPoint: .bottom))
                )
                .symbolEffect(.pulse) // a repeating bounce would need iOS 18
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("Daily tide chest")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(detail)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            PriceButton(caption: "Open", price: "+" + Format.number(state.chestReward(now: now)), enabled: true) {
                withAnimation(.spring(duration: 0.35)) { store.openChest() }
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.gold.opacity(0.7), lineWidth: 2)
        }
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }
}
