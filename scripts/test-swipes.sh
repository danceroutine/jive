#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
shasum -a 256 -c docs/SwipeModels.sha256
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
case "${1:-}" in
    "") python3 scripts/swipeblocked.py
        runner=scripts/RunRegression.swift ;;
    --context) python3 scripts/benchmark-context.py "$work"
        runner=scripts/BenchmarkContext.swift ;;
    *) echo "Usage: $0 [--context]" >&2; exit 2 ;;
esac

# Use the same checksum-pinned CPU runtime as the app. The static kernels self-register at link time.
swift build --package-path Packages/SwipeRuntime --scratch-path "$work" -c release -Xcc -Wno-incomplete-umbrella
build="$work/release"
xcrun swiftc -swift-version 6 -O -whole-module-optimization -I "$build/Modules" -Xcc -Wno-incomplete-umbrella \
    -I "$work/artifacts/swiperuntime/executorch/executorch.xcframework/macos-arm64/Headers" \
    "$build"/SwipeRuntime.build/*.swift.o "$build"/*.a -Xlinker -all_load -lc++ \
    -framework Accelerate -framework CoreVideo -framework CoreImage -framework CoreGraphics \
    jive/Domain/*.swift jive/Application/*.swift jive/Infrastructure/English{Vocabulary,SwipeModel}.swift \
    jiveTests/SwipeRegression.swift "$runner" -o "$work/regression"
"$work/regression" "$work"
