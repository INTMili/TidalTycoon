import Foundation

/// One business the player can buy. All money values are in coins.
public struct BusinessSpec: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    /// Price of the very first unit.
    public let baseCost: Double
    /// Each unit costs `growth` times more than the one before.
    public let growth: Double
    /// Seconds per production cycle.
    public let cycleTime: Double
    /// Coins per cycle for each unit owned, before multipliers.
    public let baseRevenue: Double
    public let managerCost: Double
    public let managerName: String
}

/// A one-time purchase that multiplies profit.
public struct UpgradeSpec: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let detail: String
    public let cost: Double
    /// The business it boosts, or `nil` for every business.
    public let businessIndex: Int?
    public let multiplier: Double
}

/// Every tuning number in the game lives here.
/// `web/index.html` holds the same numbers, and `tools/sim.js` simulates a player against them.
public enum Balance {
    public static let businesses: [BusinessSpec] = [
        BusinessSpec(id: "shell", name: "Shell stall",  baseCost: 4,     growth: 1.07, cycleTime: 1,   baseRevenue: 1,     managerCost: 60,    managerName: "Pip the hermit crab"),
        BusinessSpec(id: "kelp",  name: "Kelp farm",    baseCost: 60,    growth: 1.15, cycleTime: 3,   baseRevenue: 20,    managerCost: 1e3,   managerName: "Moss the sea turtle"),
        BusinessSpec(id: "pearl", name: "Pearl divers", baseCost: 900,   growth: 1.14, cycleTime: 7,   baseRevenue: 250,   managerCost: 1.5e4, managerName: "Marlo the otter"),
        BusinessSpec(id: "reef",  name: "Reef tours",   baseCost: 1.3e4, growth: 1.13, cycleTime: 15,  baseRevenue: 3200,  managerCost: 2.5e5, managerName: "Captain Gill"),
        BusinessSpec(id: "sub",   name: "Sub dock",     baseCost: 2e5,   growth: 1.12, cycleTime: 40,  baseRevenue: 5e4,   managerCost: 4e6,   managerName: "Ivy the walrus"),
        BusinessSpec(id: "lab",   name: "Deep lab",     baseCost: 3e6,   growth: 1.11, cycleTime: 90,  baseRevenue: 7e5,   managerCost: 7e7,   managerName: "Dr. Ink the octopus"),
        BusinessSpec(id: "glow",  name: "Glow plant",   baseCost: 5e7,   growth: 1.10, cycleTime: 200, baseRevenue: 1.2e7, managerCost: 1.2e9, managerName: "Lumen the anglerfish"),
        BusinessSpec(id: "city",  name: "Sunken city",  baseCost: 8e8,   growth: 1.09, cycleTime: 480, baseRevenue: 2e8,   managerCost: 2e10,  managerName: "Mayor Tide the whale"),
    ]

    /// Owning this many of a business doubles its profit, once per milestone.
    public static let milestones: [Int] = [10, 25, 50, 100, 150, 200, 250, 300, 400, 500]
    public static let milestoneMultiplier: Double = 2

    /// Moonstones claimable = floor(sqrt(all-time earnings / moonstoneUnit)).
    public static let moonstoneUnit: Double = 1e9
    /// Each moonstone adds this fraction to every profit (0.02 = +2%).
    public static let moonstoneBonus: Double = 0.02

    /// Managers earn for at most this long while the app is closed.
    public static let offlineCap: Double = 8 * 3600

    /// Tide surge: a free profit boost the player switches on, then waits out a cooldown.
    public static let surgeMultiplier: Double = 2
    public static let surgeDuration: Double = 10 * 60
    /// Counted from the moment a surge starts.
    public static let surgeCooldown: Double = 4 * 3600

    /// Daily tide chest: free coins once a day, more for opening it on consecutive days.
    /// Ready again this long after the last one was opened.
    public static let chestInterval: Double = 20 * 3600
    /// Opening the next chest within this long of the last one continues the streak.
    public static let chestStreakWindow: Double = 48 * 3600
    /// A chest is worth this many seconds of manager income (without the surge)...
    public static let chestIncomeSeconds: Double = 30 * 60
    /// ...and never less than this, so it helps before the first manager too.
    public static let chestMinimum: Double = 50
    /// Each day of streak after the first adds this much, up to `chestMaxStreak` days.
    public static let chestStreakBonus: Double = 0.25
    public static let chestMaxStreak = 7

    public static let upgrades: [UpgradeSpec] = {
        var list: [UpgradeSpec] = []
        let tiers: [Double] = [1e3, 1e6, 1e9]
        for (tier, factor) in tiers.enumerated() {
            for (index, business) in businesses.enumerated() {
                list.append(UpgradeSpec(
                    id: "\(business.id)\(tier + 1)",
                    name: "\(business.name) ×3",
                    detail: "Profit boost, level \(tier + 1)",
                    cost: business.baseCost * factor * Double(tier + 1),
                    businessIndex: index,
                    multiplier: 3
                ))
            }
        }
        let tideNames = ["Spring tide", "King tide", "Supermoon tide", "Perigean tide"]
        let tideCosts: [Double] = [1e10, 1e13, 1e16, 1e19]
        for (k, cost) in tideCosts.enumerated() {
            list.append(UpgradeSpec(
                id: "all\(k + 1)",
                name: tideNames[k],
                detail: "Every business ×3",
                cost: cost,
                businessIndex: nil,
                multiplier: 3
            ))
        }
        return list.sorted { $0.cost < $1.cost }
    }()
}

/// A goal that adds a permanent profit bonus once reached. Kept through high tides.
public struct AchievementSpec: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let detail: String
    public let isMet: @Sendable (GameState) -> Bool
}

extension Balance {
    /// Each unlocked achievement adds this fraction to every profit (0.05 = +5%).
    public static let achievementBonus: Double = 0.05

    public static let achievements: [AchievementSpec] = [
        AchievementSpec(id: "shells-100", name: "Shell seller", detail: "Own 100 shell stalls") { $0.owned[0] >= 100 },
        AchievementSpec(id: "first-manager", name: "Delegator", detail: "Hire your first manager") { $0.hasManager.contains(true) },
        AchievementSpec(id: "earn-1m", name: "Pocket money", detail: "Earn 1M in one tide") { $0.earnedThisTide >= 1e6 },
        AchievementSpec(id: "earn-1b", name: "Treasure chest", detail: "Earn 1B in one tide") { $0.earnedThisTide >= 1e9 },
        AchievementSpec(id: "open-all", name: "Whole ocean", detail: "Open all 8 businesses") { $0.owned.allSatisfy { $0 > 0 } },
        AchievementSpec(id: "full-crew", name: "Full crew", detail: "Hire every manager") { $0.hasManager.allSatisfy { $0 } },
        AchievementSpec(id: "first-surge", name: "Wave rider", detail: "Start a tide surge") { $0.surgesStarted >= 1 },
        AchievementSpec(id: "first-tide", name: "Moonstruck", detail: "Ride the high tide") { $0.tidesRidden >= 1 },
        AchievementSpec(id: "earn-1t", name: "Sunken fortune", detail: "Earn 1T in one tide") { $0.earnedThisTide >= 1e12 },
        AchievementSpec(id: "any-500", name: "Deep roots", detail: "Own 500 of one business") { $0.owned.contains { $0 >= 500 } },
        AchievementSpec(id: "surges-10", name: "Tide chaser", detail: "Start 10 tide surges") { $0.surgesStarted >= 10 },
        AchievementSpec(id: "stones-100", name: "Moon collector", detail: "Hold 100 moonstones") { $0.moonstones >= 100 },
    ]
}
