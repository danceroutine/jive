import SwiftUI

struct KeyboardSettings: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var store: KeyboardSettingsStore
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(KeyboardPreferences.Option.allCases, id: \.self) { option in
                        Toggle(
                            option.title,
                            isOn: Binding(
                                get: { store.preferences[option] },
                                set: { store.set(option, enabled: $0) }
                            )
                        )
                        .tint(Color(uiColor: JivePalette.switchOn))
                    }
                } header: {
                    Text("Typing")
                } footer: {
                    Text(
                        "These settings apply wherever you use Jive. Swipe Assistance helps recognize imprecise gestures on your device."
                    )
                }
                .listRowBackground(Color(uiColor: JivePalette.raised))

                Section {
                    Button("Forget Saved Words", role: .destructive) { confirmingReset = true }
                        .alert("Forget all saved words?", isPresented: $confirmingReset) {
                            Button("Forget All", role: .destructive) { store.forgetWords() }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("Jive will clear saved words the next time the keyboard opens. This can’t be undone.")
                        }
                } footer: {
                    Text("Only words you choose to save are remembered. They stay on this device.")
                }
                .listRowBackground(Color(uiColor: JivePalette.raised))

                Section("Swipe recognition") {
                    Text(KeyboardPreferences.attribution).font(.headline)
                    NavigationLink("Model license") {
                        LicenseView(resource: "FUTO-Model-License", title: "Model license")
                    }
                    NavigationLink("Software notices") {
                        LicenseView(resource: "Runtime-Notices", title: "Software notices")
                    }
                }
                .listRowBackground(Color(uiColor: JivePalette.raised))
            }
            .foregroundStyle(Color(uiColor: JivePalette.text))
            .scrollContentBackground(.hidden)
            .background(Color(uiColor: JivePalette.sheet))
            .navigationTitle("Keyboard settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .tint(Color(uiColor: JivePalette.accent))
        .presentationBackground(Color(uiColor: JivePalette.sheet))
        .alert("Couldn’t save keyboard settings", isPresented: $store.saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Jive couldn’t update the keyboard. Your settings haven’t changed.")
        }
    }

    private struct LicenseView: View {
        let resource: String
        let title: String

        var body: some View {
            ScrollView {
                if let url = Bundle.main.url(forResource: resource, withExtension: "txt"),
                    let text = try? String(contentsOf: url, encoding: .utf8)
                {
                    Text(verbatim: text).font(.footnote).textSelection(.enabled).padding()
                } else {
                    Text("Notice unavailable")
                }
            }
            .background(Color(uiColor: JivePalette.canvas))
            .foregroundStyle(Color(uiColor: JivePalette.text))
            .navigationTitle(title)
        }
    }
}
