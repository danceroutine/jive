# Jive Keyboard

An English QWERTY keyboard for iPhone, built for Dumpling Technologies. The keyboard runs locally and requests no Full Access. It contains no analytics, accounts, backend, subscription, paid SDK or hosted inference.

## Run

Open [jive.xcodeproj](jive.xcodeproj) in Xcode, select the **jive** scheme and run on an iOS 26 iPhone simulator. The project is checked in. XcodeGen 2.49.1 is needed only to regenerate it after changing [project.yml](project.yml).

1. Tap the practice field to try the real Jive keyboard view. The System tab switches the field back to the current iOS input method.
2. To enable the extension, open **Settings → General → Keyboard → Keyboards → Add New Keyboard → Jive**. Switch keyboards with the globe.
3. Swipe one word at a time. Trace letters once per location, skipping punctuation. Trace a small circle for a single key. Accents use the base letter and digits use individual English names. For example, swipe `covidonenine` for `COVID-19`. Scroll the suggestion bar horizontally for more spellings.
4. Immediately after a swipe, Delete undoes that word. After an automatic correction it restores the typed spelling. Hold Space and drag to move the cursor. Hold a letter for accents. Double-tap Shift for caps lock.
5. Hold **123** for settings. Hold the quoted typed spelling to save a word locally. Only explicit saves persist, up to 500 words. Use **Forget saved words** to clear them. The practice app and extension keep separate preferences and vocabularies in their own sandboxes.

## Verification

Run from this directory on macOS with Xcode 26.6 and an installed iPhone 17 Pro simulator runtime. The test commands work offline.

```sh
scripts/test-all.sh
```

- [scripts/test-swipes.sh](scripts/test-swipes.sh) compiles the production Swift decoder, spelling rules and composition code with optimizations. It checks snapshot integrity, replays every English example and measures a separate sample of recorded human gestures. See [the regression contract](docs/SwipeRegression.md).
- [scripts/test-ios.py](scripts/test-ios.py) runs XCTest and UI tests. It creates one temporary device, disables parallel clones, and deletes that UUID after success, failure or interruption. It removes its temporary DerivedData by default. Supply `-derivedDataPath .derivedData` to keep incremental builds, or `-resultBundlePath artifacts.local/test.xcresult` to keep a result. The installation test changes Settings only on the disposable simulator.
- The simulator tests install the keyboard through Settings and use the System tab to exercise the extension in its own process. Xcode's ordinary Test action skips Settings changes on personal simulators. Use the scripts for complete coverage.

## Ownership and release

The app identifier is `com.dumplingtechnologies.jive`. The embedded keyboard is `com.dumplingtechnologies.jive.keyboard`. The project follows the Moxfield directory layout. Domain owns geometry and spelling. Application owns composition and undo. Infrastructure loads resources and stores local preferences. Features owns UIKit and SwiftUI. The extension adapts the system text proxy.

The developer team is intentionally unset. After organization enrollment, place `DEVELOPMENT_TEAM = <team ID>` in the ignored `Configurations/Signing.local.xcconfig`. Use the Dumpling Technologies team, confirm both identifiers and provisioning profiles, then test a signed build on hardware. Check cold starts, memory pressure, rotation, rapid thumb input, accessibility, dictation, app switching and host restrictions. The simulator build cannot establish these device behaviors.

The current keyboard layout uses iOS 26.5 as a temporary visual reference. Complete the planned design pass before submission. The system owns the globe and microphone where provided. The practice microphone switches to the system keyboard. Native Messages text effects, rich formatting commands and system inline predictions are outside this implementation. Secure fields and apps that disallow custom keyboards use iOS's keyboard.

The [dictionary](jive/Resources/English.lexicon) includes source credits and license terms. The [Swipeblocked notice](jive/Resources/Swipeblocked-LICENSE.txt), [Unicode notice](jive/Resources/Unicode-LICENSE.txt), and [gesture fixture license](jiveTests/Fixtures/FUTO-LICENSE.txt) accompany their respective data. Review data rights, the final design, privacy disclosures and App Store terms before distribution.
