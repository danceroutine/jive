import SwiftUI

struct KeyboardGuide: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                guideSection("Add the keyboard") {
                    Text("1. Open Settings → General → Keyboard → Keyboards.")
                    Text("2. Tap Add New Keyboard… and choose Jive.")
                    Text("3. In a text field, hold the globe and select Jive.")
                    Link("Open Jive settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                }
                guideSection("Typing") {
                    Text(
                        "Slide across letters, then lift for each word. Jive adds spaces between swipes. Loop on one key for a single letter."
                    )
                    Text(
                        "Skip apostrophes and hyphens. Spell digits one at a time by name. Scroll the suggestion bar sideways to find alternate spellings."
                    )
                    Text(
                        "Press Delete once to undo a swipe or a correction. Hold the space bar to move the cursor. Hold a letter for accents. Double-tap Shift for caps lock."
                    )
                    Text(
                        "Tap the gear in Jive to change typing settings. Hold your quoted spelling above the keys to save it."
                    )
                }
                guideSection("Field types") {
                    Text(
                        "Tap the menu above the practice field to try different layouts. In other apps, the field chooses the layout."
                    )
                    Text(
                        "For email and web addresses, Jive keeps swipes together and skips automatic corrections and capitals. Hold the period for domain endings."
                    )
                    Text(
                        "The decimal pad uses your region’s separator. iOS supplies its own keyboard for passwords and phone pads."
                    )
                }
                guideSection("Privacy") {
                    Text(
                        "Jive works on your iPhone. It has no network service, accounts or analytics. Only words you explicitly save are remembered. To clear them, tap the gear in Jive and choose Forget Saved Words."
                    )
                    Text(
                        "The keyboard reads your settings from Jive. Saved words stay private to the keyboard where you saved them."
                    )
                }
                guideSection("Dumpling Technologies") {
                    NavigationLink("Vocabulary credits") {
                        ScrollView {
                            Text((try? EnglishVocabulary.bundled().credits) ?? "Vocabulary unavailable")
                                .font(.footnote).textSelection(.enabled).padding()
                        }
                        .background(Color(uiColor: JivePalette.canvas))
                        .foregroundStyle(Color(uiColor: JivePalette.text))
                        .navigationTitle("Vocabulary credits")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color(uiColor: JivePalette.sheet))
            .toolbarBackground(Color(uiColor: JivePalette.background), for: .navigationBar)
            .navigationTitle("Keyboard guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .tint(Color(uiColor: JivePalette.accent))
        .presentationBackground(Color(uiColor: JivePalette.sheet))
    }

    private func guideSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        Section {
            content()
                .foregroundStyle(Color(uiColor: JivePalette.text))
                .listRowBackground(Color(uiColor: JivePalette.raised))
                .listRowSeparatorTint(Color(uiColor: JivePalette.divider))
        } header: {
            Text(title).foregroundStyle(Color(uiColor: JivePalette.secondary))
        }
    }
}
