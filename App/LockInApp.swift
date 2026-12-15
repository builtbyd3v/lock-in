import FamilyControls
import SwiftUI

@main
struct LockInApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

struct RootView: View {
    private let store = Store.shared
    @ObservedObject private var auth = AuthorizationCenter.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var screen: Screen?
    @State private var settingsOpen = false
    @State private var problem: String?
    /// Bumped after every change to the store, so the body reads it again.
    @State private var revision = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { clock in
            let _ = revision
            page(at: clock.date)
        }
        .statusBarHidden(false)
        .sheet(isPresented: $settingsOpen, onDismiss: refresh) { SettingsView() }
        .alert("That didn’t work", isPresented: .constant(problem != nil)) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            if let next = store.takeNextScreen() { screen = next }
            store.endSessionIfDue()
            refresh()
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
            case .open:
                Page(id: "open", back: Palette.bone, lines: ["OPEN", countdown(at: now)],
                     note: "Go back with the link at the top left. The gate returns at zero.") {
                    Button("Done early") { store.lockNow(); win() }
                        .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
                }
            case .gate:
                gate(at: now)
            }
        }
    }

    @ViewBuilder private func gate(at now: Date) -> some View {
        switch screen {
        case .win:
            Page(id: "win\(store.wins())", back: Palette.lime, lines: ["WIN", "NO. \(store.wins())"], motion: .hop,
                 note: "Nice. Now put the phone down.") {
                Button("Close") { screen = nil }
                    .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
            }
        case .still:
            Page(id: "still", back: Palette.red, lines: ["STILL", "WANT", "IT?"], motion: .lean,
                 note: "Try two minutes of work.") {
                Button("Fine, I’ll do it", action: win)
                    .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
                Button("Unlock 15 min", action: unlock)
                    .buttonStyle(PillStyle(fill: nil, text: Color(Palette.ink)))
            }
        case nil:
            HomePage(push: store.push(), wins: store.wins(), settings: { settingsOpen = true }, done: win) { screen = .still }
        }
    }

    private func countdown(at now: Date) -> String {
        let left = max(0, Int((store.openUntil ?? now).timeIntervalSince(now).rounded(.up)))
        return String(format: "%d:%02d", left / 60, left % 60)
    }

    private func refresh() {
        store.sync()
        revision += 1
    }

    private func win() {
        store.addWin()
        screen = .win
        refresh()
    }

    private func unlock() {
        do {
            try store.unlock()
            screen = nil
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

/// Holds one push still while it is on screen, instead of swapping it every minute.
private struct HomePage: View {
    @State var push: String
    let wins: Int
    let settings: () -> Void
    let done: () -> Void
    let wantIt: () -> Void

    var body: some View {
        Page(id: "home", back: Palette.red, lines: bigLines(push), motion: isExercise ? .reps(5) : .hop,
             note: wins == 0 ? "No wins yet today." : "\(wins) \(wins == 1 ? "win" : "wins") today.") {
            Button("I’ll do it", action: done)
                .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
            Button("I still want it", action: wantIt)
                .buttonStyle(PillStyle(fill: nil, text: Color(Palette.ink)))
        }
        .overlay(alignment: .topTrailing) {
            Button("Settings", systemImage: "gearshape.fill", action: settings)
                .labelStyle(.iconOnly)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color(Palette.ink))
                .frame(width: 60, height: 44)
        }
    }

    private var isExercise: Bool {
        ["push-up", "squat"].contains { push.localizedCaseInsensitiveContains($0) }
    }
}

struct Page<Actions: View>: View {
    let id: String
    let back: UIColor
    var ink: UIColor = Palette.ink
    let lines: [String]
    var motion: Motion = .still
    let note: String
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            BigType(lines: lines, motion: motion).id(id)
            Text(note).font(.system(size: 19, weight: .medium))
            VStack(spacing: 6) { actions }
        }
        .foregroundStyle(Color(ink))
        .padding(.horizontal, 24)
        .padding(.top, 48)
        .padding(.bottom, 8)
        .background { Flood(color: Color(back)) }
    }
}
