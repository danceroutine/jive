import Foundation

/// Physical letter positions in key-pitch units, shared by hit testing and swipe matching.
enum QWERTY {
    typealias Point = SIMD2<Float>
    static let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    static let letters = Array(rows.joined().utf8)
    static let centers: [Point] = rows.enumerated().flatMap { row, text in
        text.indices.enumerated().map { column, _ in
            Point(Float(column) + Float(10 - text.count) / 2 + 0.5, Float(row) + 0.5)
        }
    }
    private static let index: [UInt8: Int] = Dictionary(
        uniqueKeysWithValues:
            letters.enumerated().map { ($1, $0) }
    )

    static func key(_ byte: UInt8) -> Int? { index[byte] }

    static func nearest(_ point: Point) -> Int {
        let row = min(2, max(0, Int(point.y)))
        let count = [10, 9, 7][row]
        let column = Int(point.x - Float(10 - count) / 2)
        return [0, 10, 19][row] + min(count - 1, max(0, column))
    }

    /// Trace letters, skipping punctuation and duplicate locations. Digits use spoken names.
    static func keys(for word: String, collapseRepeats: Bool = true) -> [Int] {
        let spelling = word.lowercased().folding(options: .diacriticInsensitive, locale: nil)
        var result: [Int] = []
        for byte in spelling.utf8 {
            if let key = index[byte], !collapseRepeats || result.last != key {
                result.append(key)
            } else if (48...57).contains(byte) {
                for letter in digitNames[Int(byte - 48)].utf8 {
                    if let key = index[letter], !collapseRepeats || result.last != key { result.append(key) }
                }
            }
        }
        return result
    }

    private static let digitNames = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
}
