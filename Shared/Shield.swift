import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

extension Store {
    static let shared = Store(defaults: UserDefaults(suiteName: "group.com.builtbyd3v.lockin")!)

    var selection: FamilyActivitySelection {
        get {
            defaults.data(forKey: "selection")
                .flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? .init()
        }
        nonmutating set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "selection") }
    }

    /// Makes iOS match the rule. Safe to call at any time, so every wake-up calls it.
    func sync() {
        let settings = ManagedSettingsStore()
        let picked = selection
        let blocked = phase() != .open
        settings.shield.applications = blocked && !picked.applicationTokens.isEmpty ? picked.applicationTokens : nil
        settings.shield.applicationCategories = blocked && !picked.categoryTokens.isEmpty ? .specific(picked.categoryTokens) : nil
        settings.shield.webDomains = blocked && !picked.webDomainTokens.isEmpty ? picked.webDomainTokens : nil
    }

    /// Sets the timer before opening anything: no timer, no unlock.
    func unlock(now: Date = .now) throws {
        guard phase(at: now) == .gate else { return }
        let end = now.addingTimeInterval(Self.unlockLength)
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        // iOS rejects windows under 15 minutes, so this one starts a minute in the past.
        let schedule = DeviceActivitySchedule(
            intervalStart: Calendar.current.dateComponents(parts, from: now.addingTimeInterval(-60)),
            intervalEnd: Calendar.current.dateComponents(parts, from: end),
            repeats: false
        )
        try DeviceActivityCenter().startMonitoring(.session, during: schedule)
        openUntil = end
        sync()
    }

    func lockNow() {
        openUntil = nil
        DeviceActivityCenter().stopMonitoring([.session])
        sync()
    }
}

extension DeviceActivityName {
    static let session = Self("session")
}
