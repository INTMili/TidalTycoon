import SwiftUI
import TycoonCore

struct UpgradesView: View {
    @EnvironmentObject private var store: GameStore
    @State private var showOwned = false
    private let shownAtOnce = 10

    var body: some View {
        let state = store.state
        let open = Balance.upgrades.filter { !state.upgrades.contains($0.id) }
        let owned = Balance.upgrades.filter { state.upgrades.contains($0.id) }

        ScrollView {
            VStack(spacing: 10) {
                SectionHeader(title: "Upgrades", subtitle: "One-time profit boosts.")
                ForEach(open.prefix(shownAtOnce)) { upgrade in
                    row(upgrade, bought: false)
                }
                if open.count > shownAtOnce {
                    TeaserRow(text: "\(open.count - shownAtOnce) more upgrades further out")
                }
                if !owned.isEmpty {
                    DisclosureGroup(isExpanded: $showOwned) {
                        VStack(spacing: 10) {
                            ForEach(owned) { upgrade in row(upgrade, bought: true) }
                        }
                        .padding(.top, 8)
                    } label: {
                        Text("Owned upgrades (\(owned.count))")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.soft)
                    }
                    .tint(Theme.soft)
                    .padding(.vertical, 8)
                }
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .background(Theme.background)
    }

    @ViewBuilder
    private func row(_ upgrade: UpgradeSpec, bought: Bool) -> some View {
        let state = store.state
        let unlocked = upgrade.businessIndex.map { state.owned[$0] > 0 } ?? true
        Card {
            SpriteTile(imageName: upgrade.spriteName, locked: !unlocked)
            VStack(alignment: .leading, spacing: 4) {
                Text(upgrade.name)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                Text(upgrade.detail)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if bought {
                DoneLabel(text: "Owned")
            } else {
                PriceButton(caption: "Buy", price: Format.number(upgrade.cost),
                            enabled: state.cash >= upgrade.cost) {
                    store.buyUpgrade(upgrade)
                }
            }
        }
    }
}
