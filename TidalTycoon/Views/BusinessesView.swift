import SwiftUI
import TycoonCore

struct BusinessesView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        let visible = store.state.visibleBusinessCount
        let now = Date() // the store publishes every frame, so this stays current
        ScrollView {
            VStack(spacing: 10) {
                SectionHeader(title: "Businesses")
                Picker("Buy amount", selection: $store.buyAmount) {
                    ForEach(BuyAmount.allCases, id: \.self) { amount in
                        Text(amount.label).tag(amount)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.bottom, 4)

                if store.state.isChestReady(now: now) {
                    ChestCard()
                }
                ForEach(0..<visible, id: \.self) { index in
                    BusinessRow(index: index)
                }
                if visible < Balance.businesses.count {
                    TeaserRow(text: "\(Balance.businesses.count - visible) more businesses lie deeper")
                }
                if !store.state.isChestReady(now: now) {
                    TeaserRow(text: "Next tide chest in " + Format.duration(store.state.chestReadyIn(now: now)))
                }
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .background(Theme.background)
    }
}

struct BusinessRow: View {
    @EnvironmentObject private var store: GameStore
    let index: Int

    var body: some View {
        let state = store.state
        let spec = Balance.businesses[index]
        let owned = state.owned[index]
        let managed = state.hasManager[index]
        let running = state.running[index]
        let count = state.quantity(for: store.buyAmount, index: index)
        let price = state.cost(of: index, count: count)

        Card {
            Button { store.tap(index) } label: {
                SpriteTile(imageName: spec.spriteName, count: owned, locked: owned == 0,
                           highlighted: owned > 0 && !managed && !running)
            }
            .buttonStyle(PressableStyle())
            .disabled(owned == 0)
            .overlay {
                if let pop = store.milestonePops[index] {
                    MilestoneBurst()
                        .id(pop.id)
                }
            }
            .overlay(alignment: .top) {
                if let pop = store.payoutPops[index] {
                    FloatingAmount(text: "+" + Format.number(pop.amount))
                        .id(pop.id)
                }
            }
            .accessibilityLabel(managed ? spec.name : "Run \(spec.name)")

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    // Narrow phones can't fit "Pearl divers" and a long payout at full size:
                    // the name keeps priority, and both shrink a little before truncating.
                    Text(spec.name)
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .layoutPriority(1)
                    Spacer(minLength: 4)
                    if owned > 0 {
                        Text("+" + Format.number(state.revenuePerCycle(index)))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(Theme.gold)
                    }
                }
                CycleBar(fraction: fraction(spec: spec, owned: owned, active: managed || running),
                         label: barLabel(spec: spec, owned: owned, active: managed || running))
                Text(milestoneText(owned: owned))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            PriceButton(caption: owned > 0 ? "Buy ×\(count)" : "Open",
                        price: Format.number(price),
                        enabled: price <= state.cash) {
                store.buy(index)
            }
        }
    }

    private func fraction(spec: BusinessSpec, owned: Int, active: Bool) -> Double {
        guard owned > 0, active else { return 0 }
        // Very fast cycles would just flicker, so show them as a full bar.
        if spec.cycleTime < 0.25 { return 1 }
        return store.state.progress[index] / spec.cycleTime
    }

    private func barLabel(spec: BusinessSpec, owned: Int, active: Bool) -> String {
        if owned == 0 { return "Not open yet" }
        if !active { return "Tap to run" }
        return Format.duration(spec.cycleTime - store.state.progress[index])
    }

    private func milestoneText(owned: Int) -> String {
        guard let next = Economy.nextMilestone(after: owned) else { return "Every milestone reached" }
        return "\(owned)/\(next) for profit ×2"
    }
}
