---
schema_version: 1
id: "iss-2612302312574099"
slug: "a-waiting-pairing-replaces-a-newer-one"
severity: "major"
category: "security"
source: "review-followup"
found_during: "review of the certificate check in Dessau Chat"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/DessauChat.swift"
remedy: "Give up every pairing still waiting when a newer one begins, finishes or is forgotten, and end each request of a pairing at a fixed time."
resolution: "A pairing is finished only while it is the latest, and each of its two requests ends after 30 seconds whatever the server sends. Checked by client/tests/certificates.sh and TestPairingKeepsToTheServerItBeganWith."
impact: fix
---

In Dessau Chat a pairing that is still waiting for its server can finish after a newer one and replace its key, or bring back a pairing the person has forgotten. Its time limit starts over with every byte that arrives, so a server can hold it open for as long as it likes. Something that answered the first attempt in the server's place can so replace the key the person has since compared with the control panel.
