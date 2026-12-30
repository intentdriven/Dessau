#!/bin/bash
# How a served reply reaches the window, checked without a device or a server:
# read off the main actor, handed over gathered, complete and in order.
# ReplyStream.swift imports no UI, so `swiftc` compiles it with the main beside
# this script and runs the result, under the isolation the app is built with. A
# test in the server's suite runs this when the Swift toolchain is here, and
# says so loudly when it is not.
set -euo pipefail
cd "$(dirname "$0")"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

xcrun swiftc -swift-version 6 -default-isolation MainActor -parse-as-library \
    -target arm64-apple-macos27.0 -o "$OUT/reply-stream" \
    ../DessauChat/ReplyStream.swift ReplyStreamTests.swift

"$OUT/reply-stream"
