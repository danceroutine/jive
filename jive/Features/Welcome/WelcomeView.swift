import SwiftUI

struct WelcomeView: View {
    @State private var useSystem = false
    @State private var help = false
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Keyboard", selection: $useSystem) {
                    Text("Jive").tag(false)
                    Text("System").tag(true)
                }
                .pickerStyle(.segmented)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Label("Try typing here", systemImage: "keyboard")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        if editing { Button("Done") { editing = false } }
                    }
                    .foregroundStyle(.secondary)
                    PracticeField(useSystem: $useSystem)
                        .focused($editing)
                        .frame(minHeight: 72)
                }
                .padding(16)
                .background(.background, in: RoundedRectangle(cornerRadius: 22))
                if !editing {
                    Button {
                        help = true
                    } label: {
                        Label("Enable Jive in Settings", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    Text("English · Works offline · No Full Access required")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding()
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Jive")
            .toolbar {
                Button("Keyboard guide", systemImage: "questionmark.circle") { help = true }
            }
            .sheet(isPresented: $help) { KeyboardGuide() }
        }
    }
}
