#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/swipeblocked.py
work=$(mktemp -d)
trap 'rm -f "$work/regression"; rmdir "$work"' EXIT
xcrun swiftc -swift-version 6 -O -whole-module-optimization jive/Domain/*.swift jive/Application/*.swift \
    jive/Infrastructure/EnglishVocabulary.swift jiveTests/SwipeRegression.swift scripts/RunRegression.swift -o "$work/regression"
"$work/regression"
