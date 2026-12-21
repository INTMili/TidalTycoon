import XCTest
@testable import TycoonCore

final class EconomyTests: XCTestCase {
    let shell = Balance.businesses[0]
    let kelp = Balance.businesses[1]

    func testFirstUnitCostsBaseCost() {
        XCTAssertEqual(Economy.cost(kelp, owned: 0, count: 1), kelp.baseCost, accuracy: 1e-9)
    }

    func testBulkCostMatchesSumOfSingles() {
        var sum = 0.0
        for n in 5..<15 { sum += Economy.cost(kelp, owned: n, count: 1) }
        XCTAssertEqual(Economy.cost(kelp, owned: 5, count: 10), sum, accuracy: sum * 1e-9)
    }

    func testMaxAffordableIsTight() {
        for cash in [0.0, 3, 59, 60, 1234, 9.9e9, 1e30] {
            let k = Economy.maxAffordable(kelp, owned: 7, cash: cash)
            XCTAssertLessThanOrEqual(Economy.cost(kelp, owned: 7, count: k), cash)
            XCTAssertGreaterThan(Economy.cost(kelp, owned: 7, count: k + 1), cash)
        }
    }

    func testMilestonesDoubleProfit() {
        XCTAssertEqual(Economy.milestoneMultiplier(owned: 9), 1)
        XCTAssertEqual(Economy.milestoneMultiplier(owned: 10), 2)
        XCTAssertEqual(Economy.milestoneMultiplier(owned: 25), 4)
        XCTAssertEqual(Economy.nextMilestone(after: 25), 50)
        XCTAssertNil(Economy.nextMilestone(after: 500))
    }

    func testMoonstoneFormula() {
        XCTAssertEqual(Economy.moonstones(forEarnings: 0), 0)
        XCTAssertEqual(Economy.moonstones(forEarnings: 4e9), 2)
        XCTAssertEqual(Economy.moonstones(forEarnings: 1e11), 10)
        XCTAssertEqual(Economy.earningsNeeded(forMoonstones: 10), 1e11)
    }

    func testUpgradesAreSortedAndUnique() {
        let costs = Balance.upgrades.map(\.cost)
        XCTAssertEqual(costs, costs.sorted())
        XCTAssertEqual(Set(Balance.upgrades.map(\.id)).count, Balance.upgrades.count)
        XCTAssertEqual(Balance.upgrades.count, Balance.businesses.count * 3 + 4)
    }
}

final class GameStateTests: XCTestCase {
    func testNewGameHasOneShellStall() {
        let s = GameState()
        XCTAssertEqual(s.owned[0], 1)
        XCTAssertEqual(s.cash, 0)
        XCTAssertEqual(s.visibleBusinessCount, 3)
    }

    func testTapRunsOneCycle() {
        var s = GameState()
        s.advance(by: 5)
        XCTAssertEqual(s.cash, 0, "nothing runs until you tap")
        XCTAssertTrue(s.tap(0))
        XCTAssertFalse(s.tap(0), "already running")
        XCTAssertEqual(s.advance(by: 0.5), [])
        XCTAssertEqual(s.cash, 0)
        XCTAssertEqual(s.advance(by: 0.6), [CyclePayout(business: 0, amount: 1)])
        XCTAssertEqual(s.cash, 1)
        s.advance(by: 5)
        XCTAssertEqual(s.cash, 1, "one tap, one cycle")
    }

    func testBuyingSpendsCashAndReportsEvents() {
        var s = GameState()
        s.cash = 1_000_000
        let opened = s.buy(1, amount: .one)
        XCTAssertEqual(opened, [GameEvent.opened(business: 1)])
        XCTAssertEqual(s.owned[1], 1)
        let events = s.buy(0, amount: .nextMilestone)
        XCTAssertEqual(s.owned[0], 10)
        XCTAssertEqual(events, [GameEvent.milestone(business: 0, count: 10)])
        XCTAssertLessThan(s.cash, 1_000_000)
    }

    func testCannotBuyWhatYouCannotAfford() {
        var s = GameState()
        s.cash = 3
        XCTAssertNil(s.buy(0, amount: .one))
        XCTAssertEqual(s.owned[0], 1)
        XCTAssertEqual(s.cash, 3)
        XCTAssertEqual(s.quantity(for: .max, index: 0), 1, "max shows at least one")
    }

    func testManagerRunsBusinessContinuously() {
        var s = GameState()
        s.cash = Balance.businesses[0].managerCost
        XCTAssertTrue(s.hireManager(0))
        XCTAssertEqual(s.cash, 0)
        for _ in 0..<100 { s.advance(by: 0.1) }
        XCTAssertEqual(s.cash, 10, accuracy: 1.0001)
        XCTAssertEqual(s.idleIncomePerSecond, 1)
    }

    func testUpgradeMultipliesProfit() {
        var s = GameState()
        let upgrade = Balance.upgrades.first(where: { $0.businessIndex == 0 })!
        s.cash = upgrade.cost
        let before = s.revenuePerCycle(0)
        XCTAssertTrue(s.buyUpgrade(upgrade.id))
        XCTAssertEqual(s.revenuePerCycle(0), before * 3)
        XCTAssertFalse(s.buyUpgrade(upgrade.id), "only once")
    }

    func testOfflineProgressIsCapped() {
        var s = GameState()
        s.hasManager[0] = true
        let earned = s.applyOfflineProgress(seconds: 100 * 3600)
        XCTAssertEqual(earned, Balance.offlineCap * s.incomePerSecond(0), accuracy: 1e-6)
    }

    func testOfflineFinishesATappedCycleOnlyIfItWouldHaveEnded() {
        var s = GameState()
        s.cash = 1e9
        s.buy(5, amount: .one) // deep lab, 90 s cycle
        s.tap(5)
        XCTAssertEqual(s.applyOfflineProgress(seconds: 30), 0)
        XCTAssertTrue(s.running[5])
        XCTAssertGreaterThan(s.applyOfflineProgress(seconds: 60), 0)
        XCTAssertFalse(s.running[5])
    }

    func testHighTideKeepsMoonstonesAndResetsTheRest() {
        var s = GameState()
        s.earn(1e11)
        s.owned[3] = 40
        s.hasManager[0] = true
        s.upgrades.insert("shell1")
        XCTAssertEqual(s.claimableMoonstones, 10)
        XCTAssertEqual(s.rideHighTide(), 10)
        XCTAssertEqual(s.moonstones, 10)
        XCTAssertEqual(s.cash, 0)
        XCTAssertEqual(s.owned, GameState().owned)
        XCTAssertTrue(s.upgrades.isEmpty)
        XCTAssertEqual(s.earnedAllTime, 1e11)
        XCTAssertEqual(s.claimableMoonstones, 0)
        XCTAssertEqual(s.moonstoneMultiplier, 1.2, accuracy: 1e-12)
    }

    func testSaveRoundTripAndOldSavesLoad() throws {
        var s = GameState(now: Date(timeIntervalSince1970: 1_000_000))
        s.cash = 123.5
        s.owned[2] = 7
        s.upgrades = ["kelp1"]
        let data = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: data), s)

        // A save from a version with fewer businesses and an unknown upgrade still loads.
        let old = #"{"cash": 50, "owned": [3, 2], "hasManager": [true], "upgrades": ["gone"]}"#
        let loaded = try JSONDecoder().decode(GameState.self, from: Data(old.utf8))
        XCTAssertEqual(loaded.cash, 50)
        XCTAssertEqual(loaded.owned.count, Balance.businesses.count)
        XCTAssertEqual(Array(loaded.owned.prefix(3)), [3, 2, 0])
        XCTAssertEqual(loaded.hasManager[0], true)
        XCTAssertTrue(loaded.upgrades.isEmpty)
    }
}

final class SurgeTests: XCTestCase {
    func testSurgeDoublesProfitThenCoolsDown() {
        var s = GameState()
        let base = s.revenuePerCycle(0)
        XCTAssertTrue(s.canStartSurge)
        XCTAssertTrue(s.startSurge())
        XCTAssertEqual(s.revenuePerCycle(0), base * Balance.surgeMultiplier)
        XCTAssertFalse(s.startSurge(), "already running")

        for _ in 0..<Int(Balance.surgeDuration) { s.advance(by: 1) }
        XCTAssertFalse(s.isSurging)
        XCTAssertEqual(s.revenuePerCycle(0), base)
        XCTAssertFalse(s.canStartSurge, "still cooling down")

        s.advance(by: 4) // the game loop never sends more than a few seconds at once
        XCTAssertEqual(s.surgeCooldownRemaining, Balance.surgeCooldown - Balance.surgeDuration - 4, accuracy: 1e-6)
        s.applyOfflineProgress(seconds: Balance.surgeCooldown)
        XCTAssertTrue(s.canStartSurge)
    }

    func testOfflineOnlyBoostsTheSurgedPart() {
        var s = GameState()
        s.hasManager[0] = true // 1 coin per second
        s.startSurge()
        let earned = s.applyOfflineProgress(seconds: Balance.surgeDuration * 2)
        XCTAssertEqual(earned, Balance.surgeDuration * 2 + Balance.surgeDuration * 1, accuracy: 1e-6)
        XCTAssertFalse(s.isSurging)
    }

    func testCooldownFinishesWhileAway() {
        var s = GameState()
        s.startSurge()
        s.applyOfflineProgress(seconds: Balance.surgeCooldown - 1)
        XCTAssertFalse(s.canStartSurge)
        s.applyOfflineProgress(seconds: 1)
        XCTAssertTrue(s.canStartSurge)
    }

    func testSurgeSurvivesTheHighTide() {
        var s = GameState()
        s.earn(1e11)
        s.startSurge()
        s.rideHighTide()
        XCTAssertTrue(s.isSurging)
        XCTAssertFalse(s.canStartSurge)
    }

    func testOldSavesHaveNoSurge() throws {
        let s = try JSONDecoder().decode(GameState.self, from: Data(#"{"cash": 1}"#.utf8))
        XCTAssertEqual(s.surgeRemaining, 0)
        XCTAssertTrue(s.canStartSurge)
    }
}

final class AchievementTests: XCTestCase {
    func testNewGameHasNone() {
        var s = GameState()
        XCTAssertEqual(s.unlockAchievements().map(\.id), [])
        XCTAssertEqual(s.achievementMultiplier, 1)
    }

    func testUnlockingAddsAPermanentBonus() {
        var s = GameState()
        let before = s.revenuePerCycle(0)
        s.owned[0] = 100
        let afterMilestones = s.revenuePerCycle(0)
        XCTAssertEqual(s.unlockAchievements().map(\.id), ["shells-100"])
        XCTAssertEqual(s.unlockAchievements().map(\.id), [], "only once")
        XCTAssertEqual(s.revenuePerCycle(0), afterMilestones * (1 + Balance.achievementBonus), accuracy: 1e-9)
        XCTAssertGreaterThan(afterMilestones, before)
    }

    func testCountersAndHighTide() {
        var s = GameState()
        s.startSurge()
        s.earn(1e12)
        let ids = Set(s.unlockAchievements().map(\.id))
        XCTAssertEqual(ids, ["first-surge", "earn-1m", "earn-1b", "earn-1t"])
        s.rideHighTide()
        XCTAssertEqual(s.tidesRidden, 1)
        XCTAssertEqual(s.unlockAchievements().map(\.id), ["first-tide"])
        XCTAssertEqual(s.achievements.count, 5, "achievements survive the tide")
        XCTAssertEqual(s.surgesStarted, 1)
    }

    func testIdsAreUniqueAndSavesRoundTrip() throws {
        XCTAssertEqual(Set(Balance.achievements.map(\.id)).count, Balance.achievements.count)
        var s = GameState()
        s.owned[0] = 100
        s.unlockAchievements()
        let loaded = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(loaded.achievements, ["shells-100"])
    }
}

final class ChestTests: XCTestCase {
    let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    func hours(_ h: Double) -> Date { start.addingTimeInterval(h * 3600) }

    func testFirstChestIsReadyAndWorthTheMinimum() {
        var s = GameState(now: start)
        XCTAssertTrue(s.isChestReady(now: start))
        XCTAssertEqual(s.nextChestStreak(now: start), 1)
        XCTAssertEqual(s.openChest(now: start), Balance.chestMinimum)
        XCTAssertEqual(s.cash, Balance.chestMinimum)
        XCTAssertEqual(s.earnedThisTide, Balance.chestMinimum)
        XCTAssertFalse(s.isChestReady(now: start))
        XCTAssertNil(s.openChest(now: hours(19)), "not ready again yet")
        XCTAssertEqual(s.chestReadyIn(now: hours(19)), 3600, accuracy: 1e-6)
    }

    func testRewardIsManagerIncomeWithoutTheSurge() {
        var s = GameState(now: start)
        s.owned[0] = 100
        s.hasManager[0] = true
        let income = s.idleIncomePerSecond * Balance.chestIncomeSeconds
        XCTAssertGreaterThan(income, Balance.chestMinimum)
        s.startSurge()
        XCTAssertEqual(s.chestReward(now: start), income, accuracy: 1e-6)
    }

    func testStreakGrowsDailyAndCaps() {
        var s = GameState(now: start)
        for day in 1...9 {
            let now = hours(Double(day - 1) * 24)
            XCTAssertEqual(s.nextChestStreak(now: now), min(day, Balance.chestMaxStreak))
            let expected = Balance.chestMinimum * (1 + Balance.chestStreakBonus * Double(min(day, Balance.chestMaxStreak) - 1))
            XCTAssertEqual(s.openChest(now: now) ?? -1, expected, accuracy: 1e-9)
        }
        XCTAssertEqual(s.chestStreak, Balance.chestMaxStreak)
    }

    func testMissingADayStartsTheStreakOver() {
        var s = GameState(now: start)
        s.openChest(now: start)
        s.openChest(now: hours(24))
        XCTAssertEqual(s.chestStreak, 2)
        XCTAssertEqual(s.nextChestStreak(now: hours(24 + 48)), 3, "48 hours later still counts")
        XCTAssertEqual(s.nextChestStreak(now: hours(24 + 49)), 1)
    }

    func testClockGoingBackwardsDoesNotLockTheChest() {
        var s = GameState(now: start)
        s.openChest(now: start)
        XCTAssertTrue(s.isChestReady(now: hours(-5)))
    }

    func testChestSurvivesHighTideAndOldSaves() throws {
        var s = GameState(now: start)
        s.openChest(now: start)
        s.earn(4e9)
        s.rideHighTide(now: hours(1))
        XCTAssertEqual(s.lastChestOpened, start)
        XCTAssertEqual(s.chestStreak, 1)

        let roundTrip = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(roundTrip.lastChestOpened, start)
        XCTAssertEqual(roundTrip.chestStreak, 1)

        let old = try JSONDecoder().decode(GameState.self, from: Data(#"{"version":1,"cash":5}"#.utf8))
        XCTAssertNil(old.lastChestOpened)
        XCTAssertTrue(old.isChestReady(now: start))
    }
}

final class FormatTests: XCTestCase {
    func testNumbers() {
        XCTAssertEqual(Format.number(0), "0")
        XCTAssertEqual(Format.number(2.5), "2.5")
        XCTAssertEqual(Format.number(999), "999")
        XCTAssertEqual(Format.number(1000), "1.00K")
        XCTAssertEqual(Format.number(12_345), "12.3K")
        XCTAssertEqual(Format.number(999_999), "1.00M")
        XCTAssertEqual(Format.number(4.56e9), "4.56B")
        XCTAssertEqual(Format.number(1e33), "1.00Dc")
        XCTAssertEqual(Format.number(1e36), "1.00aa")
        XCTAssertEqual(Format.number(1e39), "1.00ab")
        XCTAssertEqual(Format.number(-5), "0")
    }

    func testPercent() {
        XCTAssertEqual(Format.percent(0.05), "+5%")
        XCTAssertEqual(Format.percent(0.07), "+7%")      // 0.07 * 100 = 7.000000000000001
        XCTAssertEqual(Format.percent(29 * 0.02), "+58%") // 57.99999999999999 before rounding
        XCTAssertEqual(Format.percent(0.025), "+2.5%")
        XCTAssertEqual(Format.percent(30), "+3.00K%")
        XCTAssertEqual(Format.number(.infinity), "∞")
    }

    func testDurations() {
        XCTAssertEqual(Format.duration(4.24), "4.2s")
        XCTAssertEqual(Format.duration(41.2), "42s")
        XCTAssertEqual(Format.duration(200), "3m 20s")
        XCTAssertEqual(Format.duration(7500), "2h 5m")
    }
}
