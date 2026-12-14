import Foundation

@main
struct RunRegression {
    @MainActor static func main() throws {
        let url = URL(fileURLWithPath: "jive/Resources/English.lexicon")
        let engine = TypingEngine(words: try EnglishVocabulary(url: url).words)
        let fixtures = URL(fileURLWithPath: "jiveTests/Fixtures")
        let ranks = try SwipeRegression.benchmark(engine: engine, fixture: fixtures.appending(path: "Gestures.tsv"))
        print("FUTO sample counts by rank (1, 2, 3, 4, missed):", ranks)
        let report = try SwipeRegression.run(
            engine: engine, fixture: fixtures.appending(path: "Swipeblocked/Cases.tsv"))
        print(
            report.counts, report.swipes, "swipes,", report.first, "first,", report.topThree,
            "top three, worst rank", report.maxRank)
        print(report.failures.count, "failures")
        for failure in report.failures.prefix(10) { print(failure) }
        guard report.failures.isEmpty, report.counts == SwipeRegression.totals, report.swipes == 42_533,
            report.maxRank <= 12, report.first >= 39_805, report.topThree >= 42_266
        else {
            print("Swipeblocked coverage or candidate rank regressed")
            exit(1)
        }
        guard ranks.reduce(0, +) == 1000, ranks[0] >= 738, ranks.prefix(4).reduce(0, +) >= 882 else {
            print("Recorded gesture accuracy regressed")
            exit(1)
        }
    }
}
