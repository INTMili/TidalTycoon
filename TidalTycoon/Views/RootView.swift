import SwiftUI
import TycoonCore

enum GameTab: Hashable {
    case build, managers, upgrades, tide
}

struct RootView: View {
    @EnvironmentObject private var store: GameStore
    @State private var tab: GameTab = RootView.initialTab

    /// Debug builds accept a launch argument such as `-startTab managers`,
    /// which is handy for screenshots: `xcrun simctl launch booted <bundle id> -startTab tide`.
    private static var initialTab: GameTab {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "startTab") {
        case "managers": return .managers
        case "upgrades": return .upgrades
        case "tide": return .tide
        default: return .build
        }
        #else
        return .build
        #endif
    }

    var body: some View {
        let state = store.state
        let tideBadge: String? = state.claimableMoonstones > 0 ? "+" + Format.number(state.claimableMoonstones) : nil
        VStack(spacing: 0) {
            SceneHeader()
            TabView(selection: $tab) {
                BusinessesView()
                    .tabItem { Label("Build", systemImage: "building.2.fill") }
                    .tag(GameTab.build)
                ManagersView()
                    .tabItem { Label("Managers", systemImage: "person.2.fill") }
                    .badge(state.affordableManagerCount)
                    .tag(GameTab.managers)
                UpgradesView()
                    .tabItem { Label("Upgrades", systemImage: "arrow.up.circle.fill") }
                    .badge(state.affordableUpgradeCount)
                    .tag(GameTab.upgrades)
                HighTideView()
                    .tabItem { Label("High tide", systemImage: "moon.stars.fill") }
                    .badge(tideBadge)
                    .tag(GameTab.tide)
            }
            .tint(Theme.aqua)
        }
        .background(Theme.background.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                ToastView(message: toast.message)
                    .id(toast.id)
                    .padding(.bottom, 70)
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(item: $store.welcomeBack) { info in
            WelcomeBackSheet(info: info)
                .preferredColorScheme(.dark)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: store.purchaseCount) { _, _ in store.hapticsOn }
        .sensoryFeedback(.success, trigger: store.celebrationCount) { _, _ in store.hapticsOn }
    }
}

/// Cash, income and the undersea scene.
struct SceneHeader: View {
    @EnvironmentObject private var store: GameStore
    @State private var showSettings = false
    @State private var showAchievements = false

    var body: some View {
        let state = store.state
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tidal Tycoon")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.aqua)
                Spacer()
                Button {
                    showAchievements = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "trophy.fill")
                            .symbolEffect(.bounce, value: state.achievements.count)
                        Text("\(state.achievements.count)/\(Balance.achievements.count)")
                            .monospacedDigit()
                    }
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.gold)
                    .frame(minWidth: 44, minHeight: 32)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Achievements, \(state.achievements.count) of \(Balance.achievements.count)")
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.soft)
                        .frame(width: 44, height: 32)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Settings")
            }
            HStack(spacing: 10) {
                Image("Coin")
                    .resizable()
                    .frame(width: 34, height: 34)
                Text(Format.number(state.cash))
                    .font(.system(size: 46, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                Spacer(minLength: 8)
                // Up here beside the cash, the surge pill leaves the right of the scene clear.
                SurgeButton()
            }
            HStack(spacing: 4) {
                Text(Format.number(state.idleIncomePerSecond)).fontWeight(.heavy)
                Text("per second").foregroundStyle(Theme.soft)
            }
            .font(.system(size: 17, weight: .bold, design: .rounded))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        // The scene's sprites are placed to stay clear of the text above at this height
        // (see UnderseaScene.placements); check both together when changing it.
        .frame(height: 260)
        .sheet(isPresented: $showAchievements) {
            AchievementsSheet()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
        .task {
            #if DEBUG
            // Screenshot hook: -openSheet achievements | settings
            try? await Task.sleep(nanoseconds: 600_000_000)
            switch UserDefaults.standard.string(forKey: "openSheet") {
            case "achievements": showAchievements = true
            case "settings": showSettings = true
            default: break
            }
            #endif
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
        .background {
            UnderseaScene(owned: state.owned)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: Theme.deep.opacity(0.88), location: 0),
                        .init(color: Theme.deep.opacity(0), location: 0.65),
                    ], startPoint: .top, endPoint: .bottom)
                }
                .ignoresSafeArea(edges: .top)
        }
    }
}

struct ToastView: View {
    let message: String
    var body: some View {
        Text(message)
            .font(.system(size: 15, weight: .heavy, design: .rounded))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 420)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.deep.opacity(0.95))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Theme.aqua, lineWidth: 2)
                    }
            )
            .allowsHitTesting(false)
    }
}

struct WelcomeBackSheet: View {
    let info: WelcomeBack
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let capped = info.seconds >= Balance.offlineCap
        let message = "Your managers kept the tide turning for \(Format.duration(info.seconds))"
            + (capped ? " (the most they can cover)." : ".")
        VStack(spacing: 14) {
            Image("Coin")
                .resizable()
                .frame(width: 72, height: 72)
            Text("Welcome back")
                .font(.system(size: 28, weight: .semibold, design: .rounded))
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.soft)
            Text("+" + Format.number(info.earnings))
                .font(.system(size: 40, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.gold)
            Button {
                dismiss()
            } label: {
                Text("Collect")
                    .font(.system(size: 19, weight: .semibold, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(Color(hex: 0x2B1D00))
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.gold))
            }
            .buttonStyle(PressableStyle())
        }
        .padding(24)
        .presentationDetents([.medium])
        .presentationBackground(Theme.panel)
        .presentationCornerRadius(28)
    }
}
