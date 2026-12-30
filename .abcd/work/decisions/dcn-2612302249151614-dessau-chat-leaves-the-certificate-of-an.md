---
id: dcn-2612302249151614
slug: dessau-chat-leaves-the-certificate-of-an
date: 2026-12-30
door: two-way
risk: low
reverse: "Revert the change to PinningDelegate."
files: ["client/DessauChat/Pairing.swift"]
rule_texts: none
on_auto: true
---
2026-12-30 — Dessau Chat leaves the certificate of an https server it is not paired with to the system's own trust check, and accepts an unknown one only from the address being paired with, while pairing. Someone with a certificate of their own making pairs, or trusts it on the device.
