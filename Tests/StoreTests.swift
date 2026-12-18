import Foundation
import Testing
@testable import LockInCore

struct StoreTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let store: Store

    init() {
        store = Store(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    }

    @Test func startsGated() {
        #expect(store.phase(at: now) == .gate)
    }

    @Test func unlockLastsExactlyFifteenMinutes() {
        store.openUntil = now.addingTimeInterval(Store.unlockLength)
        #expect(store.phase(at: now.addingTimeInterval(899)) == .open)
        #expect(store.phase(at: now.addingTimeInterval(900)) == .gate)
    }

    @Test func nightBeatsAnOpenSession() {
        store.openUntil = now.addingTimeInterval(600)
        store.nightOn = true
        #expect(store.phase(at: now) == .night)
    }

    @Test func turningNightOnEndsTheSession() {
        store.openUntil = now.addingTimeInterval(600)
        store.setNight(true)
        store.setNight(false)
        #expect(store.phase(at: now) == .gate)
    }

    @Test func timerEndingAMomentEarlyStillCloses() {
        store.openUntil = now.addingTimeInterval(2)
        store.endSessionIfDue(at: now)
        #expect(store.phase(at: now) == .gate)
    }

    @Test func aStaleTimerDoesNotCloseANewSession() {
        store.openUntil = now.addingTimeInterval(900)
        store.endSessionIfDue(at: now)
        #expect(store.phase(at: now) == .open)
    }

    @Test func winsCountPerDay() {
        store.addWin(at: now)
        store.addWin(at: now)
        #expect(store.wins(on: now) == 2)
        #expect(store.wins(on: now.addingTimeInterval(86_400)) == 0)
    }

    @Test func nextScreenIsReadOnce() {
        store.nextScreen = .resist
        #expect(store.takeNextScreen() == .resist)
        #expect(store.takeNextScreen() == nil)
    }

    @Test func emptyPushListFallsBackToDefaults() {
        store.pushes = ["  ", ""]
        #expect(Store.defaultPushes.contains(store.push(at: now)))
    }

    @Test func pushChangesWithTime() {
        store.pushes = ["a", "b"]
        #expect(store.push(at: now) != store.push(at: now.addingTimeInterval(60)))
    }

    // MARK: Ladder and phases

    var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    func at(_ hour: Int, _ minute: Int = 0, day: Int = 10) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 3, day: day, hour: hour, minute: minute))!
    }

    @Test func ladderGoesTenFifteenTwentyFive() {
        let t = at(12)
        var seen: [Int?] = []
        for _ in 0..<4 {
            seen.append(store.requiredReps(on: t, calendar: cal))
            store.recordVerifiedSpend(reps: 10, at: t, calendar: cal)
        }
        #expect(seen == [10, 15, 25, nil])
        #expect(store.unlocksRemaining(on: t, calendar: cal) == 0)
        #expect(store.pushText(on: t, calendar: cal) == nil)
    }

    @Test func ladderResetsNextDay() {
        store.recordVerifiedSpend(reps: 10, at: at(12), calendar: cal)
        #expect(store.requiredReps(on: at(12, day: 11), calendar: cal) == 10)
        #expect(store.pushText(on: at(12, day: 11), calendar: cal) == "Do 10 push-ups")
    }

    @Test func thirdUnlockStaysOpenThenCaps() {
        let t = at(12)
        for _ in 0..<3 { store.recordVerifiedSpend(reps: 10, at: t, calendar: cal) }
        store.openUntil = t.addingTimeInterval(Store.unlockLength)
        #expect(store.phase(at: t.addingTimeInterval(899), calendar: cal) == .open)
        #expect(store.phase(at: t.addingTimeInterval(900), calendar: cal) == .dailyCapReached)
    }

    @Test func highRiskBeatsAnOpenSessionAndNightBeatsHighRisk() {
        store.highRiskEnabled = true
        store.openUntil = at(23, 30).addingTimeInterval(600)
        #expect(store.phase(at: at(23, 30), calendar: cal) == .highRiskWindow)
        store.nightOn = true
        #expect(store.phase(at: at(23, 30), calendar: cal) == .night)
    }

    @Test func capBeatsGateButNotHighRisk() {
        for _ in 0..<3 { store.recordVerifiedSpend(reps: 10, at: at(12), calendar: cal) }
        #expect(store.phase(at: at(12), calendar: cal) == .dailyCapReached)
        store.highRiskEnabled = true
        #expect(store.phase(at: at(23, 5), calendar: cal) == .highRiskWindow)
    }

    // MARK: Reward jar

    @Test func bankingFillsJarWithoutUsingAnUnlock() {
        store.recordVerifiedBank(reps: 10, at: at(12), calendar: cal)
        #expect(store.jarProgress == 2)
        #expect(store.totalBanked == 1)
        #expect(store.totalPushUps == 10)
        #expect(store.unlocksUsed(on: at(12), calendar: cal) == 0)
        #expect(store.wins(on: at(12), calendar: cal) == 1)
        #expect(store.totalHoursSaved == 0.25)
    }

    @Test func spendingUsesAnUnlockAndLeavesJarAlone() {
        store.recordVerifiedSpend(reps: 10, at: at(12), calendar: cal)
        #expect(store.jarProgress == 0)
        #expect(store.totalBanked == 0)
        #expect(store.totalPushUps == 10)
        #expect(store.unlocksUsed(on: at(12), calendar: cal) == 1)
        #expect(store.wins(on: at(12), calendar: cal) == 0)
    }

    @Test func zeroRepsAreIgnored() {
        store.recordVerifiedBank(reps: 0)
        store.recordVerifiedSpend(reps: -3)
        #expect(store.totalPushUps == 0 && store.jarProgress == 0 && store.totalBanked == 0)
    }

    @Test func claimKeepsOverflow() {
        store.rewardTarget = 4
        for _ in 0..<3 { store.recordVerifiedBank(reps: 10) }
        #expect(store.isRewardReady)
        #expect(store.claimReward())
        #expect(store.jarProgress == 2)
        #expect(store.rewardsClaimed == 1)
        #expect(!store.claimReward())
        #expect(store.jarFraction == 0.5)
    }

    @Test func rewardSettingsAreClamped() {
        #expect(store.rewardName == "My Reward")
        #expect(store.rewardTarget == 20)
        store.rewardName = "  Pizza  "
        store.rewardTarget = 0
        #expect(store.rewardName == "Pizza")
        #expect(store.rewardTarget == 2)
        store.rewardName = "   "
        #expect(store.rewardName == "My Reward")
        store.jarProgress = 5
        store.resetJar()
        #expect(store.jarProgress == 0)
    }

    // MARK: High-risk window

    @Test func disabledOrEmptyWindowIsNeverActive() {
        #expect(!store.isInHighRiskWindow(at: at(23, 30), calendar: cal))
        store.highRiskEnabled = true
        store.highRiskStartMinute = 600
        store.highRiskEndMinute = 600
        #expect(!store.isInHighRiskWindow(at: at(10), calendar: cal))
        #expect(store.nextHighRiskBoundary(after: at(9), calendar: cal) == nil)
    }

    @Test func overnightWindowWraps() {
        store.highRiskEnabled = true
        #expect(store.isInHighRiskWindow(at: at(23), calendar: cal))
        #expect(store.isInHighRiskWindow(at: at(3), calendar: cal))
        #expect(store.isInHighRiskWindow(at: at(7, 59), calendar: cal))
        #expect(!store.isInHighRiskWindow(at: at(8), calendar: cal))
        #expect(!store.isInHighRiskWindow(at: at(22, 59), calendar: cal))
    }

    @Test func sameDayWindow() {
        store.highRiskEnabled = true
        store.highRiskStartMinute = 9 * 60
        store.highRiskEndMinute = 17 * 60
        #expect(store.isInHighRiskWindow(at: at(9), calendar: cal))
        #expect(store.isInHighRiskWindow(at: at(16, 59), calendar: cal))
        #expect(!store.isInHighRiskWindow(at: at(17), calendar: cal))
        #expect(!store.isInHighRiskWindow(at: at(8, 59), calendar: cal))
    }

    @Test func nextBoundaryIsStartOrEnd() {
        store.highRiskEnabled = true
        #expect(store.nextHighRiskBoundary(after: at(12), calendar: cal) == at(23))
        #expect(store.nextHighRiskBoundary(after: at(23, 30), calendar: cal) == at(8, day: 11))
        #expect(store.nextHighRiskBoundary(after: at(2), calendar: cal) == at(8))
    }

    @Test func formatsMinutes() {
        #expect(store.formattedMinute(8 * 60) == "8:00 AM")
        #expect(store.formattedMinute(23 * 60) == "11:00 PM")
        #expect(store.formattedMinute(0) == "12:00 AM")
        #expect(store.formattedMinute(12 * 60 + 5) == "12:05 PM")
    }

    @Test(arguments: [
        ("Do 5 push-ups", ["DO 5", "PUSH", "UPS"]),
        ("Read one page", ["READ", "ONE", "PAGE"]),
        ("Finish one task", ["FINISH", "ONE", "TASK"]),
        ("Go outside", ["GO", "OUTSIDE"]),
        ("", []),
    ])
    func splitsIntoBigLines(text: String, lines: [String]) {
        #expect(bigLines(text) == lines)
    }
}
