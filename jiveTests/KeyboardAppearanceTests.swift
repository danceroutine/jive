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
