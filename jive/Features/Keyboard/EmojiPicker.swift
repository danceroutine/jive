import UIKit

/// Search locally by Unicode short name. The keyboard draws each grapheme with the system font.
final class EmojiPicker: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    private struct Emoji {
        let glyph: String
        let name: String
    }
    private static let all: [Emoji] = {
        guard let url = Bundle.main.url(forResource: "Emoji", withExtension: "tsv"),
            let text = try? String(contentsOf: url, encoding: .utf8)
        else { return [] }
        return text.split(separator: "\n").compactMap {
            let parts = $0.split(separator: "\t")
            guard parts.count == 2 else { return nil }
            return Emoji(glyph: String(parts[0]), name: String(parts[1]))
        }
    }()
    private let grid: UICollectionView
    private let search = KeyboardButton()
    private let close = KeyboardButton()
    private let delete = KeyboardButton()
    private var matches = EmojiPicker.all
    private var query = ""
    private let editing: (Bool) -> Void
    private let insert: (String) -> Void
    private let done: () -> Void
    private let backspace: () -> Void

    init(
        editing: @escaping (Bool) -> Void, insert: @escaping (String) -> Void,
        done: @escaping () -> Void, backspace: @escaping () -> Void
    ) {
        self.editing = editing
        self.insert = insert
        self.done = done
        self.backspace = backspace
        let layout = UICollectionViewFlowLayout()
        layout.itemSize = CGSize(width: 43, height: 43)
        layout.scrollDirection = .horizontal
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 0
        grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)
        grid.dataSource = self
        grid.delegate = self
        grid.backgroundColor = .clear
        grid.register(UICollectionViewCell.self, forCellWithReuseIdentifier: "symbol")
        backgroundColor = JivePalette.background
        search.backgroundColor = JivePalette.floating
        search.installBorder(JivePalette.border)
        search.layer.cornerRadius = 15
        search.setTitle("Search Emoji", for: .normal)
        search.setTitleColor(JivePalette.secondary, for: .normal)
        search.addAction(UIAction { [weak self] _ in self?.editing(true) }, for: .touchUpInside)
        close.setTitle("ABC", for: .normal)
        close.addAction(UIAction { _ in done() }, for: .touchUpInside)
        delete.setImage(UIImage(systemName: "delete.backward"), for: .normal)
        delete.accessibilityLabel = "Delete"
        delete.tintColor = JivePalette.muted
        delete.addAction(UIAction { _ in backspace() }, for: .touchUpInside)
        [grid, search, close, delete].forEach(addSubview)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let compact = bounds.height < 80
        close.frame = CGRect(x: 6, y: 0, width: 50, height: 44)
        delete.frame = CGRect(x: bounds.width - 50, y: 0, width: 44, height: 44)
        search.frame = CGRect(x: 58, y: 6, width: max(0, bounds.width - 116), height: 32)
        search.isHidden = compact
        delete.isHidden = compact
        grid.frame =
            compact
            ? CGRect(x: 56, y: 0, width: max(0, bounds.width - 62), height: 46)
            : CGRect(x: 8, y: 47, width: max(0, bounds.width - 16), height: max(0, bounds.height - 50))
    }

    func edit(_ character: String?) {
        if let character {
            query += character.lowercased()
        } else if !query.isEmpty {
            query.removeLast()
        } else {
            editing(false)
            return
        }
        matches = query.isEmpty ? Self.all : Self.all.filter { $0.name.localizedCaseInsensitiveContains(query) }
        search.setTitle(query.isEmpty ? "Search Emoji" : query, for: .normal)
        grid.setContentOffset(.zero, animated: false)
        grid.reloadData()
        accessibilityValue = query
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        matches.count
    }
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell
    {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "symbol", for: indexPath)
        let emoji = matches[indexPath.item]
        var content = UIListContentConfiguration.cell()
        content.text = emoji.glyph
        content.textProperties.font = .systemFont(ofSize: 30)
        content.textProperties.alignment = .center
        content.directionalLayoutMargins = .zero
        content.axesPreservingSuperviewLayoutMargins = []
        cell.contentConfiguration = content
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = emoji.name
        cell.accessibilityTraits = [.keyboardKey]
        return cell
    }
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        insert(matches[indexPath.item].glyph)
    }
}
