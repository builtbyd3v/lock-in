import FamilyControls
import SwiftUI

struct SettingsView: View {
    private let store = Store.shared
    @Environment(\.dismiss) private var dismiss
    @State private var selection = Store.shared.selection
    @State private var pushes = Store.shared.pushes.map(Row.init)
    @State private var picking = false

    private struct Row: Identifiable {
        let id = UUID()
        var text: String
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button("Pick apps and websites") { picking = true }
                } header: { Text("Blocked") } footer: {
                    Text("\(count) picked. You can pick websites you visit in Safari too.")
                }
                Section {
                    ForEach($pushes) { $row in TextField("Do something better", text: $row.text) }
                        .onDelete { pushes.remove(atOffsets: $0) }
                    Button("Add a line") { pushes.append(Row(text: "")) }
                } header: { Text("What the gate tells you") } footer: {
                    Text("Keep them under four words so they stay big.")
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
        .onDisappear { store.pushes = pushes.map(\.text).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }
    }

    private var count: Int {
        selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count
    }
}
