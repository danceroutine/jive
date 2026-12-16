<img align="right" src="docs/Jive.png" width="128" height="128" alt="Jive app icon, a dancer forming a J on a green keyboard">

# Jive

> For when you *actually* meant fucking.

You know what you want to say. Sometimes your thumbs miss.

Jive is an English swipe keyboard for iPhone built to preserve the way you talk. Your slang, your dialect, your profanity, and every extra letter in *pleeeeease*.

Jive is entirely offline, entirely free, and will never have tracking or moral policing.

Inspired by Kyle Hill’s video essay [*Why Autocorrect Sucks Now*](https://www.youtube.com/watch?v=P0FWeYgtcdQ). Hill argues that when keyboards treat slang and dialect as mistakes, they make us all sound a little more alike.

## Run

Jive runs on your iPhone without an account or Full Access. It has no analytics, backend, subscription, paid SDK or hosted inference.

Open [jive.xcodeproj](jive.xcodeproj) in Xcode, select the **jive** scheme and run on an iOS 26 iPhone simulator. The project and swipe weights are checked in. On the first build Swift Package Manager downloads five checksum-pinned ExecuTorch 1.6.0 CPU components. The app and keyboard need no downloads at runtime. XcodeGen 2.49.1 is needed only to regenerate it after changing [project.yml](project.yml).

1. Tap the practice field to try the real Jive keyboard view. Open the **Text** menu above it to try different field types. The **System** tab uses the current iOS input method with the same field type.
2. To enable the extension, open **Settings → General → Keyboard → Keyboards → Add New Keyboard → Jive**. Switch keyboards with the globe.
3. Swipe one word at a time. Trace letters once per location, skipping punctuation. Trace a small circle for a single key. Accents use the base letter and digits use individual English names. For example, swipe `covidonenine` for `COVID-19`. Scroll the suggestion bar horizontally for more spellings.
4. Immediately after a swipe, Delete undoes that word. After an automatic correction it restores the typed spelling. Hold Space and drag to move the cursor. Hold a letter for accents. Double-tap Shift for caps lock.
5. Tap the gear in Jive to manage Swipe Assistance, Auto-Correction, Auto-Capitalization and Haptics for every app. The same page includes model attribution and software licenses. The **123** key switches to numbers and punctuation.
6. Hold the quoted spelling above the keys to remember a word. Only explicit saves persist, up to 500 words per keyboard. To clear them, tap the gear in Jive and confirm **Forget Saved Words**. The installed keyboard clears its local list when it next opens.

## Appearance and settings

The practice app and keyboard use the [same palette](jive/Features/Keyboard/JivePalette.swift). Light mode uses Reel’s mint surfaces and deep green controls. Dark mode uses Bolero’s forest surfaces and sand accents. The keyboard follows the host field’s requested appearance when specified and inherits the system appearance otherwise. iOS draws the globe and microphone strip below the extension.

The app is the only writer of `KeyboardPreferences.json` in the App Group `group.com.dumplingtechnologies.jive`. It migrates the app’s previous switches the first time it publishes this file. The app’s choices take precedence over any old extension preferences. [Apple permits read access without Full Access](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard). The keyboard reloads the file when it appears, switches fields or returns to an active host. The typing field in Jive uses the same preferences.

Saved spellings remain in the local defaults of the keyboard where they were entered. The shared file contains only switch values and an optional reset identifier. Each keyboard remembers which reset it processed so reopening the keyboard preserves words saved after a reset.

## Swipe Assistance

Powered by FUTO Swipe. Jive runs the [encoder and English QWERTY decoder](https://huggingface.co/futo-org/futo-swipe) on the device. The models help rank imprecise swipes using only the current gesture and keyboard layout. Jive keeps its own English dictionary, including saved words, and preserves all of the original geometric alternatives. Precise gestures use the geometric matcher directly. Turn off **Swipe Assistance** to use that matcher for every gesture. It also works when a model fails to load or run.

The app and extension both include the [FUTO Model Weights License](jive/Resources/FUTO-Model-License.txt) and [runtime notices](jive/Resources/Runtime-Notices.txt). The [model and test notes](docs/SwipeRegression.md) describe the exact files, checksums, accuracy results and separate context experiment.

## Typo repair

For tapped English words, [Spelling](jive/Domain/Spelling.swift) uses weighted Wagner–Fischer edit distance with adjacent transpositions. A substitution costs less when the two keys are closer together on the current QWERTY layout. The search can combine several edits, such as the swapped letters and neighboring tap in `kyeboarf` → `keyboard`. A prefix tree lets matching words reuse the same calculations. Word frequency nudges the ranking.

Tap a suggestion to accept it or tap the quoted spelling to keep what you typed. With Auto-Correction enabled, Space accepts a clear match. A single Delete restores your spelling, and pressing Space again keeps it. Existing dictionary words, saved words, mixed case and repeated letters stay literal. Email and URL fields skip typo repair.

## Field types

Jive reads the active field’s keyboard type and return key from the host app. Changing fields resets temporary state, including manual layout changes and swipe undo.

- **Number pad** and **ASCII number pad** show 0–9 and Delete. **Decimal pad** adds the device’s decimal separator. These layouts omit word suggestions, swiping and emoji.
- **Numbers and punctuation** starts on the 123 layout. Tap ABC to type letters.
- **Email address** adds `@` and `.`. **URL** adds `.`, `/` and `.com`. Both keep address segments together by skipping automatic spaces, corrections and capitalization. Hold the period for domain endings.
- **Web search** adds a period and domain endings. **Social** adds `@` and `#`. **ASCII** limits keys and suggestions to ASCII characters. **Text** uses the standard English layout.

In the practice app’s **System** tab, iOS can select its default keyboard when you change field types. Use the globe to select Jive again. [iOS uses the system keyboard](https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface) for secure entry, phone pad and name/phone pad fields. Apps can also disallow keyboard extensions. The host app validates the text it receives.

## Verification

Run from this directory on an Apple silicon Mac with Xcode 26.6 and an installed iPhone 17 Pro simulator runtime. The standard tests use local fixtures and the same Swift package downloads as the app.

```sh
scripts/test-all.sh
```

- [scripts/test-swipes.sh](scripts/test-swipes.sh) compiles the production Swift decoder, spelling rules and composition code with optimizations. It measures typo repair, checks snapshot integrity, replays every English example and measures a separate sample of recorded human gestures. See [the swipe regression contract](docs/SwipeRegression.md).
- [scripts/test-ios.py](scripts/test-ios.py) runs XCTest and UI tests. It creates one temporary device, disables parallel clones, and deletes that UUID after success, failure or interruption. It removes its temporary DerivedData by default. Supply `-derivedDataPath .derivedData` to keep incremental builds, or `-resultBundlePath artifacts.local/test.xcresult` to keep a result. The installation test changes Settings only on the disposable simulator.
- The simulator tests install the keyboard through Settings and use the System tab to exercise the extension in its own process. They verify app-controlled capitalization and clearing saved words. Use Xcode’s default simulator signing so both targets receive the App Group entitlement. Xcode's ordinary Test action skips Settings changes on personal simulators. Use the scripts for complete coverage.
- [Spelling tests](jiveTests/SpellingTests.swift) cover keyboard geometry, multiple errors in one word, ambiguous candidates, learned spellings and undo. The installation test also enters a two-error word, checks the suggested spelling, accepts it with Space and undoes it.

The [tap benchmark](scripts/RunRegression.swift) uses the first 12,000 dictionary entries. For alphabetic words of six or more letters with distinct second and third letters, it swaps those letters and moves the final tap one key sideways. The baseline covers 7,604 synthetic typos at portrait spacing. The intended word appears in the first three suggestions 7,567 times. Auto-correction makes 5,461 correct replacements and 142 incorrect ones, leaving 2,001 spellings untouched. These counts measure that specific error pattern. Other spellings can be plausible, so the test counts incorrect replacements separately.

To review both themes, run the following commands and open each result bundle in Xcode. Each run sets the appearance of its own disposable simulator. The UI tests attach screenshots of the app, settings, guide, installed extension, field layouts, swipe suggestions, emoji and settings.

```sh
mkdir -p artifacts.local
python3 scripts/test-ios.py --appearance light -resultBundlePath artifacts.local/light.xcresult
python3 scripts/test-ios.py --appearance dark -resultBundlePath artifacts.local/dark.xcresult
```

## Ownership and release

Dumpling Technologies builds Jive. The app identifier is `com.dumplingtechnologies.jive`. The embedded keyboard is `com.dumplingtechnologies.jive.keyboard`. The project follows the Moxfield directory layout. Domain owns geometry and spelling. Application owns composition and undo. Infrastructure loads resources and stores local preferences. Features owns UIKit and SwiftUI. The extension adapts the system text proxy.

The developer team is intentionally unset. After organization enrollment, place `DEVELOPMENT_TEAM = <team ID>` in the ignored `Configurations/Signing.local.xcconfig`. Use the Dumpling Technologies team and [register the App Group](https://developer.apple.com/documentation/xcode/configuring-app-groups) in [Jive.entitlements](Configurations/Jive.entitlements) for both identifiers. Confirm both provisioning profiles include the group, then test settings propagation and saved-word deletion on hardware with Full Access off. Check cold starts, memory pressure, rotation, rapid thumb input, accessibility, dictation, app switching and host restrictions. The simulator build cannot establish these device behaviors.

The current keyboard layout uses iOS 26.5 as a temporary visual reference. Complete the planned design pass before submission. The system owns the globe and microphone where provided. The practice microphone switches to the system keyboard. Native Messages text effects, rich formatting commands and system inline predictions are outside this implementation.

The [dictionary](jive/Resources/English.lexicon) includes source credits and license terms. The [Swipeblocked notice](jive/Resources/Swipeblocked-LICENSE.txt), [Unicode notice](jive/Resources/Unicode-LICENSE.txt), and [gesture fixture license](jiveTests/Fixtures/FUTO-LICENSE.txt) accompany their respective data. Review data rights, the final design, privacy disclosures and App Store terms before distribution.
