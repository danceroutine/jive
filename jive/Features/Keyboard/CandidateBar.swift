import UIKit

/// Keeps the first three choices in view and allows horizontal access to ambiguous spellings.
final class CandidateBar: UIScrollView {
    var choose: ((String) -> Void)?
    var save: ((String) -> Void)?
    private var words: [String] = []
    private var literal: String?
    private var cells: [Int: UIView] = [:]
    private var dividers: [Int: UIView] = [:]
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
        let words = message == nil ? words : []
        let literal = message == nil ? literal : nil
        if !cells.isEmpty && words == self.words && literal == self.literal && self.message == message { return }
        self.words = words
        self.literal = literal
        self.message = message
        contentOffset = .zero
        for view in cells.values { view.removeFromSuperview() }
        for view in dividers.values { view.removeFromSuperview() }
        cells = [:]
        dividers = [:]
        if let message {
            let status = UILabel()
            status.text = message
            status.textAlignment = .center
            status.textColor = JivePalette.secondary
            status.adjustsFontSizeToFitWidth = true
            status.minimumScaleFactor = 0.52
            cells[0] = status
            addSubview(status)
            setNeedsLayout()
            return
        }
        updateVisibleChoices()
        setNeedsLayout()
    }

    private var count: Int { message == nil ? max(3, words.count) : 1 }

    // Hundreds of saved variants can share one swipe. Keep one page on either side of the visible choices.
    private func updateVisibleChoices() {
        guard message == nil else { return }
        let first = min(count - 3, max(0, Int(bounds.minX / max(1, bounds.width / 3))))
        let range = max(0, first - 3)..<min(count, first + 7)
        for i in cells.keys where !range.contains(i) {
            cells.removeValue(forKey: i)?.removeFromSuperview()
            dividers.removeValue(forKey: i)?.removeFromSuperview()
        }
        for i in range where cells[i] == nil {
            let cell = makeChoice(at: i)
            cells[i] = cell
            addSubview(cell)
            if i > 0 {
                let line = UIView()
                line.backgroundColor = JivePalette.divider
                line.layer.cornerRadius = 0.5
                dividers[i] = line
                addSubview(line)
            }
        }
    }

    private func makeChoice(at i: Int) -> UIButton {
        let cell = KeyboardButton()
        let word = i < words.count ? words[i] : ""
        let isLiteral = literal == word && !word.isEmpty
        cell.setTitle(isLiteral ? "“" + word + "”" : word, for: .normal)
        cell.setTitleColor(JivePalette.text, for: .normal)
        cell.titleLabel?.font = .systemFont(ofSize: 17)
        cell.titleLabel?.adjustsFontSizeToFitWidth = true
        cell.titleLabel?.minimumScaleFactor = 0.52
        cell.accessibilityTraits.insert(.keyboardKey)
        cell.accessibilityIdentifier = "candidate." + word
        cell.isUserInteractionEnabled = !word.isEmpty
        cell.isAccessibilityElement = !word.isEmpty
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
        return cell
    }

    @objc private func learn(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began, let literal { save?(literal) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateVisibleChoices()
        let width = bounds.width / (message == nil ? 3 : 1)
        let verticalMargin = max(0, (bounds.height - 36) / 2)
        for (index, cell) in cells {
            cell.frame = CGRect(
                x: width * CGFloat(index) + 3, y: verticalMargin, width: width - 6,
                height: bounds.height - 2 * verticalMargin)
        }
        for (index, line) in dividers {
            line.frame = CGRect(x: CGFloat(index) * width - 1, y: bounds.height / 2 - 12, width: 1, height: 24)
        }
        let size = CGSize(width: width * CGFloat(count), height: bounds.height)
        if size != contentSize { contentSize = size }
    }
}
