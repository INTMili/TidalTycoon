import SwiftUI
import TycoonCore

struct ManagersView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                SectionHeader(title: "Managers",
                              subtitle: "They run a business for you, even while you're away.")
                ForEach(Array(Balance.businesses.enumerated()), id: \.element.id) { index, spec in
                    row(index: index, spec: spec)
                }
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .background(Theme.background)
    }

    @ViewBuilder
    private func row(index: Int, spec: BusinessSpec) -> some View {
        let state = store.state
        let owned = state.owned[index] > 0
        Card {
            SpriteTile(imageName: spec.spriteName, locked: !owned)
            VStack(alignment: .leading, spacing: 4) {
                Text(spec.managerName)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                Text("Runs your \(spec.name.lowercased()) automatically")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if state.hasManager[index] {
                DoneLabel(text: "Hired")
            } else {
                PriceButton(caption: owned ? "Hire" : "Open it first",
                            price: Format.number(spec.managerCost),
                            enabled: owned && state.cash >= spec.managerCost) {
                    store.hireManager(index)
                }
            }
        }
    }
}
