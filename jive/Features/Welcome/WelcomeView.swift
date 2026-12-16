import SwiftUI

struct WelcomeView: View {
    @State private var useSystem = false
    @State private var fieldType: UIKeyboardType = .default
    @State private var settings = false
    @State private var settingsStore = KeyboardSettingsStore()
    @State private var help = false
    @FocusState private var editing: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.verticalSizeClass) private var verticalSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if verticalSize != .compact || !editing {
                HStack {
                    Text("Jive").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Spacer()
                    toolbarButton("Keyboard settings", icon: "gearshape") {
                        editing = false
                        settings = true
                    }
                    toolbarButton("Keyboard guide", icon: "questionmark.circle") { help = true }
                }
            }
            HStack(spacing: 2) {
                tab("Jive", system: false)
                tab("System", system: true)
            }
            .padding(3)
            .background(Color(uiColor: JivePalette.card), in: Capsule())
            .overlay(Capsule().strokeBorder(Color(uiColor: JivePalette.cardBorder)))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Keyboard")

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    fieldMenu
                    Spacer()
                    if editing {
                        Button("Done") { editing = false }
                            .foregroundStyle(Color(uiColor: JivePalette.accent))
                    }
                }
                PracticeField(useSystem: $useSystem, type: fieldType, preferences: settingsStore.preferences)
                    .focused($editing)
                    .frame(minHeight: 72)
            }
            .padding(16)
            .background(Color(uiColor: JivePalette.card), in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color(uiColor: JivePalette.cardBorder)))
            .shadow(color: Color(uiColor: JivePalette.panelShadow), radius: 16, y: 5)

            if !editing {
                Button {
                    help = true
                } label: {
                    Label("Enable Jive in Settings", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(EnableButtonStyle())
                Text("English · Works offline · No Full Access required")
                    .font(.footnote)
                    .foregroundStyle(Color(uiColor: JivePalette.muted))
                    .frame(maxWidth: .infinity)
            }
        }
        .padding()
        .foregroundStyle(Color(uiColor: JivePalette.text))
        .tint(Color(uiColor: JivePalette.accent))
        .background {
            ZStack {
                Color(uiColor: JivePalette.background)
                if scheme == .light {
                    LinearGradient(
                        colors: [
                            Color(uiColor: JivePalette.rgb(0xFFFEFA)),
                            Color(uiColor: JivePalette.rgb(0xBCD8CB, alpha: 0.69)),
                            Color(uiColor: JivePalette.rgb(0xEADBC5, alpha: 0.40)),
                        ], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $help) { KeyboardGuide() }
        .sheet(isPresented: $settings) { KeyboardSettings(store: settingsStore) }
    }

    private func toolbarButton(_ label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title2)
                .frame(width: 44, height: 44)
                .background(Color(uiColor: JivePalette.floating), in: Circle())
                .shadow(color: Color(uiColor: JivePalette.controlShadow), radius: 5, y: 2)
        }
        .accessibilityLabel(label)
    }

    private static let fields: [(type: UIKeyboardType, name: String)] = [
        (.default, "Text"), (.numberPad, "Number pad"), (.decimalPad, "Decimal pad"),
        (.numbersAndPunctuation, "Numbers and punctuation"), (.emailAddress, "Email address"),
        (.URL, "URL"), (.webSearch, "Web search"), (.twitter, "Social"),
        (.asciiCapable, "ASCII"), (.asciiCapableNumberPad, "ASCII number pad"),
    ]

    private var fieldMenu: some View {
        let title = Self.fields.first { $0.type == fieldType }?.name ?? "Text"
        return Menu {
            Picker("Field type", selection: $fieldType) {
                ForEach(Self.fields, id: \.type) { item in
                    Text(item.name).tag(item.type)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Label(title, systemImage: "keyboard")
                Image(systemName: "chevron.down").font(.caption.bold())
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color(uiColor: JivePalette.secondary))
            .frame(minHeight: 32)
        }
        .accessibilityLabel("Field type")
        .accessibilityValue(title)
    }

    private func tab(_ title: String, system: Bool) -> some View {
        let active = useSystem == system
        return Button {
            useSystem = system
        } label: {
            Text(title)
                .font(.subheadline.weight(active ? .semibold : .medium))
                .foregroundStyle(Color(uiColor: active ? JivePalette.accent : JivePalette.secondary))
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(Color(uiColor: active ? JivePalette.activeTab : .clear), in: Capsule())
                .overlay(Capsule().strokeBorder(Color(uiColor: active ? JivePalette.selectedBorder : .clear)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

private struct EnableButtonStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.vertical, 16)
            .foregroundStyle(Color(uiColor: JivePalette.onAccent))
            .background(Color(uiColor: hovering || focused ? JivePalette.focused : JivePalette.accent), in: Capsule())
            .shadow(color: Color(uiColor: JivePalette.controlShadow), radius: 6, y: 3)
            .opacity(configuration.isPressed ? JivePalette.pressedOpacity : 1)
            .onHover { hovering = $0 }
    }
}
