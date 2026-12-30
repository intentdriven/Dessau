#!/bin/bash
# Which certificates the client accepts, checked on the session delegate the app
# itself uses, against stand-in servers on this Mac's loopback address. Two
# throwaway certificates are made here, trusted by nobody and deleted with the
# folder; they are read into memory and never put in a keychain. A test in the
# server's suite runs this when the Swift toolchain is here, and says so loudly
# when it is not.
set -euo pipefail
cd "$(dirname "$0")"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

# The system's own openssl: the archive it writes is one the Security framework
# reads, which a newer one from elsewhere need not be.
for name in one two; do
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=$name.example" \
        -keyout "$OUT/$name.key" -out "$OUT/$name.crt" 2>/dev/null
    /usr/bin/openssl pkcs12 -export -passout pass:test \
        -inkey "$OUT/$name.key" -in "$OUT/$name.crt" -out "$OUT/$name.p12"
done

xcrun swiftc -swift-version 6 -default-isolation MainActor -parse-as-library \
    -target arm64-apple-macos27.0 -o "$OUT/certificates" \
    ../DessauChat/Pairing.swift StandIn.swift CertificateTests.swift

"$OUT/certificates" "$OUT/one.p12" "$OUT/two.p12"
