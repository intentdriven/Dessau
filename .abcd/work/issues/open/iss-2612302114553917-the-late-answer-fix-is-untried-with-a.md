---
schema_version: 1
id: "iss-2612302114553917"
slug: "the-late-answer-fix-is-untried-with-a"
severity: "minor"
category: "process"
source: "review-followup"
found_during: "review of pull request 209"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/ReplyStream.swift"
remedy: "Ask the reported question on Qwen3-1.7B-4bit with the release build, record when the server finished and when the answer appeared, and do it before the release is published."
---

Dessau Chat's faster reply handling has not been tried with a real model. Pull request 209 was timed against a stand-in server, and the twelve seconds of the original report (iss-2612301516287826) were never reproduced, so it is not shown that the fix covers what was reported.
