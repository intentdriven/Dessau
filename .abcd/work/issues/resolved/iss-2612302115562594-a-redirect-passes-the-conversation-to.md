---
schema_version: 1
id: "iss-2612302115562594"
slug: "a-redirect-passes-the-conversation-to"
severity: "minor"
category: "security"
source: "review-followup"
found_during: "review of pull request 209"
origin: researcher-authored
production_mode: hand-written
found_at: "client/DessauChat/Backends.swift"
remedy: "Refuse redirects in the session delegate (willPerformHTTPRedirection answering nil), since a Dessau server never needs one, show which address the server pointed to, and test it with a 307 to a second local server."
resolution: "Dessau Chat's session delegate refuses every redirect, and the window names the address the server pointed to. Checked by client/tests/redirects.sh against stand-in servers for 301, 302, 303, 307 and 308."
impact: fix
resolved_by:
  commit: "aa1fe3e47c2e00a5057b5f1ecbc467409d4b3e07"
---

Dessau Chat sends the conversation on to another host when a server answers a chat request with a redirect. Tested on macOS 27 with URLSession and two stand-in servers: after a 307 or 308, the second server received the whole request body. After a 301 or 302 it received no conversation. The API key was never passed on, in any of the 16 redirects tried, because macOS removes the Authorization header. The first server already has the conversation, so a hostile one gains nothing; the harm is that text meant for one trusted server reaches a different one, and nothing on screen says so. The client has no redirect handler, and this is older than pull request 209. For a paired connection the pin should refuse another HTTPS host; that was read in the code, not tested.
