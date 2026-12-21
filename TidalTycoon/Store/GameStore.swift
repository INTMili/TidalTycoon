import SwiftUI
import TycoonCore

/// Shown once when the player comes back and their managers earned something.
struct WelcomeBack: Identifiable {
    let id = UUID()
    let seconds: Double
    let earnings: Double
}

/// The latest payout of one business, shown as a floating "+coins" label.
struct PayoutPop: Identifiable, Equatable {
    let id = UUID()
    let amount: Double
}

/// A business that just reached a milestone, for the burst on its tile.
struct MilestonePop: Identifiable, Equatable {
    let id = UUID()
}

struct Toast: Identifiable, Equatable {
    let id = UUID()
    let message: String
}

/// Owns the game state, runs the game loop, saves, and turns taps into rule calls.
@MainActor
final class GameStore: ObservableObject {
    @Published private(set) var state: GameState
    @Published var buyAmount: BuyAmount {
        didSet { UserDefaults.standard.set(buyAmount.rawValue, forKey: Self.buyAmountKey) }
    }
    @Published var welcomeBack: WelcomeBack?
    @Published private(set) var toast: Toast?
    @Published private(set) var payoutPops: [Int: PayoutPop] = [:]
    @Published private(set) var milestonePops: [Int: MilestonePop] = [:]
    /// Bumped on every purchase and milestone so views can play haptics.
    @Published private(set) var purchaseCount = 0
    @Published private(set) var celebrationCount = 0

    @Published var soundOn: Bool {
        didSet {
            UserDefaults.standard.set(soundOn, forKey: Self.soundKey)
            sounds.isEnabled = soundOn
        }
    }
    @Published var hapticsOn: Bool {
        didSet { UserDefaults.standard.set(hapticsOn, forKey: Self.hapticsKey) }
    }
    @Published var remindersOn: Bool {
        didSet {
            UserDefaults.standard.set(remindersOn, forKey: Self.remindersKey)
            if remindersOn { Reminders.requestPermission() } else { Reminders.clear() }
        }
    }

    private static let buyAmountKey = "buyAmount"
    private static let soundKey = "soundOn"
    private static let hapticsKey = "hapticsOn"
    private static let remindersKey = "remindersOn"
    private static let frameNanoseconds: UInt64 = 33_000_000 // about 30 updates a second
    private static let autosaveInterval: Double = 10

    private let saveFile: SaveFile
    private let sounds: SoundPlayer
    private var loop: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var lastTick = Date()
    private var sinceSave: Double = 0

    init() {
        let file = SaveFile()
        saveFile = file
        state = file.load() ?? GameState()
        let saved = UserDefaults.standard.string(forKey: Self.buyAmountKey)
        buyAmount = saved.flatMap(BuyAmount.init(rawValue:)) ?? .one
        let defaults = UserDefaults.standard
        defaults.register(defaults: [Self.soundKey: true, Self.hapticsKey: true, Self.remindersKey: true])
        let player = SoundPlayer()
        sounds = player
        soundOn = defaults.bool(forKey: Self.soundKey)
        hapticsOn = defaults.bool(forKey: Self.hapticsKey)
        remindersOn = defaults.bool(forKey: Self.remindersKey)
        player.isEnabled = soundOn
    }

    // MARK: Lifecycle

    /// Called when the app becomes active: pays out time away, then starts the loop.
    func resume() {
        guard loop == nil else { return }
        Reminders.clear()
        let away = Date().timeIntervalSince(state.lastSaved)
        if away > 5 { creditTimeAway(away) }
        lastTick = Date()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: Self.frameNanoseconds)
                self?.tick()
            }
        }
    }

    /// Called when the app goes to the background.
    func pause() {
        loop?.cancel()
        loop = nil
        save()
        if remindersOn { Reminders.schedule(for: state) }
    }

    private func tick() {
        let now = Date()
        let elapsed = now.timeIntervalSince(lastTick)
        lastTick = now
        if elapsed > 5 {
            // The loop was held up (debugger, system pause): treat it as time away.
            creditTimeAway(elapsed)
        } else {
            for payout in state.advance(by: elapsed) {
                payoutPops[payout.business] = PayoutPop(amount: payout.amount)
            }
        }
        celebrate(state.unlockAchievements())
        sinceSave += elapsed
        if sinceSave >= Self.autosaveInterval {
            sinceSave = 0
            save()
        }
    }

    private func creditTimeAway(_ seconds: Double) {
        let earned = state.applyOfflineProgress(seconds: seconds)
        if earned > 0 && seconds >= 30 {
            welcomeBack = WelcomeBack(seconds: min(seconds, Balance.offlineCap), earnings: earned)
        }
    }

    func save() {
        state.lastSaved = Date()
        saveFile.save(state)
    }

    // MARK: Player actions

    func tap(_ index: Int) {
        if state.tap(index) { sounds.play(.tap) }
    }

    func buy(_ index: Int) {
        guard let events = state.buy(index, amount: buyAmount) else { return }
        purchaseCount += 1
        let reachedMilestone = events.contains {
            if case .milestone = $0 { return true } else { return false }
        }
        sounds.play(reachedMilestone ? .milestone : .buy)
        for event in events {
            switch event {
            case .opened(let i):
                show("\(Balance.businesses[i].name) is open for business")
            case .milestone(let i, let count):
                celebrationCount += 1
                milestonePops[i] = MilestonePop()
                show("\(Balance.businesses[i].name) reached \(count): profit ×2")
            }
        }
    }

    func hireManager(_ index: Int) {
        guard state.hireManager(index) else { return }
        purchaseCount += 1
        sounds.play(.hire)
        let spec = Balance.businesses[index]
        show("\(spec.managerName) now runs your \(spec.name.lowercased())")
    }

    func buyUpgrade(_ upgrade: UpgradeSpec) {
        guard state.buyUpgrade(upgrade.id) else { return }
        purchaseCount += 1
        sounds.play(.buy)
        show("\(upgrade.name): \(upgrade.detail.lowercased())")
    }

    func openChest() {
        let now = Date()
        let day = state.nextChestStreak(now: now)
        guard let reward = state.openChest(now: now) else { return }
        celebrationCount += 1
        sounds.play(.milestone)
        if remindersOn { Reminders.requestPermission() }
        show("Tide chest: +\(Format.number(reward))" + (day > 1 ? " (day \(day) streak)" : ""))
    }

    func startSurge() {
        guard state.startSurge() else { return }
        celebrationCount += 1
        sounds.play(.surge)
        if remindersOn { Reminders.requestPermission() }
        show("Tide surge! Every profit ×\(Format.number(Balance.surgeMultiplier)) for \(Int(Balance.surgeDuration / 60)) minutes")
    }

    func rideHighTide() {
        let gained = state.rideHighTide()
        guard gained > 0 else { return }
        celebrationCount += 1
        sounds.play(.tide)
        save()
        show("The tide brought \(Format.number(gained)) moonstones")
    }

    private func celebrate(_ achievements: [AchievementSpec]) {
        guard let first = achievements.first else { return }
        celebrationCount += 1
        sounds.play(.milestone)
        let bonus = Format.percent(Balance.achievementBonus * Double(achievements.count))
        show("Achievement: \(first.name)" + (achievements.count > 1 ? " and \(achievements.count - 1) more" : "") + " (\(bonus) profit)")
    }

    func eraseEverything() {
        state = GameState()
        saveFile.erase()
        save()
    }

    // MARK: Toasts

    private func show(_ message: String) {
        let next = Toast(message: message)
        withAnimation(.spring(duration: 0.3)) { toast = next }
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { self?.toast = nil }
        }
    }
}
