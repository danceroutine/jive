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

[SwipeRegression.swift](../jiveTests/SwipeRegression.swift) derives a stroke from each expected spelling using an independent QWERTY grid. It samples straight segments with a small transverse curve, uses a loop for single-key gestures, and passes those points through the same tap/swipe classifier, geometric decoder and composition session as the keyboard. Automatic sentence capitalization is off to compare the exact published case.

Every stroke must offer the exact spelling. When necessary the test selects the matching alternative through the same editing operation as the suggestion strip. It verifies the host text after every word and compares the complete phrase. A missing candidate, altered preceding word, dropped space, incomplete fixture or wrong final text fails the suite. The production vocabulary includes supplemental individual words from the fixtures. The keyboard never loads phrases, category flags, test expectations or prepared gestures.

The baseline has 42,533 word gestures, 39,805 first choices and 42,266 top-three choices. Every intended spelling is reachable within twelve candidates. The suggestion strip shows three at once and scrolls. Identical gestures such as `to` and `too` require a choice. The separate Settings test installs the extension, switches with the globe, swipes, chooses alternatives including a labeled word, undoes them and inserts emoji.

## Recorded human gestures

The first 1,000 records from FUTO's [swipe-1 test split](https://huggingface.co/datasets/futo-org/swipe.futo.org), revision `d71bf5fd7f45b3e7c2ed2d76a21b0dbd3b4ba566`, provide a second check. The fixture retains the intended word and normalized coordinates rounded to thousandths. It drops timestamps, session identifiers and surrounding text. The benchmark strips sentence punctuation at the edges, compares without case, treats taps as taps and counts out-of-vocabulary targets as misses. The initial baseline is 738 first choices and 882 within four. This sample informed tuning and is not an independent estimate of general accuracy.

Jive uses its own Swift recognizer. It buckets by endpoint proximity, resamples by path length, then uses dynamic time warping to rerank short-listed shapes. A frequency prior has less influence on precise strokes. Equal spelling paths compete on the same terms. The FUTO sample is test-only. No FUTO weights or inference library ship.

## Refreshing the data

The project includes everything required to build and test. Only data maintenance uses these optional downloads.

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r scripts/requirements.txt
.venv/bin/python scripts/swipeblocked.py --check-live
```

If the source changed, inspect the source pages and update the editorial examples in [swipeblocked.py](../scripts/swipeblocked.py) for new prose variants. Refresh deliberately with `--refresh`. Run `.venv/bin/python scripts/build-lexicon.py` and review snapshot hashes, changes in coverage and measured ranks before updating the pinned baselines in the test and runner. Keep previously covered spellings under test.

[import-gestures.py](../scripts/import-gestures.py) and [import-emoji.py](../scripts/import-emoji.py) reproduce the independent gesture sample and [Unicode 17 emoji data](https://www.unicode.org/Public/17.0.0/emoji/emoji-test.txt). The [wordfreq](https://github.com/rspeer/wordfreq) adaptation packages credits in the dictionary. The app exposes them under Keyboard guide → Vocabulary credits.
