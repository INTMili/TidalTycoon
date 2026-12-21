import SwiftUI
import TycoonCore

/// Prestige screen: trade this run for moonstones.
struct HighTideView: View {
    @EnvironmentObject private var store: GameStore
    @State private var confirmTide = false
    @State private var confirmErase = false

    var body: some View {
        let state = store.state
        let claim = state.claimableMoonstones
        let nextStone = Economy.earningsNeeded(forMoonstones: Economy.moonstones(forEarnings: state.earnedAllTime) + 1)
        let bonusLine = Format.percent(state.moonstones * Balance.moonstoneBonus)
            + " profit now. Each one adds " + Format.number(Balance.moonstoneBonus * 100) + "%."
        let tideMessage = "You'll start over with \(Format.number(state.moonstones + claim)) moonstones, for "
            + Format.percent((state.moonstones + claim) * Balance.moonstoneBonus) + " profit on everything."

        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 16) {
                    Image("Sprite-moon").resizable().scaledToFit().frame(width: 96, height: 96)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Moonstones").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.soft)
                        Text(Format.number(state.moonstones))
                            .font(.system(size: 40, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text(bonusLine)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.soft)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0x0D3D63), Color(hex: 0x123A5C)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                )

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    StatTile(title: "Ready to claim", value: "+" + Format.number(claim))
                    StatTile(title: "Bonus after the tide", value: Format.percent((state.moonstones + claim) * Balance.moonstoneBonus))
                    StatTile(title: "Earned this tide", value: Format.number(state.earnedThisTide))
                    StatTile(title: "Earned all time", value: Format.number(state.earnedAllTime))
                }

                Text("The high tide washes away your cash, businesses, managers and upgrades. Moonstones stay, and you earn more of them the more you have ever earned. Next moonstone at \(Format.number(nextStone)) earned.")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Theme.soft)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    confirmTide = true
                } label: {
                    Text(claim > 0 ? "Ride the high tide for \(Format.number(claim)) moonstones" : "Earn more to claim moonstones")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .padding(.horizontal, 12)
                        .foregroundStyle(claim > 0 ? Color(hex: 0x2B1D00) : Theme.disabledInk)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(claim > 0 ? Theme.gold : Theme.panelRaised))
                }
                .buttonStyle(PressableStyle())
                .disabled(claim <= 0)

                Button("Erase all progress") { confirmErase = true }
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(Theme.soft)
                    .frame(minHeight: 44)
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .background(Theme.background)
        .alert("Ride the high tide?", isPresented: $confirmTide) {
            Button("Not yet", role: .cancel) {}
            Button("Ride it") { store.rideHighTide() }
        } message: {
            Text(tideMessage)
        }
        .alert("Erase everything?", isPresented: $confirmErase) {
            Button("Keep playing", role: .cancel) {}
            Button("Erase", role: .destructive) { store.eraseEverything() }
        } message: {
            Text("This clears your cash, businesses and moonstones. It can't be undone.")
        }
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote.weight(.bold)).foregroundStyle(Theme.soft)
            Text(value)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.panel))
    }
}
