#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/test-swipes.sh
python3 scripts/test-ios.py "$@"
