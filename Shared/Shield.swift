import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings
#if canImport(WidgetKit)
import WidgetKit
#endif

extension Store {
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
        reloadWidgets()
    }

    func reloadWidgets() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    /// Wakes the monitor when the high-risk window starts and ends.
    /// iOS refuses windows under 15 minutes. Those still hold through `phase(at:)`, at the next wake-up.
    func syncHighRiskSchedule() {
        let center = DeviceActivityCenter()
        let start = highRiskStartMinute, end = highRiskEndMinute
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: start / 60, minute: start % 60),
            intervalEnd: DateComponents(hour: end / 60, minute: end % 60),
            repeats: true
        )
        guard highRiskEnabled, start != end,
              (try? center.startMonitoring(.highRisk, during: schedule)) != nil
        else { return center.stopMonitoring([.highRisk]) }
    }

    /// Only the gate can open. No timer, no unlock: the shields stay up until iOS accepts the timer.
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
        // Written first, because starting the timer wakes the monitor and it reads this.
        openUntil = end
        do { try DeviceActivityCenter().startMonitoring(.session, during: schedule) } catch {
            openUntil = nil
            throw error
        }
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
    static let highRisk = Self("highRisk")
}
