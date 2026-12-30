---
schema_version: 1
id: "iss-2612302139378021"
slug: "a-raw-non-ascii-redirect-host-is-named"
severity: "nitpick"
category: "ux"
source: "review-followup"
found_during: "review of pull request 211"
origin: researcher-authored
production_mode: hand-written
remedy: "Use the general sentence, which names no address, when the Location value holds any non-ASCII character, and add that case and http://[cafe]/ to client/tests/RedirectTests.swift."
---

Dessau Chat names a refused redirect's host wrongly when the server sends the Location header with raw non-ASCII letters: macOS hands the header over with each byte read as one character, and the coded name is made from that. Nothing is sent to the address. The rule that a bracketed host must hold a colon also has no test of its own.
