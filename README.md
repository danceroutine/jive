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

Powered by FUTO Swipe. Jive runs the [encoder and English QWERTY decoder](https://huggingface.co/futo-org/futo-swipe) on the device. The models help rank imprecise swipes using only the current gesture and keyboard layout. Jive keeps its own English dictionary, including saved words, and preserves all of the original geometric alternatives.

Jive has an [explicit development guarantee](docs/SwipeRegression.md#what-a-pass-means) that every single English phrase listed as blocked on [swipeblocked.com](https://swipeblocked.com/list?lang=en) is swipeable.

The app and extension both include the [FUTO Model Weights License](jive/Resources/FUTO-Model-License.txt) and [runtime notices](jive/Resources/Runtime-Notices.txt).

## Typo repair

For tapped English words, [Spelling](jive/Domain/Spelling.swift) uses weighted Wagner–Fischer edit distance with adjacent transpositions.

If you type `kyeboarf`, Jive can still suggest `keyboard`. It checks for letters typed out of order, like `ye` instead of `ey`, and taps that land one key over, like `f` instead of `d`. When several words fit, Jive gives more common ones a slight edge.

Tap a suggestion to accept it or tap the quoted spelling to keep what you typed. With Auto-Correction enabled, Space accepts a clear match. A single Delete restores your spelling, and pressing Space again keeps it. Existing dictionary words, saved words, mixed case and repeated letters stay literal. Email and URL fields skip typo repair.

## Support Jive

If Jive finally let you type what you meant, [here’s how to say thanks](https://dumplingtechnologies.com/support). 🥟

## Ownership

Copyright © 2026 Dumpling Technologies LLC. All rights reserved.

Dumpling Technologies LLC owns the original source code, documentation, and artwork for the Jive app and keyboard extension, including the Jive app icon. Third-party software, model weights, and data remain the property of their respective owners and are subject to their respective licenses.

### Open-source and third-party acknowledgements

| Component | Attribution and license |
| --- | --- |
| Inference runtime | [ExecuTorch](https://github.com/pytorch/executorch/tree/v1.6.0), XNNPACK, cpuinfo, pthreadpool, FP16, FXdiv, FlatBuffers, Eigen, and KleidiAI. [Copyright notices and licenses](jive/Resources/Runtime-Notices.txt) |
| Swipe model weights | FUTO Holdings, Inc. · [FUTO Model Weights License 1.0](jive/Resources/FUTO-Model-License.txt) |
| English vocabulary | [Jive’s dictionary](jive/Resources/English.lexicon) is adapted from Robyn Speer’s [wordfreq](https://github.com/rspeer/wordfreq#license) data and distributed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Sources include OpenSubtitles and the freely available SUBTLEX word lists by Marc Brysbaert and colleagues. |
| Supplemental vocabulary and test cases | [Swipeblocked](https://swipeblocked.com/) © 2026 Derik Kauffman · [MIT License](jive/Resources/Swipeblocked-LICENSE.txt) |
| Emoji sequences and names | [Unicode Emoji 17.0](https://www.unicode.org/Public/17.0.0/emoji/emoji-test.txt) © 1991–2026 Unicode, Inc. · [Unicode License v3](jive/Resources/Unicode-LICENSE.txt) |
| Recorded gestures used in tests | [FUTO swipe dataset](https://huggingface.co/datasets/futo-org/swipe.futo.org) © 2025 FUTO · [MIT License](jiveTests/Fixtures/FUTO-LICENSE.txt) |
| Data preparation tools | [wordfreq](https://github.com/rspeer/wordfreq/blob/master/LICENSE.txt) (Apache 2.0) and Leonard Richardson’s [Beautiful Soup](https://pypi.org/project/beautifulsoup4/) (MIT) |
