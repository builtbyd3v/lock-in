import DeviceActivity

/// iOS runs this when the 15 minutes end or the high-risk window starts and ends, even if the app is closed.
final class Monitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        // iOS can call slightly early, so end the session here instead of trusting the clock.
        if activity == .highRisk { Store.shared.openUntil = nil }
        refresh()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        refresh()
    }

    private func refresh() {
        Store.shared.endSessionIfDue()
        Store.shared.sync()
    }
}
