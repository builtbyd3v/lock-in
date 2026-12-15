import DeviceActivity

/// iOS runs this when the 15 minutes end, even if the app is closed.
final class Monitor: DeviceActivityMonitor {
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        Store.shared.endSessionIfDue()
        Store.shared.sync()
    }
}
