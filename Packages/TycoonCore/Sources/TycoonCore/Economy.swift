import Foundation

/// How many units the buy button buys.
public enum BuyAmount: String, CaseIterable, Codable, Sendable {
    case one, ten, hundred, nextMilestone, max
}

/// One business finishing one or more cycles during `advance(by:)`.
public struct CyclePayout: Equatable, Sendable {
    public let business: Int
    public let amount: Double
}

/// Things worth celebrating in the UI after a purchase.
public enum GameEvent: Equatable, Sendable {
    case opened(business: Int)
    case milestone(business: Int, count: Int)
}

/// Pure formulas, no state.
public enum Economy {
    /// Price of buying `count` more units when `owned` are already owned (geometric series).
    public static func cost(_ spec: BusinessSpec, owned: Int, count: Int) -> Double {
        guard count > 0 else { return 0 }
        let g = spec.growth
        return spec.baseCost * pow(g, Double(owned)) * (pow(g, Double(count)) - 1) / (g - 1)
    }

    /// The most units `cash` can buy right now.
    public static func maxAffordable(_ spec: BusinessSpec, owned: Int, cash: Double) -> Int {
        guard cash > 0 else { return 0 }
        let g = spec.growth
        let next = spec.baseCost * pow(g, Double(owned))
        let estimate = log(cash * (g - 1) / next + 1) / log(g)
        guard estimate.isFinite, estimate > 0 else { return 0 }
        var count = Int(min(estimate.rounded(.down), 100_000))
        while count > 0 && cost(spec, owned: owned, count: count) > cash { count -= 1 }
        return count
    }

    public static func milestoneMultiplier(owned: Int) -> Double {
        let reached = Balance.milestones.filter { owned >= $0 }.count
        return pow(Balance.milestoneMultiplier, Double(reached))
    }

    public static func nextMilestone(after owned: Int) -> Int? {
        Balance.milestones.first { $0 > owned }
    }

    /// Total moonstones that all-time earnings are worth.
    public static func moonstones(forEarnings earnings: Double) -> Double {
        guard earnings > 0 else { return 0 }
        return (earnings / Balance.moonstoneUnit).squareRoot().rounded(.down)
    }

    /// All-time earnings needed to be worth `stones` moonstones.
    public static func earningsNeeded(forMoonstones stones: Double) -> Double {
        stones * stones * Balance.moonstoneUnit
    }
}

// MARK: - Reading the state

extension GameState {
    public var moonstoneMultiplier: Double { 1 + Balance.moonstoneBonus * moonstones }

    public var isSurging: Bool { surgeRemaining > 0 }
    public var canStartSurge: Bool { surgeRemaining <= 0 && surgeCooldownRemaining <= 0 }
    public var surgeMultiplier: Double { isSurging ? Balance.surgeMultiplier : 1 }
    public var achievementMultiplier: Double { 1 + Balance.achievementBonus * Double(achievements.count) }

    /// Every profit multiplier for one business: milestones × moonstones × achievements × upgrades × surge.
    public func multiplier(_ index: Int) -> Double {
        var m = Economy.milestoneMultiplier(owned: owned[index]) * moonstoneMultiplier
            * achievementMultiplier * surgeMultiplier
        for upgrade in Balance.upgrades where upgrades.contains(upgrade.id) {
            if upgrade.businessIndex == nil || upgrade.businessIndex == index { m *= upgrade.multiplier }
        }
        return m
    }

    public func revenuePerCycle(_ index: Int) -> Double {
        Balance.businesses[index].baseRevenue * Double(owned[index]) * multiplier(index)
    }

    public func incomePerSecond(_ index: Int) -> Double {
        revenuePerCycle(index) / Balance.businesses[index].cycleTime
    }

    /// What the managers earn per second, which is also the offline rate.
    public var idleIncomePerSecond: Double {
        owned.indices.reduce(0) { sum, i in
            sum + (hasManager[i] && owned[i] > 0 ? incomePerSecond(i) : 0)
        }
    }

    public var claimableMoonstones: Double {
        max(0, Economy.moonstones(forEarnings: earnedAllTime) - moonstones)
    }

    public func quantity(for amount: BuyAmount, index: Int) -> Int {
        switch amount {
        case .one: return 1
        case .ten: return 10
        case .hundred: return 100
        case .nextMilestone:
            guard let next = Economy.nextMilestone(after: owned[index]) else { return 1 }
            return next - owned[index]
        case .max:
            let spec = Balance.businesses[index]
            return Swift.max(1, Economy.maxAffordable(spec, owned: owned[index], cash: cash))
        }
    }

    public func cost(of index: Int, count: Int) -> Double {
        Economy.cost(Balance.businesses[index], owned: owned[index], count: count)
    }

    /// Owned businesses plus the next two, so the player always has a goal in sight.
    public var visibleBusinessCount: Int {
        let highest = owned.lastIndex(where: { $0 > 0 }) ?? -1
        return min(owned.count, highest + 3)
    }

    public var affordableManagerCount: Int {
        Balance.businesses.indices.filter {
            owned[$0] > 0 && !hasManager[$0] && cash >= Balance.businesses[$0].managerCost
        }.count
    }

    public var affordableUpgradeCount: Int {
        Balance.upgrades.filter { !upgrades.contains($0.id) && cash >= $0.cost }.count
    }

    // MARK: Daily tide chest

    /// Seconds until the next chest can be opened; 0 when it's ready.
    /// If the clock has gone backwards since the last chest, it's ready rather than stuck.
    public func chestReadyIn(now: Date) -> Double {
        guard let last = lastChestOpened else { return 0 }
        let elapsed = now.timeIntervalSince(last)
        guard elapsed >= 0 else { return 0 }
        return Swift.max(0, Balance.chestInterval - elapsed)
    }

    public func isChestReady(now: Date) -> Bool { chestReadyIn(now: now) <= 0 }

    /// Which day of the streak the next chest counts as: the streak goes on if the last chest
    /// was opened recently enough, and starts over at day 1 if not.
    public func nextChestStreak(now: Date) -> Int {
        guard let last = lastChestOpened, now.timeIntervalSince(last) <= Balance.chestStreakWindow else { return 1 }
        return Swift.min(chestStreak + 1, Balance.chestMaxStreak)
    }

    /// Coins in the next chest: some minutes of manager income, plus the streak bonus.
    public func chestReward(now: Date) -> Double {
        let income = idleIncomePerSecond / surgeMultiplier * Balance.chestIncomeSeconds
        let streak = Double(nextChestStreak(now: now) - 1)
        return Swift.max(income, Balance.chestMinimum) * (1 + Balance.chestStreakBonus * streak)
    }
}

// MARK: - Changing the state

extension GameState {
    public mutating func earn(_ amount: Double) {
        guard amount > 0, amount.isFinite else { return }
        cash = Swift.min(cash + amount, .greatestFiniteMagnitude)
        earnedThisTide = Swift.min(earnedThisTide + amount, .greatestFiniteMagnitude)
        earnedAllTime = Swift.min(earnedAllTime + amount, .greatestFiniteMagnitude)
    }

    /// Buys units of a business. Returns what happened, or `nil` if the player can't afford it.
    @discardableResult
    public mutating func buy(_ index: Int, amount: BuyAmount) -> [GameEvent]? {
        let count = quantity(for: amount, index: index)
        let price = cost(of: index, count: count)
        guard price <= cash else { return nil }
        let before = owned[index]
        cash -= price
        owned[index] += count
        var events: [GameEvent] = []
        if before == 0 { events.append(.opened(business: index)) }
        for m in Balance.milestones where before < m && owned[index] >= m {
            events.append(.milestone(business: index, count: m))
        }
        return events
    }

    /// Starts one production cycle of an unmanaged business.
    @discardableResult
    public mutating func tap(_ index: Int) -> Bool {
        guard owned[index] > 0, !hasManager[index], !running[index] else { return false }
        running[index] = true
        progress[index] = 0
        return true
    }

    @discardableResult
    public mutating func hireManager(_ index: Int) -> Bool {
        let price = Balance.businesses[index].managerCost
        guard owned[index] > 0, !hasManager[index], cash >= price else { return false }
        cash -= price
        hasManager[index] = true
        running[index] = false
        return true
    }

    @discardableResult
    public mutating func buyUpgrade(_ id: String) -> Bool {
        guard let upgrade = Balance.upgrades.first(where: { $0.id == id }),
              !upgrades.contains(id), cash >= upgrade.cost else { return false }
        cash -= upgrade.cost
        upgrades.insert(id)
        return true
    }

    /// Unlocks every achievement whose goal is now met. Returns the new ones, for the UI to celebrate.
    @discardableResult
    public mutating func unlockAchievements() -> [AchievementSpec] {
        let snapshot = self
        let new = Balance.achievements.filter { !achievements.contains($0.id) && $0.isMet(snapshot) }
        for achievement in new { achievements.insert(achievement.id) }
        return new
    }

    /// Opens the daily tide chest if it's ready. Returns the coins it held, or `nil` if it isn't ready.
    @discardableResult
    public mutating func openChest(now: Date = Date()) -> Double? {
        guard isChestReady(now: now) else { return nil }
        let reward = chestReward(now: now)
        chestStreak = nextChestStreak(now: now)
        lastChestOpened = now
        earn(reward)
        return reward
    }

    /// Starts a tide surge if one is ready.
    @discardableResult
    public mutating func startSurge() -> Bool {
        guard canStartSurge else { return false }
        surgeRemaining = Balance.surgeDuration
        surgeCooldownRemaining = Balance.surgeCooldown
        surgesStarted += 1
        return true
    }

    private mutating func runSurgeClock(_ seconds: Double) {
        surgeRemaining = Swift.max(0, surgeRemaining - seconds)
        surgeCooldownRemaining = Swift.max(0, surgeCooldownRemaining - seconds)
    }

    /// Runs the game forward while it's open. Managed businesses loop; tapped ones finish once.
    /// Returns what each business paid out, for on-screen feedback.
    @discardableResult
    public mutating func advance(by seconds: Double) -> [CyclePayout] {
        guard seconds > 0 else { return [] }
        defer { runSurgeClock(seconds) }
        var payouts: [CyclePayout] = []
        for i in owned.indices where owned[i] > 0 && (hasManager[i] || running[i]) {
            let cycle = Balance.businesses[i].cycleTime
            progress[i] += seconds
            guard progress[i] >= cycle else { continue }
            let amount: Double
            if hasManager[i] {
                let cycles = (progress[i] / cycle).rounded(.down)
                amount = revenuePerCycle(i) * cycles
                progress[i] -= cycles * cycle
            } else {
                amount = revenuePerCycle(i)
                progress[i] = 0
                running[i] = false
            }
            earn(amount)
            payouts.append(CyclePayout(business: i, amount: amount))
        }
        return payouts
    }

    /// Credits time spent away, capped at `Balance.offlineCap`. Returns the coins earned.
    @discardableResult
    public mutating func applyOfflineProgress(seconds: Double) -> Double {
        let away = Swift.min(Swift.max(0, seconds), Balance.offlineCap)
        // Only the part of the time away that the surge covered earns the surge bonus.
        let surged = Swift.min(surgeRemaining, away)
        var earned = 0.0
        for i in owned.indices where owned[i] > 0 {
            if hasManager[i] {
                let rate = incomePerSecond(i)
                earned += rate * surged + rate / surgeMultiplier * (away - surged)
            } else if running[i] {
                if progress[i] + away >= Balance.businesses[i].cycleTime {
                    earned += revenuePerCycle(i)
                    running[i] = false
                    progress[i] = 0
                } else {
                    progress[i] += away
                }
            }
        }
        earn(earned)
        runSurgeClock(Swift.max(0, seconds)) // the cooldown runs on real time, not the capped time
        return earned
    }

    /// Prestige: start over, keeping moonstones and all-time earnings. Returns moonstones gained.
    @discardableResult
    public mutating func rideHighTide(now: Date = Date()) -> Double {
        let gained = claimableMoonstones
        guard gained > 0 else { return 0 }
        var fresh = GameState(now: now)
        fresh.moonstones = moonstones + gained
        fresh.earnedAllTime = earnedAllTime
        fresh.surgeRemaining = surgeRemaining
        fresh.surgeCooldownRemaining = surgeCooldownRemaining
        fresh.achievements = achievements
        fresh.surgesStarted = surgesStarted
        fresh.tidesRidden = tidesRidden + 1
        fresh.lastChestOpened = lastChestOpened
        fresh.chestStreak = chestStreak
        self = fresh
        return gained
    }
}
