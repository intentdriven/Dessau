---
schema_version: 1
id: "iss-2612302255490557"
slug: "a-failed-pairing-loses-the-key-of-the"
severity: "minor"
category: "bug"
source: "review-followup"
found_during: "review of the certificate check in Dessau Chat"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/Pairing.swift"
remedy: "Make the new key under a tag of its own, and delete the old key and move the tag over only once the new pairing is written."
---

Pairing Dessau Chat with a second server, or anew with the same one, deletes the key of the pairing in force before the new one has worked. If the new pairing then fails, the first server still shows as paired but no longer recognizes this client, which has to pair with it again.
