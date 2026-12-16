import UIKit

/// Shared by the practice app and keyboard extension. Each view resolves its own
/// colors so a host field can request a different appearance from the device.
enum JivePalette {
    static let background = pair(0xF3F6F2, 0x1F3734)
    static let canvas = pair(0xF3F6F2, 0x1C322F)
    static let sheet = pair(0xFAFCF9, 0x1F3734)
    static let raised = pair(0xE5EDE4, 0x244941)
    static let selected = pair(0xC4D8D0, 0x285B4E)
    static let activeTab = pair(0xE5EDE4, 0x285B4E)
    static let floating = pair(0xFFFFFF, 0x244941)
    static let card = pair(0xFFFFFF, 0x1C322F, lightAlpha: 0.56)

    static let text = pair(0x173A35, 0xF3F6F2)
    static let secondary = pair(0x485D59, 0xD9E1D3)
    static let muted = pair(0x596C67, 0xBFD0C4)
    static let disabled = pair(0x96A69E, 0xF3F6F2, darkAlpha: 0.32)
    static let accent = pair(0x173A35, 0xEADBC5)
    static let onAccent = pair(0xFFFFFF, 0x173A35)
    static let focused = pair(0x285B4E, 0xFFFEFA)
    static let switchOn = pair(0x285B4E, 0x6B887C)
    static let swipe = pair(0x285B4E, 0xEADBC5).withAlphaComponent(0.65)

    static let divider = pair(0x284E43, 0xBCD8CB, lightAlpha: 0.16, darkAlpha: 0.18)
    static let border = pair(0x284E43, 0xF3F6F2, lightAlpha: 0.16, darkAlpha: 0.08)
    static let selectedBorder = pair(0x173A35, 0xEADBC5, darkAlpha: 0.65)
    static let cardBorder = pair(0xFFFFFF, 0xF3F6F2, lightAlpha: 0.9, darkAlpha: 0.08)
    static let controlShadow = rgb(0x173A35, alpha: 0.10)
    static let panelShadow = rgb(0x2E4C3C, alpha: 0.07)
    static let backdrop = rgb(0x102B27, alpha: 0.42)
    static let pressedOpacity: CGFloat = 0.65

    private static func pair(
        _ light: Int, _ dark: Int, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1
    ) -> UIColor {
        let day = rgb(light, alpha: lightAlpha)
        let night = rgb(dark, alpha: darkAlpha)
        return UIColor { $0.userInterfaceStyle == .dark ? night : day }
    }

    static func rgb(_ hex: Int, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

extension UIView {
    /// Layer colors have to be resolved again when the host changes its appearance.
    func installBorder(_ color: UIColor, width: CGFloat = 1) {
        layer.borderWidth = width
        layer.borderColor = color.resolvedColor(with: traitCollection).cgColor
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: UIView, _) in
            view.layer.borderColor = color.resolvedColor(with: view.traitCollection).cgColor
        }
    }
}

/// A plain keyboard button with consistent feedback for text and symbols.
final class KeyboardButton: UIButton {
    override init(frame: CGRect) {
        super.init(frame: frame)
        tintColor = JivePalette.accent
        setTitleColor(JivePalette.accent, for: .normal)
        setTitleColor(JivePalette.disabled, for: .disabled)
        titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? JivePalette.pressedOpacity : 1 }
    }
}
