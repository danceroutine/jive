# English swipe regression

Jive must let a person produce every published English example, with its spelling, punctuation and casing intact. Running `scripts/test-swipes.sh` checks the snapshot and executes the shipping recognition and editing code. Running `scripts/test-all.sh` includes that gate before simulator tests.

## Coverage

The December 14, 2026 snapshot comes from Derik Kauffman's [Swipeblocked](https://swipeblocked.com/), reporting iOS 27.0 data. The simulator runs iOS 26.5. The site describes its [recovery method and limits](https://swipeblocked.com/how). These tests cover what it publishes.

| Input | Cases |
| --- | ---: |
| [English list](https://swipeblocked.com/list?lang=en), including alternate forms and suggestion-only rows | 6,544 |
| [Word labels](https://swipeblocked.com/labels), vulgar | 565 |
| Word labels, offensive | 382 |
| Word labels, sensitive | 1,662 |
| [Changes](https://swipeblocked.com/changes), additions | 2,670 |
| Changes, removals | 966 |
| [Homepage](https://swipeblocked.com/) and methodology examples, including paired controls | 164 |
| **Total** | **12,953** |

The site's English headline counts 4,513 entries. The published JSON presents 1,686 grouped rows. Every principal spelling and every alternate in those rows produces a case. The counts retain repeated forms and historical overlaps. Fixtures include uncensored terms.

## What a pass means

[SwipeRegression.swift](../jiveTests/SwipeRegression.swift) derives a stroke from each expected spelling using an independent QWERTY grid. It samples straight segments with a small transverse curve, uses a loop for single-key gestures, and passes those points through the same tap/swipe classifier, swipe decoder and composition session as the keyboard. Automatic sentence capitalization is off to compare the exact published case.

Every stroke must offer the exact spelling. When necessary the test selects the matching alternative through the same editing operation as the suggestion strip. It verifies the host text after every word and compares the complete phrase. A missing candidate, altered preceding word, dropped space, incomplete fixture or wrong final text fails the suite. The production vocabulary includes supplemental individual words from the fixtures. The keyboard never loads phrases, category flags, test expectations or prepared gestures.

The baseline has 42,533 word gestures, 39,805 first choices and 42,266 top-three choices. Every intended spelling is reachable within twelve candidates. The suggestion strip shows three at once and scrolls. Identical gestures such as `to` and `too` require a choice. The separate Settings test installs the extension, switches with the globe, swipes, chooses alternatives including a labeled word, undoes them and inserts emoji.

The second pass shifts each of the 3,718 distinct spellings by 0.14 key widths and 0.09 rows to exercise less precise swipes. The expected spelling and every geometric alternative must remain available with assistance enabled. A runtime error fails the regression command even though production can recover by using geometry alone.

## Recorded human gestures

The first 1,000 records from FUTO's [swipe-1 test split](https://huggingface.co/datasets/futo-org/swipe.futo.org), revision `d71bf5fd7f45b3e7c2ed2d76a21b0dbd3b4ba566`, provide a second check. The fixture retains the intended word and normalized coordinates rounded to thousandths. It drops timestamps, session identifiers and surrounding text. The benchmark strips sentence punctuation at the edges, compares without case, treats taps as taps and counts out-of-vocabulary targets as misses. This sample informed tuning. Results describe these recordings and do not estimate accuracy on new users.

| Recognizer | First | Second | Third | Fourth | Outside top four |
| --- | ---: | ---: | ---: | ---: | ---: |
| Geometry alone | 738 | 79 | 42 | 23 | 118 |
| Swipe Assistance | 883 | 42 | 11 | 4 | 60 |

Both rows run against identical inputs. The suite enforces first-choice and top-four totals for each mode.

## On-device models

Powered by FUTO Swipe. The app and extension bundle two unmodified FP32 files from [FUTO Swipe revision 0a9a44b](https://huggingface.co/futo-org/futo-swipe/tree/0a9a44bbe4d5b8aa8d1ff579ffc40d4861ae2467). They are subject to the [FUTO Model Weights License 1.0](../jive/Resources/FUTO-Model-License.txt). Keep the notice visible in the Jive app’s Keyboard settings. The regression script verifies the [SHA-256 checksums](SwipeModels.sha256) of both weights and the license.

| Source | Bundle file | Bytes |
| --- | --- | ---: |
| `honorable_sturgeon/model_fp32.pte` | `HonorableSturgeon.pte` | 2,649,856 |
| `magic_macaw/model_fp32.pte` | `MagicMacaw.pte` | 1,247,468 |

[SwipeRuntime](../Packages/SwipeRuntime) pins the CPU subset of [ExecuTorch 1.6.0](https://github.com/pytorch/executorch/blob/374304c4c7c91481529b3f82693ece90bcf49f18/Package.swift). Static kernel registration requires the linker's `-all_load` flag on the app, extension and regression executable. A single pair of modules per process serves the loaded dictionary. The model receives 64 resampled coordinates and the 26 key centers. No preceding text or keyboard history goes into these models.

[SwipeDecoder](../jive/Domain/SwipeDecoder.swift) first ranks words by endpoint proximity, path shape, dynamic time warping and frequency. It accepts very precise matches immediately. For less precise gestures, the model produces 32 frames of letter and blank scores. [SwipeEvidence](../jive/Domain/SwipeEvidence.swift) aligns each spelling with its best connectionist temporal classification (CTC) path. A blank between two emissions allows doubled letters. A predicted word outside the shortlist can enter only through Jive's dictionary. The result retains the original geometric choices, including spelling and punctuation variants. If inference fails, Jive returns those choices in their original order.

## Optional context experiment

Run `scripts/test-swipes.sh --context` with internet access to benchmark `chosen_planarian` separately. The runner downloads the pinned model and vocabulary, verifies their hashes, checks each record against the fixture and extracts only preceding words for scoring. Its temporary directory is removed on exit. The app and extension omit the contextual model, vocabulary and benchmark code.

This experiment reranks the top four with the model's exact word embeddings. It uses up to 16 known preceding words from the original sentence and subtracts four times the natural logarithm of the one-based swipe rank from each context score. It leaves the choice alone when the context or top word lacks an exact embedding. Of 1,000 recordings, 749 received context scores. First choices improved on 13 and regressed on 7, moving from 883 to 889 correct. This measures one ranking rule with known preceding text. Actual typing can include earlier errors and unknown words.

## Refreshing the data

The standard swipe suite reads the checked-in snapshots. To check for upstream changes, run the following commands.

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r scripts/requirements.txt
.venv/bin/python scripts/swipeblocked.py --check-live
```

If the source changed, inspect the source pages and update the editorial examples in [swipeblocked.py](../scripts/swipeblocked.py) for new prose variants. Refresh deliberately with `--refresh`. Run `.venv/bin/python scripts/build-lexicon.py` and review snapshot hashes, changes in coverage and measured ranks before updating the pinned baselines in the test and runner. Keep previously covered spellings under test.

[import-gestures.py](../scripts/import-gestures.py) and [import-emoji.py](../scripts/import-emoji.py) reproduce the independent gesture sample and [Unicode 17 emoji data](https://www.unicode.org/Public/17.0.0/emoji/emoji-test.txt). The [wordfreq](https://github.com/rspeer/wordfreq) adaptation packages credits in the dictionary. The app exposes them under Keyboard guide → Vocabulary credits.
