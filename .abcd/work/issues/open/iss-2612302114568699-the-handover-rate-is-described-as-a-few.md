---
schema_version: 1
id: "iss-2612302114568699"
slug: "the-handover-rate-is-described-as-a-few"
severity: "nitpick"
category: "documentation"
source: "review-followup"
found_during: "review of pull request 209"
origin: researcher-authored
production_mode: hand-written
found_at: "client/README.md"
remedy: "Write 'at most twenty times a second' in all three places."
---

The text about reply handling in Dessau Chat says that arrived words are handed over a few times a second, but the code hands them over up to twenty times a second. The wording is in client/README.md and in comments in ReplyStream.swift and Backends.swift.
