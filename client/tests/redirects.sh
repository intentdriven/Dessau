#!/bin/bash
# That the client never follows a redirect, checked on the session delegate the
# app itself uses, against stand-in servers on this Mac's loopback address.
# Neither file imports any UI, so `swiftc` compiles them with the main beside
# this script and runs the result, under the isolation the app is built with. A
# test in the server's suite runs this when the Swift toolchain is here, and
# says so loudly when it is not.
set -euo pipefail
cd "$(dirname "$0")"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

xcrun swiftc -swift-version 6 -default-isolation MainActor -parse-as-library \
    -target arm64-apple-macos27.0 -o "$OUT/redirects" \
    ../DessauChat/Pairing.swift ../DessauChat/Redirects.swift StandIn.swift RedirectTests.swift

"$OUT/redirects"
