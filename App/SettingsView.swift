import FamilyControls
import SwiftUI

struct SettingsView: View {
    private let store = Store.shared
    @Environment(\.dismiss) private var dismiss
    @State private var selection = Store.shared.selection
    @State private var picking = false
    @State private var rewardName = Store.shared.rewardName
    @State private var rewardTarget = Store.shared.rewardTarget
    @State private var highRiskEnabled = Store.shared.highRiskEnabled
    @State private var highRiskStart = Store.shared.highRiskStartMinute
    @State private var highRiskEnd = Store.shared.highRiskEndMinute
    @State private var confirmingReset = false
    /// Bumped after the jar changes, so the body reads the store again.
    @State private var revision = 0

    var body: some View {
        let _ = revision
        NavigationStack {
            Form {
                Section {
                    Button("Pick apps and websites") { picking = true }
                } header: { Text("Blocked") } footer: {
                    Text("\(count) picked. You can pick websites you visit in Safari too.")
                }
                Section("Reward Jar") {
                    TextField("Reward name", text: $rewardName)
                    Stepper("Goal: \(rewardTarget) credits", value: $rewardTarget, in: 4...100, step: 2)
                    Text("\(store.jarProgress) / \(rewardTarget) credits · \(store.rewardsClaimed) claimed")
                        .foregroundStyle(.secondary)
                    if store.isRewardReady {
                        Button("Claim reward") { store.claimReward(); jarChanged() }
                    }
                    if store.jarProgress > 0 {
                        Button("Reset jar progress", role: .destructive) { confirmingReset = true }
                            .confirmationDialog("Empty the jar?", isPresented: $confirmingReset, titleVisibility: .visible) {
                                Button("Reset jar progress", role: .destructive) { store.resetJar(); jarChanged() }
                            }
                    }
                }
                Section {
                    Toggle("Hard lock on schedule", isOn: $highRiskEnabled)
                    if highRiskEnabled {
                        DatePicker("Start", selection: time($highRiskStart), displayedComponents: .hourAndMinute)
                        DatePicker("End", selection: time($highRiskEnd), displayedComponents: .hourAndMinute)
                    }
                } header: { Text("High-risk window") } footer: {
                    Text("No unlocks during this window, even if you have unlocks left.")
                }
                Section("Daily unlock ladder") {
                    Text("3 unlocks per day: 10, 15, then 25 push-ups (15 min each).")
                }
                Section("Night lock") {
                    Text("In iOS Settings, open Focus, then Sleep. Tap Add Filter, pick LOCK-IN, and turn on Lock my apps.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .familyActivityPicker(isPresented: $picking, selection: $selection)
        }
        .tint(Color(Palette.red))
        .onChange(of: selection) { store.selection = selection; store.sync() }
        .onChange(of: rewardName) { store.rewardName = rewardName; store.reloadWidgets() }
        .onChange(of: rewardTarget) { store.rewardTarget = rewardTarget; jarChanged() }
        .onChange(of: [highRiskEnabled ? 1 : 0, highRiskStart, highRiskEnd]) {
            store.highRiskEnabled = highRiskEnabled
            store.highRiskStartMinute = highRiskStart
            store.highRiskEndMinute = highRiskEnd
            store.syncHighRiskSchedule()
            store.sync()
        }
    }

    private func jarChanged() {
        store.reloadWidgets()
        revision += 1
    }

    /// Shows minutes after midnight as a time of day.
    private func time(_ minute: Binding<Int>) -> Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minute.wrappedValue / 60, minute: minute.wrappedValue % 60, second: 0, of: .now) ?? .now
        } set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minute.wrappedValue = c.hour! * 60 + c.minute!
        }
    }

    private var count: Int {
        selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count
    }
}
