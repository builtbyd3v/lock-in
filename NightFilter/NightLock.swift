import AppIntents

/// A Focus filter. iOS runs it with `locked = true` when the Focus starts, and with the default (false) when it ends.
struct NightLock: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Night lock"
    static let description: IntentDescription? = "Locks your picked apps, with no 15 minute unlock, until this Focus ends."

    @Parameter(title: "Lock my apps", default: false)
    var locked: Bool

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Night lock", subtitle: locked ? "On" : "Off")
    }

    static func suggestedFocusFilters(for context: FocusFilterSuggestionContext) async -> [NightLock] {
        let lock = NightLock()
        lock.locked = true
        return [lock]
    }

    func perform() async throws -> some IntentResult {
        Store.shared.setNight(locked)
        Store.shared.sync()
        return .result()
    }
}
