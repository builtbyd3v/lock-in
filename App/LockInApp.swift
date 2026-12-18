import FamilyControls
import SwiftUI

@main
struct LockInApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

/// Where you are inside the gate. Every other phase has one fixed page.
private enum FlowState {
    case home, pushups(target: Int), flip(reps: Int), banked(reps: Int), resist
}

struct RootView: View {
    private let store = Store.shared
    @ObservedObject private var auth = AuthorizationCenter.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var flow = FlowState.home
    @State private var settingsOpen = false
    @State private var problem: String?
    /// Bumped after every change to the store, so the body reads it again.
    @State private var revision = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { clock in
            let _ = revision
            page(at: clock.date)
                .onChange(of: store.phase(at: clock.date)) { _, phase in
                    if phase != .gate { flow = .home }
                    refresh()
                }
        }
        .statusBarHidden(false)
        .sheet(isPresented: $settingsOpen, onDismiss: refreshAll) { SettingsView() }
        .alert("That didn’t work", isPresented: .constant(problem != nil)) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            store.endSessionIfDue()
            if let next = store.takeNextScreen(), store.phase() == .gate {
                settingsOpen = false
                flow = next == .pushups ? .pushups(target: reps) : .resist
            }
            refreshAll()
        }
    }

    @ViewBuilder private func page(at now: Date) -> some View {
        if !auth.authorizationStatus.allowsBlocking {
            Page(id: "setup", back: Palette.red, lines: ["LOCK", "IN"], motion: .hop,
                 note: "LOCK-IN needs Screen Time access to block apps.") {
                Button("Allow Screen Time") { Task { await authorize() } }
                    .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
            }
        } else if store.selection.isEmpty {
            Page(id: "pick", back: Palette.red, lines: ["PICK", "YOUR", "APPS"], motion: .hop,
                 note: "Choose the apps that eat your time.") {
                Button("Pick apps") { settingsOpen = true }
                    .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
            }
        } else {
            switch store.phase(at: now) {
            case .night:
                Page(id: "night", back: Palette.night, ink: Palette.ash, lines: ["GOOD", "NIGHT"], motion: .sleep,
                     note: "Locked until you turn Sleep off.") { EmptyView() }
            case .highRiskWindow:
                Page(id: "highRisk", back: Palette.night, ink: Palette.ash, lines: ["HARD", "LOCK"],
                     note: "High-risk window until \(store.formattedMinute(store.highRiskEndMinute)). No unlocks.") { EmptyView() }
                    .settingsGear(Palette.ash) { settingsOpen = true }
            case .dailyCapReached:
                Page(id: "cap", back: Palette.night, ink: Palette.ash, lines: ["DONE", "TODAY"],
                     note: "\(Store.dailyUnlockCap) of \(Store.dailyUnlockCap) unlocks used. Resets at midnight.") {
                    StatsCard(store: store, fill: Color(Palette.bone).opacity(0.1), claim: claim)
                }
                .settingsGear(Palette.ash) { settingsOpen = true }
            case .open:
                Page(id: "open", back: Palette.bone, lines: ["OPEN", countdown(at: now)],
                     note: "Go back with the link at the top left. Re-locks at zero.") {
                    Button("Lock now") { store.lockNow(); refresh() }
                        .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
                }
            case .gate:
                gate
            }
        }
    }

    @ViewBuilder private var gate: some View {
        switch flow {
        case .home:
            Page(id: "home", back: Palette.red, lines: bigLines("DO \(reps) PUSH-UPS"), motion: .reps(3)) {
                StatsCard(store: store, fill: Color(Palette.ink).opacity(0.88), claim: claim)
                    .padding(.bottom, 8)
                Button("Do \(reps) push-ups") { flow = .pushups(target: reps) }
                    .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
            }
            .settingsGear(Palette.ink) { settingsOpen = true }
        case .pushups(let target):
            PushUpGateView(target: target, onCancel: { flow = .home }, onComplete: { flow = .flip(reps: $0) })
        case .flip(let reps):
            Page(id: "flip", back: Palette.lime, lines: ["\(reps) DONE", "STILL", "WANT IT?"], motion: .hop,
                 note: "Heart rate is up. Bank it for +\(Store.bankJarReward) to \(store.rewardName), or spend 1 of \(store.unlocksRemaining()) unlocks today.") {
                Button("Bank it (+\(Store.bankJarReward) Jar)") { bank(reps: reps) }
                    .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
                Button("Spend 15 min (0 Jar)") { unlockAfterPushUps(reps: reps) }
                    .buttonStyle(PillStyle(fill: nil, text: Color(Palette.ink)))
            }
        case .banked:
            Page(id: "banked", back: Palette.lime, lines: ["BANKED", "+\(Store.bankJarReward) JAR"], motion: .hop,
                 note: "\(store.jarProgress)/\(store.rewardTarget) toward \(store.rewardName). Put the phone down.") {
                Button("Done") { flow = .home }
                    .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
            }
        case .resist:
            Page(id: "resist", back: Palette.bone, lines: ["NICE", "SKIP"], motion: .hop,
                 note: "Want +\(Store.bankJarReward) to \(store.rewardName)? Earn it with \(reps) push-ups.") {
                Button("Done") { flow = .home }
                    .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
            }
        }
    }

    private var reps: Int { store.requiredReps() ?? 10 }

    private func countdown(at now: Date) -> String {
        let left = max(0, Int((store.openUntil ?? now).timeIntervalSince(now).rounded(.up)))
        return String(format: "%d:%02d", left / 60, left % 60)
    }

    private func refresh() {
        store.sync()
        revision += 1
    }

    private func refreshAll() {
        store.syncHighRiskSchedule()
        refresh()
    }

    private func claim() {
        store.claimReward()
        refresh()
    }

    private func bank(reps: Int) {
        store.recordVerifiedBank(reps: reps)
        flow = .banked(reps: reps)
        refresh()
    }

    /// Opens first and charges second, so a failed timer never costs an unlock.
    private func unlockAfterPushUps(reps: Int) {
        do {
            try store.unlock()
            // `unlock` does nothing when a lock began since the page was drawn, so look before charging.
            if store.phase() == .open {
                store.recordVerifiedSpend(reps: reps)
                flow = .home
            }
        } catch {
            problem = "iOS did not start the 15 minute timer, so nothing was unlocked. \(error.localizedDescription)"
        }
        refresh()
    }

    private func authorize() async {
        do { try await AuthorizationCenter.shared.requestAuthorization(for: .individual) } catch {
            problem = error.localizedDescription
        }
        refresh()
    }
}

extension AuthorizationStatus {
    var allowsBlocking: Bool { self != .notDetermined && self != .denied }
}

extension FamilyActivitySelection {
    var isEmpty: Bool { applicationTokens.isEmpty && categoryTokens.isEmpty && webDomainTokens.isEmpty }
}

private extension View {
    func settingsGear(_ ink: UIColor, action: @escaping () -> Void) -> some View {
        overlay(alignment: .topTrailing) {
            Button("Settings", systemImage: "gearshape.fill", action: action)
                .labelStyle(.iconOnly)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color(ink))
                .frame(width: 60, height: 44)
        }
    }
}

/// The reward jar and three real numbers.
private struct StatsCard: View {
    let store: Store
    let fill: Color
    let claim: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(store.rewardName).lineLimit(1)
                    Spacer()
                    Text("\(store.jarProgress)/\(store.rewardTarget)").monospacedDigit()
                }
                .font(.system(size: 17, weight: .semibold))
                JarBar(fraction: store.jarFraction)
            }
            if store.isRewardReady {
                Button("Claim \(store.rewardName)!", action: claim)
                    .buttonStyle(PillStyle(fill: Color(Palette.lime), text: Color(Palette.ink)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            HStack(alignment: .top) {
                stat("\(store.unlocksRemaining())/\(Store.dailyUnlockCap)", "Unlocks")
                stat("\(store.totalPushUps)", "Push-ups")
                stat(saved, "Saved")
            }
        }
        .foregroundStyle(Color(Palette.bone))
        .padding(18)
        .background(fill, in: .rect(cornerRadius: 24))
        .sensoryFeedback(.success, trigger: store.rewardsClaimed)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Font(BigLayout.font(30))).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.system(size: 13, weight: .medium)).opacity(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var saved: String {
        let hours = store.totalHoursSaved
        return hours < 1 ? "\(Int(hours * 60))m" : String(format: "%.1fh", hours)
    }
}

struct Page<Actions: View>: View {
    let id: String
    let back: UIColor
    var ink: UIColor = Palette.ink
    let lines: [String]
    var motion: Motion = .still
    var note: String?
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            BigType(lines: lines, motion: motion).id(id)
            if let note { Text(note).font(.system(size: 19, weight: .medium)) }
            VStack(spacing: 6) { actions }
        }
        .foregroundStyle(Color(ink))
        .padding(.horizontal, 24)
        .padding(.top, 48)
        .padding(.bottom, 8)
        .background { Flood(color: Color(back)) }
    }
}
