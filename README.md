<div align="center">

  <h1>Dessau</h1>

  <p>Download MLX models on your Mac and serve them to the rest of your network — an OpenAI-compatible endpoint, in a menu-bar app.</p>

  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/status-experimental-orange" alt="Status: experimental">
  <img src="https://img.shields.io/badge/Go-1.25-00ADD8?logo=go&logoColor=white" alt="Go 1.25">
  <a href="https://claude.ai/claude-code"><img src="https://img.shields.io/badge/Built_with-Claude_Code-3B5CE7?logo=anthropic&logoColor=white" alt="Built with Claude Code"></a>
  <br />
  <img src="https://img.shields.io/badge/Apple_Silicon-000000?logo=apple&logoColor=white" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/MLX-Metal-informational" alt="MLX / Metal">

<!-- BEGIN ABCD:release-badge sha256=ebc726275bb1a45de476a3fdc1bb935005a3a1a0dffea76dd74d820c81537ba8 -->
[![Latest release](https://img.shields.io/github/v/release/intentdriven/Dessau)](https://github.com/intentdriven/Dessau/releases/latest)
<!-- END ABCD:release-badge -->

<!-- BEGIN ABCD:build-badge sha256=d7758233746a9215d5181336da703dafa02499331292dfb3d405ce044e6b01e8 -->
[![Build](https://github.com/intentdriven/Dessau/actions/workflows/ci.yml/badge.svg)](https://github.com/intentdriven/Dessau/actions/workflows/ci.yml)
<!-- END ABCD:build-badge -->

<!-- BEGIN ABCD:abcd-badge sha256=6394c5ee7c1df899e0563a2e7fcd5e839196c411eb432a2df07ccc430b419287 -->
[![Managed with abcd](https://img.shields.io/badge/managed%20with-abcd-blue)](https://github.com/intentdriven/abcd)
<!-- END ABCD:abcd-badge -->

</div>

---

**Dessau** turns one Apple Silicon Mac into a shared local-inference server.
Browse and download [MLX](https://github.com/ml-explore/mlx) models from
HuggingFace, and serve them over an OpenAI-compatible API to every other machine
and user account on your network. Anything that talks to ChatGPT can talk to your
Mac — just change the base URL.

It manages its own runtime: on first launch it installs a private Python and MLX
under `~/Library/Application Support/Dessau` and never touches your system
Python. Uninstalling is one command, which takes the firewall entry with it and
leaves the models you downloaded.

<!-- BEGIN ABCD:contents sha256=a0a216248c96bd1f1d62cf7bcfa41e4b5f46c16c0df4df37ba498e163af00f06 -->
- [Status](#status)
- [Features](#features)
- [Install](#install)
- [Build from source](#build-from-source)
- [Using it](#using-it)
- [Security](#security)
- [Layout](#layout)
- [Development](#development)
- [Licence](#licence)
<!-- END ABCD:contents -->

## Status

Experimental. Runs and is tested end-to-end on macOS 27 / Apple Silicon.
Cross-machine LAN use works. The ordinary port is plain HTTP; only the paired-client port carries TLS. Notarised distribution is not included.

## Features

- **Model browser** — search the `mlx-community` org, or type any repository id
  in full to reach a model published under another account; download with live
  progress, resume interrupted transfers.
- **OpenAI-compatible server** — `/v1/chat/completions`, `/v1/completions`,
  `/v1/models`, streaming included. Drop-in for any OpenAI SDK; the two
  fields that would load files a request names, `draft_model` and `adapters`,
  are refused ([reference](docs/request-fields.md)).
- **A program can unload a model it has finished with** — `POST
  /v1/dessau/unload`, for a program on this Mac, a key holder or a paired
  client; a pinned model, or one in use, is refused
  ([reference](docs/unload-reference.md)).
- **Context window published** — the models list gives each model's maximum
  context, so a client can size its prompts instead of discovering the limit
  by failure ([reference](docs/models-list.md)).
- **Model kind published** — each model carries HuggingFace's own pipeline tag
  and tags, recorded when it was downloaded, plus a `chat` flag from a rule you
  set: a chat client can offer only the models that can hold a conversation,
  and a chat request to any other is refused while plain completions still
  reach every model by name
  ([how to](docs/chat-models.md), [reference](docs/models-list.md)).
- **Residency published** — with an API key set, the models list also says which
  models are loaded, how busy each one is and when it was last used, so a client
  picks the warm model instead of triggering a load
  ([reference](docs/models-list.md)).
- **Runs many models** — one process per model, with an LRU memory budget so a
  request for a second model evicts an idle one instead of OOMing the machine.
  The budget is yours to set: give a dedicated Mac most of itself, or a shared
  laptop less ([how to](docs/memory-budget.md)).
- **Pinned models** — the models you rely on stay in memory: never evicted to
  make room, never reaped by the idle timeout
  ([how to](docs/pinning-models.md)).
- **Eviction grace, opt-in** — on a Mac two people share, a model that answered
  a moment ago is not torn out for the next request: that request waits a
  bounded time for something to fall idle, and is told that it waited
  ([how to](docs/eviction-grace.md),
  [why](docs/eviction-grace-explained.md)).
- **Sampling defaults** — one place to say what an omitted `temperature` means
  for the whole machine, with an optional override per model; a request that
  sets its own value still wins.
- **Request statistics, opt-in** — off until you turn it on: a content-free
  record of each request's model, token counts and timings, shown per model in
  the control panel and kept on this Mac. The records are plain text, one line
  of JSON each, kept for as many months and as many megabytes as you say
  ([how to switch it on](docs/request-statistics.md)). The Statistics tab also
  reads those records back as history: tokens per day by model with each
  model's share, how long requests took, the spread of those times, and when
  models were evicted and reloaded
  ([what the views mean](docs/statistics-explained.md)).
- **Self-test, opt-in** — off until you turn it on: while the Mac is idle,
  Dessau loads each of your models in turn, runs the same short set of tests
  against it — load time, prompt reading, generation, and generation under
  concurrent requests — writes one line of figures to a file in your data
  folder, and unloads what it loaded. A request from anyone ends the run at
  once ([how to switch it on](docs/self-test.md), and
  [what is recorded](docs/self-test-reference.md)).
- **Context-window probe, opt-in** — off until you turn it on: while the
  Mac is idle, Dessau measures the largest prompt each model will actually
  take, through its own endpoint, and records it beside the window the model
  declares and the one it serves. A figure one of Dessau's own limits stopped
  is published as a floor, and nothing changes until you adopt it
  ([how to switch it on, and what it costs](docs/context-probe.md)).
- **Model update checks, opt-in** — off until you turn it on: daily, or at
  an interval you choose, Dessau asks HuggingFace whether each model you
  downloaded has a newer version of a file it uses, sending each model's name
  and no token unless the repository refuses a request without one
  ([how to switch it on, and what it sends](docs/model-updates.md)).
- **A log that says why** — Dessau keeps its own log in your account's data
  folder, so the reason behind a refusal a client saw is somewhere you can read
  it even when the app was launched from the Finder and has no terminal to
  print to. Sparse by default, one line per event that mattered; switch it to
  detailed while you are diagnosing something and it adds the figures behind
  each line. Neither level writes a prompt, an answer, a key or the address of
  the client that sent a request ([reference](docs/logging.md)).
- **Network-shared** — bind the LAN, discoverable over Bonjour (the chat client
  lists the servers it finds, each under the name of the Mac it runs on, so
  nobody has to guess an address), optional API key. A mesh VPN reaches it from further away, with the same steps and a
  different address ([how to](docs/mesh-vpn.md)) — or bind that network alone,
  so the local one cannot reach the server at all. Every bind includes this
  Mac, so narrowing one never costs you the control panel
  ([what each choice binds](docs/bind-address.md)).
- **One page that says who can reach the server** — the control panel's Posture
  tab states, as fact rather than warning, who can reach the server and by which
  addresses, what a request has to carry from the network and from this Mac,
  what is announced over Bonjour, what the request log writes down, and what is
  recorded and for how long — and says where Dessau's own view stops ([what each
  line is read from](docs/posture-reference.md)).
- **Answer Discord messages with a model on this Mac** — off unless you turn it
  on. Paste a Discord bot token in Settings and a direct message to that bot, or
  a mention of it in a channel it has been invited to, is answered by one of
  your models: a placeholder appears and fills in as the answer is written, and
  `/model` and `/reset` pick the model and clear the conversation in each
  channel. Dessau connects out to Discord; no port on this Mac is opened to the
  internet and the bind address is untouched. **Messages to the bot and the
  model's answers pass through Discord and are kept under Discord's terms** —
  that is what the switch trades for reaching your models from a phone, and it
  is stated beside the switch as well as here
  ([how to](docs/discord-bridge.md)).
- **It installs, updates, repairs, removes and diagnoses itself** —
  `dessau install` does the provisioning in the foreground and, run again,
  repairs what is missing rather than reinstalling what is not.
  `dessau update` fetches the current release, verifies it against the
  published checksums, swaps it in and reports two facts under two labels —
  the version installed and the version this Mac is serving — saying plainly
  when the second cannot be known rather than printing the first in its place.
  `dessau uninstall` removes the app, the runtime, the settings and the
  firewall entry every hand-written instruction forgets, and leaves the models
  you downloaded with their size and the flag that removes them too.
  `dessau doctor` separates what it verified from what it could only observe
  — the firewall entry is never a verdict — and says outright that Local
  Network Privacy cannot be determined from here, rather than guessing it.
  `dessau config show` prints every setting in force, with the API key, the
  HuggingFace token and the Discord bot token masked ([how to](docs/lifecycle.md),
  [reference](docs/lifecycle-reference.md)).
- **One account serves** — Dessau runs in one macOS account and keeps
  everything in that account's own folder. Other accounts on the same Mac use
  it the way any client does, over `localhost`, with no key and no copy of
  the models ([how to](docs/getting-started.md#9-use-it-from-other-accounts-on-this-mac-optional)).

## Install

One line — installs `DessauServer.app`, the Dessau Server menu-bar app, to
`/Applications`, or to your own `~/Applications` when your account is not an
administrator, allows it through the firewall, and launches it:

```sh
curl -fsSL https://raw.githubusercontent.com/intentdriven/Dessau/main/install.sh | bash
```

That command is a bootstrap and only a bootstrap. It downloads the release,
verifies it against the checksums published beside it, clears the quarantine
attribute, and hands over to `dessau install` inside the bundle it has just
verified — so the script and the binary it calls are always the same build.
The binary does the rest in the foreground, where you can watch it: it places
the application, asks once for the firewall grant, installs the private Python
and MLX runtime with a proportion rather than a spinner, links a `dessau`
command into `~/.local/bin`, and opens the app
([how to](docs/lifecycle.md), [reference](docs/lifecycle-reference.md)).

The server needs administrator rights once, to allow itself through the macOS
firewall so other machines can reach it. It asks through the standard macOS
authentication panel: **this account does not have to be an administrator** —
the panel takes an administrator's name and password, so someone else can enter
theirs. Decline it and the install finishes without the grant, printing the two
commands that make it by hand; the server then answers on this Mac and other
machines see an empty response. The bundle is ad-hoc signed, so its identity
changes with every build and the firewall grant has to be made again on each
update. The chat client needs no administrator rights at all.

That command and a direct download of the current release are also on the
project's page at <https://intentdriven.sh/Dessau>, which is where someone who
is not building from source starts. The page names the release GitHub flags as
latest, lists every file it carries with its size, and links the checksums to
verify a download against; the release run renders it from the release itself,
so no one edits the page to keep it current.

**Requires macOS 27** and **Apple Silicon**, for the server and the chat
client alike. Both bundles declare that minimum, and the installer checks the
version and the architecture before it downloads anything, so a Mac that
cannot run Dessau is turned away rather than half-installed. There is no
build for an older macOS and none for an Intel Mac. Dessau Chat
(`DessauChat.app`), the native chat client, chats with the Mac's own model out
of the box and offers a Dessau Server's models when it finds one on the
network, listed under the name of the Mac it runs on. Installing it downloads
the server's archive too: both bundles are put in place by the `dessau` binary,
because a shell cannot replace an application directory safely.

```sh
curl -fsSL https://raw.githubusercontent.com/intentdriven/Dessau/main/install.sh | bash -s -- client
```

The installer **verifies the download before installing it**: it fetches the
checksums file published on the same GitHub release and refuses anything that
does not match. Every release asset also carries a GitHub build-provenance
attestation binding it to the release workflow run; check it yourself with
[`gh attestation verify`](https://cli.github.com/manual/gh_attestation_verify):

```sh
gh attestation verify DessauServer.app.zip --repo intentdriven/Dessau
```

There is no offline signing key; building from source is the escape hatch. The
binaries are ad-hoc signed, not notarised; because the installer has verified
the download, it clears the Gatekeeper quarantine so it launches without a
prompt. The MLX runtime installs while `dessau install` runs, in the terminal
and with a proportion (a few minutes); a launch from the Finder finishes what
that run could not and shows progress in the control panel. Then you can
download and serve models. New here? See
**[docs/getting-started.md](docs/getting-started.md)**.

## Build from source

```sh
make app         # build DessauServer.app (menu-bar app bundle)
make install     # copy to /Applications and launch it
make run         # or: run headless in the foreground, for development
```

## Using it

Click the menu-bar icon → **Open Control Panel**, or from any OpenAI client:

```python
from openai import OpenAI
client = OpenAI(base_url="http://your-mac.local:11535/v1", api_key="not-needed")
print(client.chat.completions.create(
    model="mlx-community/Qwen3-8B-4bit",
    messages=[{"role": "user", "content": "Hello!"}],
).choices[0].message.content)
```

## Security

By default the server is **reachable by anyone on your network with no API key** —
the control panel warns you while this is so. Set a key in **Settings** to require
`Authorization: Bearer <key>`. Same-machine clients (loopback, including other
user accounts) never need a key. The control panel and its `/api/*` endpoints are
bound to loopback only and are never reachable from the LAN.

The models list's residency fields, which say which models are loaded and how
busy they are, are served to a client on this Mac — loopback, other user
accounts included — whether or not a key is set, and to a client on the network
when a key is set. With no key set, a client on the network still gets every
downloaded model's name and nothing about what this Mac is doing with them —
though it can still time a request to find out. Keeping activity private from
the network means setting the key, not leaving the fields off.

A chat client can instead **pair** with the server, which gives it a key of its
own: it is made on the device, never leaves it, and replaces the API key for
that client. Paired clients use a second port, and the control panel lists each
one with its fingerprint, when it paired and when it was last heard from, with
a button to revoke it. Anything on your network can pair, and reading that list
is how you find out that something did — [what pairing is
worth](docs/pairing-explained.md) says what this protects against and what it
does not, and [how to pair a client](docs/pairing.md) says how. Unpaired
clients keep the ordinary port and the shared key, unchanged.

The server's request log records the method, path, status and duration of a
request, and never the client's network address.

Dessau collects no telemetry: nothing about usage, models, hardware or errors
leaves your Mac, to the project or to anyone else. **Request statistics** is a
local record, off unless you turn it on, holding token counts and timings —
never a prompt, an answer, an API key or a client's address. The boundary is
the Mac rather than your account: the control panel answers anyone who can
reach it on this Mac, so on a Mac several people log into, any of them can
turn the switch on and read what it records
([what is recorded, and who can see it](docs/request-statistics.md)).

Dessau passes a request's prompt on to the model without reading it. The one
exception is **Merge system messages**, a per-model setting that is off unless
you switch it on: for a model you switch it on for, Dessau gathers that
request's system messages into the first one, reads nothing else of the
request, and keeps none of what it reads
([how to switch it on](docs/system-message-merging.md); the rule it runs under
is written down as
[an architecture decision](.abcd/development/decisions/adrs/2609061610102325-the-gateway-may-rewrite-prompt-content-only-to-merge-system.md)).

## Layout

- [`cmd/dessau/`](cmd/dessau/) — menu-bar app + singleton election.
- [`internal/`](internal/) — the engine: `hub` (HuggingFace client + downloader),
  `runtime` (Python/MLX provisioning + process pool), `gateway` (OpenAI + control
  API), `registry`, `discovery`, `bind` and `netshape` (which addresses are
  bound, and which network each sits on), `stats` (request statistics),
  `applog` (the server's own log), `bridge/discord` (the opt-in Discord
  bridge), `config`, `capability`, `ui`, `app`.
- [`docs/`](docs/) — getting-started guide, how-to pages and reference.

Design decisions and the empirical facts behind them: [`DECISIONS.md`](.abcd/development/decisions/DECISIONS.md).

## Development

```sh
make test        # go test -race ./...
make lint        # fmt + vet + test
```

<!-- BEGIN ABCD:links sha256=5d4ef588ac406f071c9c709f91afb19b3026a8f45d8cb1eaed3009d6d16dc19a -->
- [Changelog](CHANGELOG.md)
<!-- END ABCD:links -->

## Licence

<!-- BEGIN ABCD:licence sha256=ed02ca2c7708e306e3cf0bfdc952c85ab0ec4398780f0b7d7ee56e3b6631e50b -->
Licensed under the MIT License; see [LICENSE](LICENSE).
<!-- END ABCD:licence -->

MIT. See [`LICENSE`](LICENSE).
