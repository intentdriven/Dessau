---
schema_version: 1
id: "iss-2612302140281073"
slug: "a-control-panel-test-passes-without-the"
severity: "minor"
category: "tech-debt"
source: "review-followup"
found_during: "review of pull request 212"
origin: researcher-authored
production_mode: hand-written
found_at: "internal/gateway/control_security_test.go"
remedy: "Give the requests in that test a loopback Host and a private peer address, so that the peer address alone decides, and check the reason in the answer."
---

TestControlAPIRejectsNonLoopback does not prove what it says: its requests carry the test library's default Host, example.com, which the control panel refuses whatever the peer address is. No test checks which reason the refusal gives either. The peer check itself, sameMachineConnection, is held by the unload tests.
