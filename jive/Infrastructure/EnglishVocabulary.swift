import Foundation

/// A frequency-ordered offline dictionary with its source acknowledgments embedded.
struct EnglishVocabulary {
    let words: [String]
    let credits: String

    init(url: URL) throws {
        let contents = try String(contentsOf: url, encoding: .utf8)
        guard let separator = contents.range(of: "\n%%\n") else {
            throw CocoaError(.fileReadCorruptFile)
        }
        credits = String(contents[..<separator.lowerBound])
        words = contents[separator.upperBound...].split(separator: "\n").map(String.init)
    }

    static func bundled() throws -> EnglishVocabulary {
        guard let url = Bundle.main.url(forResource: "English", withExtension: "lexicon") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try EnglishVocabulary(url: url)
    }
}
