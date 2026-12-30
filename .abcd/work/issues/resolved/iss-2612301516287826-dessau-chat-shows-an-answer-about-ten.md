---
schema_version: 1
id: "iss-2612301516287826"
slug: "dessau-chat-shows-an-answer-about-ten"
severity: "major"
category: "bug"
source: "manual-test"
found_during: "running the v0.10.0 apps built from source in a sandbox, 2026-12-30"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/DessauChat.swift"
remedy: "First time the chat's own stream handling against the server log to find where the ten seconds go. If the per-chunk updates are the cause, gather the reasoning chunks and update the message a few times a second instead of once per chunk, with a client test that streams many small reasoning chunks and holds the time to the first answer text."
resolution: "Fixed by 4d969ecb: the client reads a served reply off the main actor and hands the window what has arrived at most twenty times a second. Half the delay was the reading, one byte at a time on the main actor, and half the redrawing the report suspected. Timed on the app's own code against a local server: 800 reasoning chunks in two seconds showed the answer at 3.8 seconds before and 2.0 after. The report's twelve seconds and its model were not reproduced here."
impact: fix
resolved_by:
  commit: "4d969ecba23bd8572f7f091eca5add4e642fae8d"
---

Dessau Chat 0.10.0 shows answers late. With mlx-community/Qwen3-1.7B-4bit and the question "Give me a one-line birthday wish for a gardener.", the server log shows the request finished in about 2 seconds, but the chat window said "Thinking…" for about 12 seconds before showing the answer. Seen three times on an M4 Max, once with no screen recording running. The apps were built from the v0.10.0 source and ran in a sandbox. A possible cause, not confirmed: the window redraws for every small piece of the model's reasoning.

## Grounds

- pursued: we expect the answer to appear as soon as the server finishes, because neither the reading nor the drawing now grows with the number of chunks; wrong if the same question to Qwen3-1.7B-4bit still shows Thinking for seconds after the server log says the request ended.
