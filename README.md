<p align="center">
  <img src="docs/Jive.png" width="128" height="128" alt="Jive app icon, a dancer forming a J on a green keyboard">
</p>

<h1 align="center">Jive</h1>

<h3 align="center">For when you <em>actually</em> meant fucking.</h3>

You know what you want to say. Sometimes your thumbs miss.

Jive is an English swipe keyboard for iPhone built to preserve the way you talk. Your slang, your dialect, your profanity, and every extra letter in *pleeeeease*.

Jive is also entirely offline, entirely free, and will never have tracking or moral policing.

Inspired by Kyle Hill’s video essay [*Why Autocorrect Sucks Now*](https://www.youtube.com/watch?v=P0FWeYgtcdQ).

## Swipe Assistance

Powered by FUTO Swipe. Jive runs the [encoder and English QWERTY decoder](https://huggingface.co/futo-org/futo-swipe) on the device. The models help rank imprecise swipes using only the current gesture and keyboard layout. Jive keeps its own English dictionary, including saved words, and preserves all of the original geometric alternatives. Precise gestures use the geometric matcher directly. Turn off **Swipe Assistance** to use that matcher for every gesture. It also works when a model fails to load or run.

The app and extension both include the [FUTO Model Weights License](jive/Resources/FUTO-Model-License.txt) and [runtime notices](jive/Resources/Runtime-Notices.txt).

## Typo repair

For tapped English words, [Spelling](jive/Domain/Spelling.swift) uses weighted Wagner–Fischer edit distance with adjacent transpositions. A substitution costs less when the two keys are closer together on the current QWERTY layout. The search can combine several edits, such as the swapped letters and neighboring tap in `kyeboarf` → `keyboard`. A prefix tree lets matching words reuse the same calculations. Word frequency nudges the ranking.

Tap a suggestion to accept it or tap the quoted spelling to keep what you typed. With Auto-Correction enabled, Space accepts a clear match. A single Delete restores your spelling, and pressing Space again keeps it. Existing dictionary words, saved words, mixed case and repeated letters stay literal. Email and URL fields skip typo repair.

## Ownership and release

Dumpling Technologies builds Jive. The app identifier is `com.dumplingtechnologies.jive`. The embedded keyboard is `com.dumplingtechnologies.jive.keyboard`. The project follows the Moxfield directory layout. Domain owns geometry and spelling. Application owns composition and undo. Infrastructure loads resources and stores local preferences. Features owns UIKit and SwiftUI. The extension adapts the system text proxy.

The developer team is intentionally unset. After organization enrollment, place `DEVELOPMENT_TEAM = <team ID>` in the ignored `Configurations/Signing.local.xcconfig`. Use the Dumpling Technologies team and [register the App Group](https://developer.apple.com/documentation/xcode/configuring-app-groups) in [Jive.entitlements](Configurations/Jive.entitlements) for both identifiers. Confirm both provisioning profiles include the group, then test settings propagation and saved-word deletion on hardware with Full Access off. Check cold starts, memory pressure, rotation, rapid thumb input, accessibility, dictation, app switching and host restrictions. The simulator build cannot establish these device behaviors.

The current keyboard layout uses iOS 26.5 as a temporary visual reference. Complete the planned design pass before submission. The system owns the globe and microphone where provided. The practice microphone switches to the system keyboard. Native Messages text effects, rich formatting commands and system inline predictions are outside this implementation.

The [dictionary](jive/Resources/English.lexicon) includes source credits and license terms. The [Swipeblocked notice](jive/Resources/Swipeblocked-LICENSE.txt), [Unicode notice](jive/Resources/Unicode-LICENSE.txt), and [gesture fixture license](jiveTests/Fixtures/FUTO-LICENSE.txt) accompany their respective data. Review data rights, the final design, privacy disclosures and App Store terms before distribution.
