#!/bin/bash
# Fetches live data, runs parser checks and writes widget previews to the given folder.
set -euo pipefail
cd "$(dirname "$0")"
OUT="${1:-build/previews}"
mkdir -p "$OUT" build
xcrun swiftc -sdk "$(xcrun --sdk macosx --show-sdk-path)" -target "$(uname -m)-apple-macos14.0" \
  -swift-version 5 -parse-as-library Shared/*.swift Tools/check.swift -o build/check
build/check "$OUT"
