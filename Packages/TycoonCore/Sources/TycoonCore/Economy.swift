import Foundation

/// How many units the buy button buys.
public enum BuyAmount: String, CaseIterable, Codable, Sendable {
    case one, ten, hundred, nextMilestone, max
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

    /// Every profit multiplier for one business: milestones × moonstones × upgrades.
    public func multiplier(_ index: Int) -> Double {
        var m = Economy.milestoneMultiplier(owned: owned[index]) * moonstoneMultiplier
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

    /// Runs the game forward while it's open. Managed businesses loop; tapped ones finish once.
    public mutating func advance(by seconds: Double) {
        guard seconds > 0 else { return }
        for i in owned.indices where owned[i] > 0 && (hasManager[i] || running[i]) {
            let cycle = Balance.businesses[i].cycleTime
            progress[i] += seconds
            guard progress[i] >= cycle else { continue }
            if hasManager[i] {
                let cycles = (progress[i] / cycle).rounded(.down)
                earn(revenuePerCycle(i) * cycles)
                progress[i] -= cycles * cycle
            } else {
                earn(revenuePerCycle(i))
                progress[i] = 0
                running[i] = false
            }
        }
    }

    /// Credits time spent away, capped at `Balance.offlineCap`. Returns the coins earned.
    @discardableResult
    public mutating func applyOfflineProgress(seconds: Double) -> Double {
        let away = Swift.min(Swift.max(0, seconds), Balance.offlineCap)
        var earned = 0.0
        for i in owned.indices where owned[i] > 0 {
            if hasManager[i] {
                earned += incomePerSecond(i) * away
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
        self = fresh
        return gained
    }
}
