import Foundation

/// Everything that gets saved. Arrays are indexed like `Balance.businesses`.
public struct GameState: Codable, Equatable, Sendable {
    public static let saveVersion = 1

    public var cash: Double
    public var earnedThisTide: Double
    public var earnedAllTime: Double
    /// Whole numbers, stored as Double so late-game values can't overflow.
    public var moonstones: Double
    public var owned: [Int]
    public var hasManager: [Bool]
    /// Whether an unmanaged business has a tapped cycle in progress.
    public var running: [Bool]
    /// Seconds into the current cycle.
    public var progress: [Double]
    public var upgrades: Set<String>
    /// Seconds left on an active tide surge (0 when none is running).
    public var surgeRemaining: Double
    /// Seconds until the next tide surge can start.
    public var surgeCooldownRemaining: Double
    /// Unlocked achievement ids, and the counters some achievements need. Kept through high tides.
    public var achievements: Set<String>
    public var surgesStarted: Int
    public var tidesRidden: Int
    /// When the last daily tide chest was opened, and which day of the streak it was. Kept through high tides.
    public var lastChestOpened: Date?
    public var chestStreak: Int
    public var lastSaved: Date

    /// A new game: one shell stall and no cash.
    public init(now: Date = Date()) {
        let count = Balance.businesses.count
        cash = 0
        earnedThisTide = 0
        earnedAllTime = 0
        moonstones = 0
        owned = Array(repeating: 0, count: count)
        owned[0] = 1
        hasManager = Array(repeating: false, count: count)
        running = Array(repeating: false, count: count)
        progress = Array(repeating: 0, count: count)
        upgrades = []
        surgeRemaining = 0
        surgeCooldownRemaining = 0
        achievements = []
        surgesStarted = 0
        tidesRidden = 0
        lastChestOpened = nil
        chestStreak = 0
        lastSaved = now
    }

    // MARK: Codable
    // Decoding is forgiving so older saves keep loading after you add businesses or fields.

    private enum CodingKeys: String, CodingKey {
        case version, cash, earnedThisTide, earnedAllTime, moonstones
        case owned, hasManager, running, progress, upgrades, lastSaved
        case surgeRemaining, surgeCooldownRemaining
        case achievements, surgesStarted, tidesRidden
        case lastChestOpened, chestStreak
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        cash = try c.decodeIfPresent(Double.self, forKey: .cash) ?? 0
        earnedThisTide = try c.decodeIfPresent(Double.self, forKey: .earnedThisTide) ?? 0
        earnedAllTime = try c.decodeIfPresent(Double.self, forKey: .earnedAllTime) ?? 0
        moonstones = try c.decodeIfPresent(Double.self, forKey: .moonstones) ?? 0
        owned = try Self.fit(c.decodeIfPresent([Int].self, forKey: .owned), to: owned)
        hasManager = try Self.fit(c.decodeIfPresent([Bool].self, forKey: .hasManager), to: hasManager)
        running = try Self.fit(c.decodeIfPresent([Bool].self, forKey: .running), to: running)
        progress = try Self.fit(c.decodeIfPresent([Double].self, forKey: .progress), to: progress)
        let knownUpgrades = Set(Balance.upgrades.map(\.id))
        upgrades = (try c.decodeIfPresent(Set<String>.self, forKey: .upgrades) ?? []).intersection(knownUpgrades)
        surgeRemaining = try c.decodeIfPresent(Double.self, forKey: .surgeRemaining) ?? 0
        surgeCooldownRemaining = try c.decodeIfPresent(Double.self, forKey: .surgeCooldownRemaining) ?? 0
        let knownAchievements = Set(Balance.achievements.map(\.id))
        achievements = (try c.decodeIfPresent(Set<String>.self, forKey: .achievements) ?? []).intersection(knownAchievements)
        surgesStarted = try c.decodeIfPresent(Int.self, forKey: .surgesStarted) ?? 0
        tidesRidden = try c.decodeIfPresent(Int.self, forKey: .tidesRidden) ?? 0
        lastChestOpened = try c.decodeIfPresent(Date.self, forKey: .lastChestOpened)
        chestStreak = try c.decodeIfPresent(Int.self, forKey: .chestStreak) ?? 0
        lastSaved = try c.decodeIfPresent(Date.self, forKey: .lastSaved) ?? Date()
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Self.saveVersion, forKey: .version)
        try c.encode(cash, forKey: .cash)
        try c.encode(earnedThisTide, forKey: .earnedThisTide)
        try c.encode(earnedAllTime, forKey: .earnedAllTime)
        try c.encode(moonstones, forKey: .moonstones)
        try c.encode(owned, forKey: .owned)
        try c.encode(hasManager, forKey: .hasManager)
        try c.encode(running, forKey: .running)
        try c.encode(progress, forKey: .progress)
        try c.encode(upgrades.sorted(), forKey: .upgrades)
        try c.encode(surgeRemaining, forKey: .surgeRemaining)
        try c.encode(surgeCooldownRemaining, forKey: .surgeCooldownRemaining)
        try c.encode(achievements.sorted(), forKey: .achievements)
        try c.encode(surgesStarted, forKey: .surgesStarted)
        try c.encode(tidesRidden, forKey: .tidesRidden)
        try c.encodeIfPresent(lastChestOpened, forKey: .lastChestOpened)
        try c.encode(chestStreak, forKey: .chestStreak)
        try c.encode(lastSaved, forKey: .lastSaved)
    }

    /// Pads or trims a saved array to the current number of businesses.
    private static func fit<T>(_ saved: [T]?, to defaults: [T]) -> [T] {
        guard let saved else { return defaults }
        return defaults.indices.map { $0 < saved.count ? saved[$0] : defaults[$0] }
    }
}
