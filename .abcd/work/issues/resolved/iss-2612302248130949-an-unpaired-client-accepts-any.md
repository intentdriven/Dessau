---
schema_version: 1
id: "iss-2612302248130949"
slug: "an-unpaired-client-accepts-any"
severity: "major"
category: "security"
source: "review-followup"
found_during: "review of pull request 211"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/Pairing.swift"
remedy: "Accept an unknown certificate only from the address being paired with, while pairing, and leave every other unpaired https connection to the system's own trust check."
resolution: "An unpaired client accepts only a certificate the device trusts, and pairing takes only the address it pairs with at its word. Checked by client/tests/certificates.sh against stand-in servers."
impact: fix
---

Dessau Chat accepts any certificate from an https address it is not paired with. Something on the same network can answer in the server's place and read the conversation, and the API key if one is entered for that address. A server accepted for a pairing that then fails, or that is forgotten, can also go on being let in over a connection it keeps open, until the app is closed, and a client paired with another server under the same name and port can be led to it that way. Everyday use of a paired server is not affected, and neither is a plain http address, which has no certificate.
