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
        store.nextScreen = .win
        #expect(store.takeNextScreen() == .win)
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
