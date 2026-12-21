import UserNotifications
import TycoonCore

/// Local notifications that bring the player back: when the tide surge recharges,
/// when the daily chest is ready again, and when managers have earned all they can while the app is closed.
@MainActor
enum Reminders {
    /// Shows the system prompt the first time; afterwards it returns at once.
    static func requestPermission() {
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        }
    }

    /// Called when the app goes to the background.
    static func schedule(for state: GameState) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        if state.surgeCooldownRemaining > 0 {
            add(to: center, id: "surge-ready",
                title: "Your tide surge is ready",
                body: "Double every profit for \(Int(Balance.surgeDuration / 60)) minutes.",
                after: state.surgeCooldownRemaining)
        }
        let now = Date()
        if state.lastChestOpened != nil, state.chestReadyIn(now: now) > 0 {
            let day = state.nextChestStreak(now: now.addingTimeInterval(state.chestReadyIn(now: now)))
            add(to: center, id: "chest-ready",
                title: "Your tide chest is ready",
                body: day > 1 ? "Open it today for day \(day) of your streak." : "Open it for free coins.",
                after: state.chestReadyIn(now: now))
        }
        if state.hasManager.contains(true) {
            add(to: center, id: "vaults-full",
                title: "The vaults are full",
                body: "Your managers have earned all they can while you're away. Come and collect!",
                after: Balance.offlineCap)
        }
    }

    /// Called when the app opens: the player is here, so nothing needs to remind them.
    static func clear() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    private static func add(to center: UNUserNotificationCenter, id: String, title: String, body: String, after seconds: Double) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, seconds), repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger)) { _ in }
    }
}
