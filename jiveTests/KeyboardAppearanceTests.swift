import UIKit
import XCTest

@testable import jive

@MainActor
final class KeyboardAppearanceTests: XCTestCase {
    func testPaletteResolvesTextControlsAndTranslucentDividers() {
        let light = UITraitCollection(userInterfaceStyle: .light)
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        for (color, day, night) in [
            (JivePalette.background, 0xF3F6F2, 0x1F3734),
            (JivePalette.raised, 0xE5EDE4, 0x244941),
            (JivePalette.selected, 0xC4D8D0, 0x285B4E),
            (JivePalette.text, 0x173A35, 0xF3F6F2),
            (JivePalette.accent, 0x173A35, 0xEADBC5),
            (JivePalette.onAccent, 0xFFFFFF, 0x173A35),
        ] {
            XCTAssertEqual(color.resolvedColor(with: light), JivePalette.rgb(day))
            XCTAssertEqual(color.resolvedColor(with: dark), JivePalette.rgb(night))
        }
        XCTAssertEqual(JivePalette.divider.resolvedColor(with: light), JivePalette.rgb(0x284E43, alpha: 0.16))
        XCTAssertEqual(JivePalette.divider.resolvedColor(with: dark), JivePalette.rgb(0xBCD8CB, alpha: 0.18))
    }

    func testChangingHostAppearanceUpdatesLayersAndPreservesComposition() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let document = TestDocument()
        let keyboard = KeyboardView(document: document)
        window.addSubview(keyboard)
        keyboard.frame = CGRect(x: 0, y: 0, width: 402, height: keyboard.layout.portraitHeight)
        keyboard.session.engine = TypingEngine(words: ["the"])
        keyboard.session.shift = .off
        for letter in "teh" { keyboard.activate(.character(String(letter))) }
        let bar = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? CandidateBar }.first)
        let suggestion = try XCTUnwrap(bar.subviews.first { $0.accessibilityIdentifier == "candidate.the" })
        let trail = try XCTUnwrap(keyboard.layer.sublayers?.compactMap { $0 as? CAShapeLayer }.first)

        for style in [UIUserInterfaceStyle.light, .dark, .light] {
            keyboard.overrideUserInterfaceStyle = style
            window.layoutIfNeeded()
            let traits = UITraitCollection(userInterfaceStyle: style)
            XCTAssertEqual(suggestion.traitCollection.userInterfaceStyle, style)
            XCTAssertEqual(suggestion.layer.borderColor, JivePalette.selectedBorder.resolvedColor(with: traits).cgColor)
            XCTAssertEqual(trail.strokeColor, JivePalette.swipe.resolvedColor(with: traits).cgColor)
            XCTAssertTrue(suggestion.isDescendant(of: keyboard))
            XCTAssertEqual(keyboard.session.typed, "teh")
            XCTAssertEqual(document.text, "teh")
        }
    }
}

@MainActor
final class KeyboardInteractionTests: XCTestCase {
    private func key(_ action: KeyCap.Action, on keyboard: KeyboardView) throws -> KeyCap {
        try XCTUnwrap(keyboard.subviews.compactMap { $0 as? KeyCap }.first { $0.action == action })
    }

    func testLongSuggestionListsKeepOnlyNearbyButtonsAndAllowSelectionAtEitherEnd() throws {
        let bar = CandidateBar()
        bar.frame = CGRect(x: 0, y: 0, width: 390, height: 45)
        var chosen: [String] = []
        bar.choose = { chosen.append($0) }
        bar.set(words: (0..<500).map(String.init), literal: nil)
        bar.layoutIfNeeded()
        XCTAssertEqual(bar.contentSize.width, 500 * 130)
        for index in [499, 250, 0] {
            bar.contentOffset = CGPoint(x: CGFloat(min(index, 497)) * 130, y: 0)
            bar.layoutIfNeeded()
            let buttons = bar.subviews.compactMap { $0 as? UIButton }
            XCTAssertLessThanOrEqual(buttons.count, 10)
            let button = try XCTUnwrap(buttons.first { $0.currentTitle == String(index) })
            XCTAssertTrue(bar.bounds.contains(button.frame))
            button.sendActions(for: .touchUpInside)
        }
        XCTAssertEqual(chosen, ["499", "250", "0"])
    }

    func testRemovingKeyboardStopsRepeatingDelete() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let document = TestDocument()
        document.text = "keep deleting"
        let keyboard = KeyboardView(document: document)
        window.addSubview(keyboard)
        let delete = try key(.delete, on: keyboard)
        keyboard.began(delete, at: .zero)
        XCTAssertEqual(document.text, "keep deletin")
        for _ in 0..<100 {
            if document.text != "keep deletin" { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        let atRemoval = document.text
        XCTAssertNotEqual(atRemoval, "keep deletin")
        keyboard.removeFromSuperview()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(document.text, atRemoval)
    }

    func testHoldingDeleteToExitEmptyEmojiSearchLeavesDocumentAlone() async throws {
        let document = TestDocument()
        document.text = "untouched"
        let keyboard = KeyboardView(document: document)
        keyboard.toggleEmoji()
        let picker = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? EmojiPicker }.first)
        let search = try XCTUnwrap(
            picker.subviews.compactMap { $0 as? UIButton }.first { $0.currentTitle == "Search Emoji" })
        search.sendActions(for: .touchUpInside)
        let delete = try key(.delete, on: keyboard)
        keyboard.began(delete, at: .zero)
        try await Task.sleep(for: .milliseconds(550))
        keyboard.ended(delete, at: .zero)
        XCTAssertEqual(document.text, "untouched")
    }

    func testRebuildingKeysCancelsAnUnfinishedPressAndABCAlwaysReturnsToLetters() throws {
        let document = TestDocument()
        let keyboard = KeyboardView(document: document)
        let oldKey = try key(.character("e"), on: keyboard)
        keyboard.began(oldKey, at: .zero)
        keyboard.emojiKey = true
        keyboard.ended(oldKey, at: .zero)
        XCTAssertTrue(document.text.isEmpty)
        keyboard.activate(.numbers)
        keyboard.activate(.emoji)
        let picker = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? EmojiPicker }.first)
        let close = try XCTUnwrap(picker.subviews.compactMap { $0 as? UIButton }.first { $0.currentTitle == "ABC" })
        close.sendActions(for: .touchUpInside)
        XCTAssertNil(picker.superview)
        _ = try key(.character("e"), on: keyboard)
    }

    func testStationaryHoldKeepsTheDefaultWhenTheMenuHitsTheScreenEdge() async throws {
        let document = TestDocument()
        let keyboard = KeyboardView(document: document, keyboardType: .URL)
        keyboard.frame = CGRect(x: 0, y: 0, width: 375, height: keyboard.layout.portraitHeight)
        keyboard.layoutIfNeeded()
        let key = try key(.character(".com"), on: keyboard)
        let point = CGPoint(x: key.frame.midX, y: key.frame.midY)
        keyboard.began(key, at: point)
        let menu = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UIStackView }.first)
        for _ in 0..<100 {
            if !menu.isHidden { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertFalse(menu.isHidden)
        keyboard.ended(key, at: point)
        XCTAssertEqual(document.text, ".com")
    }

    func testLongPressCannotSaveAStaleLiteral() throws {
        let suite = "KeyboardInteractionTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SavedWords(storage: defaults)
        let document = TestDocument()
        let keyboard = KeyboardView(document: document, savedWords: store)
        keyboard.session.engine = TypingEngine(words: ["the"])
        keyboard.session.shift = .off
        keyboard.activate(.character("a"))
        let bar = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? CandidateBar }.first)
        document.text = "different"
        bar.save?("a")
        XCTAssertEqual(document.text, "different")
        XCTAssertTrue(store.personal.isEmpty)
        XCTAssertTrue(keyboard.session.typed.isEmpty)
    }

    func testShiftAndReturnKeyLabelsTrackChangesAfterRepeatedRefreshes() throws {
        let keyboard = KeyboardView(document: TestDocument())
        keyboard.session.shift = .once
        keyboard.hostChanged()
        let letter = try key(.character("a"), on: keyboard)
        XCTAssertEqual(letter.accessibilityLabel, "A")
        keyboard.activate(.character("a"))
        keyboard.hostChanged()
        XCTAssertEqual(letter.accessibilityLabel, "a")
        keyboard.returnLabel = "send"
        keyboard.hostChanged()
        XCTAssertEqual(try key(.enter, on: keyboard).accessibilityLabel, "send")
    }
}
