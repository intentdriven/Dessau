---
schema_version: 1
id: "iss-2612302114550573"
slug: "alternating-chunks-can-freeze-the-chat"
severity: "minor"
category: "bug"
source: "review-followup"
found_during: "review of pull request 209"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/ReplyStream.swift"
remedy: "Gather each handover into at most one thinking piece and one answer piece, keeping a replacing text and the loading notice in order, and add a check to ReplyStreamTests.swift that feeds 200,000 alternating chunks and counts the deliveries."
---

A server that alternates answer and thinking chunks can freeze the Dessau Chat window, and Stop does nothing while it lasts. ReplyBuffer joins only neighbouring chunks of the same kind, so every change of kind leaves a piece of its own waiting, and deliverReply hands the whole backlog over in one loop on the main actor that neither yields nor checks for a stop. A reply may hold 64 MiB, which allows about two million such pieces. It takes a hostile or broken server that the person chose; a model that thinks and then answers does not trigger it. A reviewer worked this out from the code; the freeze has not been reproduced or timed.
