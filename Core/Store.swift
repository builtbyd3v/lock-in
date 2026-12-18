import Foundation

enum Phase: Equatable { case gate, open, night, highRiskWindow, dailyCapReached }
enum Screen: String, Equatable { case pushups, resist }

/// Everything the app remembers. The app and its extensions share it through one App Group.
struct Store {
    static let appGroupID = "group.com.builtbyd3v.lockin"
    static let shared = Store(defaults: UserDefaults(suiteName: appGroupID)!)

    static let unlockLength: TimeInterval = 15 * 60
    static let repLadder = [10, 15, 25]
    static let dailyUnlockCap = repLadder.count
    static let bankJarReward = 2
    static let defaultHighRiskStartMinute = 23 * 60
    static let defaultHighRiskEndMinute = 8 * 60
    static let defaultPushes = [
        "Do 5 push-ups", "Finish one task", "Drink water", "Read one page", "Go outside",
        "Fix one bug", "Do 10 squats", "Learn one thing", "Text a friend", "Ship one thing",
    ]

    let defaults: UserDefaults

    /// The one rule: night and the high-risk window beat an open session, an open session beats the cap, the cap beats the gate.
    func phase(at now: Date = .now, calendar: Calendar = .current) -> Phase {
        if nightOn { return .night }
        if isInHighRiskWindow(at: now, calendar: calendar) { return .highRiskWindow }
        if let openUntil, openUntil > now { return .open }
        if unlocksUsed(on: now, calendar: calendar) >= Self.dailyUnlockCap { return .dailyCapReached }
        return .gate
    }

    var openUntil: Date? {
        get { defaults.object(forKey: "openUntil") as? Date }
        nonmutating set { defaults.set(newValue, forKey: "openUntil") }
    }

    var nightOn: Bool {
        get { defaults.bool(forKey: "nightOn") }
        nonmutating set { defaults.set(newValue, forKey: "nightOn") }
    }

    /// Night also ends a running session, so the gate is back in the morning.
    func setNight(_ on: Bool) {
        nightOn = on
        if on { openUntil = nil }
    }

    /// iOS can call back slightly early, or late for a session that was already replaced.
    func endSessionIfDue(at now: Date = .now) {
        if let openUntil, openUntil <= now.addingTimeInterval(30) { self.openUntil = nil }
    }

    // MARK: Days

    private func dayKey(_ prefix: String, _ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(prefix)-\(c.year!)-\(c.month!)-\(c.day!)"
    }

    func wins(on date: Date = .now, calendar: Calendar = .current) -> Int {
        defaults.integer(forKey: dayKey("wins", date, calendar))
    }

    func addWin(at date: Date = .now, calendar: Calendar = .current) {
        defaults.set(wins(on: date, calendar: calendar) + 1, forKey: dayKey("wins", date, calendar))
    }

    // MARK: Unlock ladder

    func unlocksUsed(on date: Date = .now, calendar: Calendar = .current) -> Int {
        defaults.integer(forKey: dayKey("unlocks", date, calendar))
    }

    func unlocksRemaining(on date: Date = .now, calendar: Calendar = .current) -> Int {
        max(0, Self.dailyUnlockCap - unlocksUsed(on: date, calendar: calendar))
    }

    func requiredReps(on date: Date = .now, calendar: Calendar = .current) -> Int? {
        let used = unlocksUsed(on: date, calendar: calendar)
        return used < Self.dailyUnlockCap ? Self.repLadder[used] : nil
    }

    func pushText(on date: Date = .now, calendar: Calendar = .current) -> String? {
        requiredReps(on: date, calendar: calendar).map { "Do \($0) push-ups" }
    }

    // MARK: Reward jar and stats

    var rewardName: String {
        get {
            let name = (defaults.string(forKey: "rewardName") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? "My Reward" : name
        }
        nonmutating set { defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "rewardName") }
    }

    var rewardTarget: Int {
        get { defaults.object(forKey: "rewardTarget") == nil ? 20 : max(2, defaults.integer(forKey: "rewardTarget")) }
        nonmutating set { defaults.set(max(2, newValue), forKey: "rewardTarget") }
    }

    var jarProgress: Int {
        get { max(0, defaults.integer(forKey: "jarProgress")) }
        nonmutating set { defaults.set(max(0, newValue), forKey: "jarProgress") }
    }

    var totalPushUps: Int {
        get { defaults.integer(forKey: "totalPushUps") }
        nonmutating set { defaults.set(newValue, forKey: "totalPushUps") }
    }

    var totalBanked: Int {
        get { defaults.integer(forKey: "totalBanked") }
        nonmutating set { defaults.set(newValue, forKey: "totalBanked") }
    }

    var rewardsClaimed: Int {
        get { defaults.integer(forKey: "rewardsClaimed") }
        nonmutating set { defaults.set(newValue, forKey: "rewardsClaimed") }
    }

    var totalHoursSaved: Double { Double(totalBanked) * Self.unlockLength / 3600.0 }
    var isRewardReady: Bool { jarProgress >= rewardTarget }
    var jarFraction: Double { min(1.0, Double(jarProgress) / Double(max(1, rewardTarget))) }

    /// Banking keeps the unlock for later and fills the jar.
    func recordVerifiedBank(reps: Int, at date: Date = .now, calendar: Calendar = .current) {
        guard reps > 0 else { return }
        totalPushUps += reps
        totalBanked += 1
        jarProgress += Self.bankJarReward
        addWin(at: date, calendar: calendar)
    }

    /// Spending uses one unlock of the day and adds nothing to the jar.
    func recordVerifiedSpend(reps: Int, at date: Date = .now, calendar: Calendar = .current) {
        guard reps > 0 else { return }
        totalPushUps += reps
        defaults.set(unlocksUsed(on: date, calendar: calendar) + 1, forKey: dayKey("unlocks", date, calendar))
    }

    @discardableResult
    func claimReward() -> Bool {
        guard isRewardReady else { return false }
        jarProgress -= rewardTarget
        rewardsClaimed += 1
        return true
    }

    func resetJar() { jarProgress = 0 }

    // MARK: High-risk window

    var highRiskEnabled: Bool {
        get { defaults.bool(forKey: "highRiskEnabled") }
        nonmutating set { defaults.set(newValue, forKey: "highRiskEnabled") }
    }

    var highRiskStartMinute: Int {
        get { minute("highRiskStart", Self.defaultHighRiskStartMinute) }
        nonmutating set { defaults.set(Self.wrap(newValue), forKey: "highRiskStart") }
    }

    var highRiskEndMinute: Int {
        get { minute("highRiskEnd", Self.defaultHighRiskEndMinute) }
        nonmutating set { defaults.set(Self.wrap(newValue), forKey: "highRiskEnd") }
    }

    private func minute(_ key: String, _ fallback: Int) -> Int {
        defaults.object(forKey: key) == nil ? fallback : Self.wrap(defaults.integer(forKey: key))
    }

    private static func wrap(_ minute: Int) -> Int { ((minute % 1440) + 1440) % 1440 }

    func isInHighRiskWindow(at date: Date = .now, calendar: Calendar = .current) -> Bool {
        let start = highRiskStartMinute, end = highRiskEndMinute
        guard highRiskEnabled, start != end else { return false }
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let m = c.hour! * 60 + c.minute!
        return start < end ? (m >= start && m < end) : (m >= start || m < end)
    }

    /// "8:00 AM", for the block screen and the app.
    func formattedMinute(_ minute: Int) -> String {
        let m = Self.wrap(minute)
        let hour = m / 60 % 12 == 0 ? 12 : m / 60 % 12
        return String(format: "%d:%02d %@", hour, m % 60, m < 720 ? "AM" : "PM")
    }

    /// The next moment the window opens or closes, for widget timelines.
    func nextHighRiskBoundary(after date: Date = .now, calendar: Calendar = .current) -> Date? {
        guard highRiskEnabled, highRiskStartMinute != highRiskEndMinute else { return nil }
        return [highRiskStartMinute, highRiskEndMinute]
            .compactMap {
                calendar.nextDate(after: date, matching: DateComponents(hour: $0 / 60, minute: $0 % 60, second: 0),
                                  matchingPolicy: .nextTime)
            }
            .min()
    }

    // MARK: Pushes

    var pushes: [String] {
        get { defaults.stringArray(forKey: "pushes") ?? Self.defaultPushes }
        nonmutating set { defaults.set(newValue, forKey: "pushes") }
    }

    /// Picked by the clock, so the block screen and the app agree without writing anything.
    func push(at now: Date = .now) -> String {
        let usable = pushes.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let list = usable.isEmpty ? Self.defaultPushes : usable
        return list[Int(now.timeIntervalSince1970 / 60) % list.count]
    }

    // MARK: Hand-off from the block screen

    var nextScreen: Screen? {
        get { defaults.string(forKey: "nextScreen").flatMap(Screen.init) }
        nonmutating set { defaults.set(newValue?.rawValue, forKey: "nextScreen") }
    }

    func takeNextScreen() -> Screen? {
        defer { nextScreen = nil }
        return nextScreen
    }
}

/// Splits a push into short lines that each fill the screen width.
func bigLines(_ text: String) -> [String] {
    let words = text.uppercased().split { $0 == " " || $0 == "-" }.map(String.init)
    let limit = max(4, words.map(\.count).max() ?? 0)
    return words.reduce(into: []) { lines, word in
        if let last = lines.last, last.count + 1 + word.count <= limit {
            lines[lines.count - 1] = last + " " + word
        } else {
            lines.append(word)
        }
    }
}
