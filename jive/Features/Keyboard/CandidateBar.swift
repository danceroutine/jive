import UIKit

/// Keeps the first three choices in view and allows horizontal access to ambiguous spellings.
final class CandidateBar: UIScrollView {
    var choose: ((String) -> Void)?
    var save: ((String) -> Void)?
    private var words: [String] = []
    private var literal: String?
    private var cells: [UIButton] = []
    private var dividers: [UIView] = []
    private var message: String?

    init() {
        super.init(frame: .zero)
        showsHorizontalScrollIndicator = false
        delaysContentTouches = false
        contentInsetAdjustmentBehavior = .never
        set(words: [], literal: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    func set(words: [String], literal: String?, message: String? = nil) {
        if !cells.isEmpty && words == self.words && literal == self.literal && self.message == message { return }
        self.words = words
        self.literal = literal
        self.message = message
        contentOffset = .zero
        for view in cells { view.removeFromSuperview() }
        for view in dividers { view.removeFromSuperview() }
        cells = []
        dividers = []
        let count = message == nil ? max(3, words.count) : 1
        for i in 0..<count {
            let cell = KeyboardButton()
            let word = i < words.count ? words[i] : ""
            let isLiteral = literal == word && !word.isEmpty
            cell.setTitle(message ?? (isLiteral ? "“" + word + "”" : word), for: .normal)
            cell.setTitleColor(message == nil ? JivePalette.text : JivePalette.secondary, for: .normal)
            cell.titleLabel?.font = .systemFont(ofSize: 17)
            cell.titleLabel?.adjustsFontSizeToFitWidth = true
            cell.titleLabel?.minimumScaleFactor = 0.52
            cell.accessibilityTraits.insert(.keyboardKey)
            cell.accessibilityIdentifier = "candidate." + word
            cell.isUserInteractionEnabled = !word.isEmpty
            cell.isAccessibilityElement = !word.isEmpty || message != nil
            cell.layer.cornerRadius = 18
            if i == 1 && literal != nil && !word.isEmpty {
                cell.backgroundColor = JivePalette.selected
                cell.setTitleColor(JivePalette.accent, for: .normal)
                cell.installBorder(JivePalette.selectedBorder)
            }
            cell.addAction(UIAction { [weak self] _ in self?.choose?(word) }, for: .touchUpInside)
            if isLiteral {
                cell.accessibilityHint = "Hold to remember this spelling"
                cell.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(learn)))
            }
            cells.append(cell)
            addSubview(cell)
            if i > 0 {
                let line = UIView()
                line.backgroundColor = JivePalette.divider
                line.layer.cornerRadius = 0.5
                dividers.append(line)
                addSubview(line)
            }
        }
        setNeedsLayout()
    }

    @objc private func learn(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began, let literal { save?(literal) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width / (message == nil ? 3 : 1)
        let verticalMargin = max(0, (bounds.height - 36) / 2)
        for (index, cell) in cells.enumerated() {
            cell.frame = CGRect(
                x: width * CGFloat(index) + 3, y: verticalMargin, width: width - 6,
                height: bounds.height - 2 * verticalMargin)
        }
        for (index, line) in dividers.enumerated() {
            line.frame = CGRect(x: CGFloat(index + 1) * width - 1, y: bounds.height / 2 - 12, width: 1, height: 24)
        }
        let size = CGSize(width: width * CGFloat(cells.count), height: bounds.height)
        if size != contentSize { contentSize = size }
    }
}
