---
schema_version: 1
id: "iss-2612302114558111"
slug: "the-reply-reader-does-not-check-for-a"
severity: "nitpick"
category: "tech-debt"
source: "review-followup"
found_during: "review of pull request 209"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/ReplyStream.swift"
remedy: "Call Task.checkCancellation() in the reader when a line ends."
---

The reply reader in Dessau Chat no longer checks for a stop itself. The loop it replaced checked on every byte; the new one relies on the byte sequence to throw when it is cancelled, and deliverReply cannot return until the reader ends. No failing case was found with URLSession, and the 64 MiB limit bounds it.
