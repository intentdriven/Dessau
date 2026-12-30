---
schema_version: 1
id: "iss-2612302114550989"
slug: "the-stop-check-depends-on-timing"
severity: "nitpick"
category: "tech-debt"
source: "review-followup"
found_during: "review of pull request 209"
origin: researcher-authored
production_mode: hand-written
found_at: "client/tests/ReplyStreamTests.swift"
remedy: "Wait until the second word has been delivered before stopping, instead of sleeping for 400 ms."
---

The stop check in ReplyStreamTests.swift depends on timing. It sends the second word after 50 ms and stops at 400 ms, so on a very busy Mac the word may not have arrived and the check would fail on correct code. The file's header says its lateness checks count instead of timing for that reason. The failure has not been seen.
