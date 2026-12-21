import SwiftUI
import TycoonCore

struct SettingsSheet: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmErase = false

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Version \(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Sound effects", isOn: $store.soundOn)
                    Toggle("Vibration", isOn: $store.hapticsOn)
                    Toggle("Reminders", isOn: $store.remindersOn)
                } footer: {
                    Text("Sounds follow your phone's silent switch and never stop your music. Reminders tell you when your tide surge and daily chest are ready, and when your managers' vaults are full.")
                }
                Section {
                    // Explicit color: the app-wide ink foreground style would otherwise win over the destructive red.
                    Button("Erase all progress", role: .destructive) { confirmErase = true }
                        .foregroundStyle(Theme.coral)
                } footer: {
                    Text(version)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .tint(Theme.aqua)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Erase everything?", isPresented: $confirmErase) {
                Button("Keep playing", role: .cancel) {}
                Button("Erase", role: .destructive) {
                    store.eraseEverything()
                    dismiss()
                }
            } message: {
                Text("This clears your cash, businesses and moonstones. It can't be undone.")
            }
        }
        .presentationDetents([.medium, .large])
    }
}
