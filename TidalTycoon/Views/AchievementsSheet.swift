import SwiftUI
import TycoonCore

struct AchievementsSheet: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let state = store.state
        let unlocked = state.achievements.count
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    Text("\(unlocked) of \(Balance.achievements.count) unlocked · "
                         + Format.percent(Double(unlocked) * Balance.achievementBonus) + " profit, kept through every tide")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.soft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Balance.achievements) { achievement in
                        row(achievement, done: state.achievements.contains(achievement.id))
                    }
                }
                .padding(16)
            }
            .background(Theme.background)
            .navigationTitle("Achievements")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Theme.aqua)
        .presentationDetents([.large])
    }

    private func row(_ achievement: AchievementSpec, done: Bool) -> some View {
        HStack(spacing: 14) {
            Image(systemName: done ? "trophy.fill" : "trophy")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(done ? Theme.gold : Theme.disabledInk)
                .frame(width: 48, height: 48)
                .background(Circle().fill(done ? Color(hex: 0x3A3410) : Theme.deep))
            VStack(alignment: .leading, spacing: 2) {
                Text(achievement.name)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(done ? Theme.ink : Theme.soft)
                Text(achievement.detail)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if done {
                Text(Format.percent(Balance.achievementBonus))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.gold)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.panel))
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? "Unlocked" : "Locked")
    }
}
