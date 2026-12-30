---
schema_version: 1
id: "iss-2612302127549996"
slug: "a-refused-address-is-a-clickable-link"
severity: "nitpick"
category: "ux"
source: "review-followup"
found_during: "review of pull request 211"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/DessauChat.swift"
remedy: "Show the client's own error sentences in the transcript as plain text instead of Markdown."
---

When Dessau Chat refuses a redirect, the address it names in the chat is a clickable link, because errors are shown as Markdown there. A click opens the browser at the address the client has just refused. It sends no conversation and no key.
