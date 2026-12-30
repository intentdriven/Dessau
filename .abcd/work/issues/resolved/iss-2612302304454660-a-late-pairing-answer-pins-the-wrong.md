---
schema_version: 1
id: "iss-2612302304454660"
slug: "a-late-pairing-answer-pins-the-wrong"
severity: "major"
category: "security"
source: "review-followup"
found_during: "review of the certificate check in Dessau Chat"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/DessauChat.swift"
remedy: "Take the server's address once when a pairing begins, use it throughout, and give the pairing up if the address has changed by the time the answer or the key arrives."
resolution: "A pairing keeps to the address it began with and is given up when the address changes. Held by TestPairingKeepsToTheServerItBeganWith."
impact: fix
---

Dessau Chat can pin the wrong server's key when the server address changes while a pairing is waiting for its answer. The request goes to the address chosen first, and the pairing is then written for the address in force when the answer arrives. A server that holds back its answer can so have a port of its choosing probed under the name of the server the person has gone back to. If something of its own answers there, that key replaces the right one and the conversations with that server go to it.
