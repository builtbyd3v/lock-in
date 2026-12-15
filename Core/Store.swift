import Foundation

enum Phase { case gate, open, night }
enum Screen: String { case still, win }

/// Everything the app remembers. The app and its extensions share it through one App Group.
struct Store {
    static let unlockLength: TimeInterval = 15 * 60
    static let defaultPushes = [
        "Do 5 push-ups", "Finish one task", "Drink water", "Read one page", "Go outside",
        "Fix one bug", "Do 10 squats", "Learn one thing", "Text a friend", "Ship one thing",
    ]

    let defaults: UserDefaults

    /// The one rule: night beats an open session, an open session beats the gate.
    func phase(at now: Date = .now) -> Phase {
        if nightOn { return .night }
        if let openUntil, openUntil > now { return .open }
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

    // MARK: Wins

    private func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "wins-\(c.year!)-\(c.month!)-\(c.day!)"
    }

    func wins(on date: Date = .now) -> Int { defaults.integer(forKey: dayKey(date)) }
    func addWin(at date: Date = .now) { defaults.set(wins(on: date) + 1, forKey: dayKey(date)) }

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
