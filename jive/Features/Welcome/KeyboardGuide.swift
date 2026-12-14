import SwiftUI

struct KeyboardGuide: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Add the keyboard") {
                    Text("1. Open Settings → General → Keyboard → Keyboards.")
                    Text("2. Tap Add New Keyboard… and choose Jive.")
                    Text("3. In a text field, hold the globe and select Jive.")
                    Link("Open Jive settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                }
                Section("Typing") {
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
                        "Hold 123 to adjust corrections, capitalization and haptics. Hold your quoted spelling to remember it."
                    )
                }
                Section("Privacy") {
                    Text(
                        "Jive works on your iPhone. It has no network service, accounts or analytics. Only words you explicitly save are remembered. Hold 123 to remove them."
                    )
                    Text(
                        "The practice field and installed keyboard have separate preferences and saved words. The System tab uses the keyboard you select in iOS."
                    )
                }
                Section("Dumpling Technologies") {
                    NavigationLink("Vocabulary credits") {
                        ScrollView {
                            Text((try? EnglishVocabulary.bundled().credits) ?? "Vocabulary unavailable")
                                .font(.footnote).textSelection(.enabled).padding()
                        }.navigationTitle("Vocabulary credits")
                    }
                }
            }
            .navigationTitle("Keyboard guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
