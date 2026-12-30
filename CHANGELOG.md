# Changelog

All notable changes to Dessau are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

A release is a dated heading rolled out of the `[Unreleased]` section in a
reviewed pull request; on merge, the release workflow tags that commit and
publishes the build. Releases before this file existed are listed with their
GitHub release notes.

## [Unreleased]

### Added

- **A model's card names the files a newer version changes.**
  `impact: additive`. When a check finds a newer version, the card under
  **My Models** now lists the files it changes, adds or removes — up to ten,
  then how many more — so Alice can tell a fixed chat template from a new
  set of weights before she clicks **Update**. The names are shown as plain
  text whatever HuggingFace calls them
  ([model updates](docs/model-updates.md#what-the-marks-mean);
  iss-2610042101436222).
- **The Statistics tab shows when a program unloaded a model.**
  `impact: additive`. Dessau recorded each unload a program asked for
  through the model API, with the kind of caller that asked, but the
  control panel counted evictions only, so Alice could not see from the
  panel that Bob's script had unloaded a model. Each model's card now says
  how many times a program unloaded it, beside its evictions and by kind of
  caller — on this Mac, with the API key, or a paired client
  ([request statistics](docs/request-statistics.md#what-is-recorded);
  iss-2610042100405045).
### Changed

- **The idle threshold can be set up to 24 hours.** `impact: additive`. The
  threshold the context probe waits for, `idle_threshold_sec`, stopped at one
  hour, so Alice could not keep idle work to a long quiet spell such as the
  night. It now takes anything from 60 seconds to 86,400 seconds (24 hours),
  in `config.json` and in the **Idle threshold** field under **Settings →
  Context probe** alike; the default is unchanged
  ([context probe](docs/context-probe.md); iss-2610041948272032).
- **The self-test waits for an idle threshold of its own, four hours unless
  set.** `impact: breaking`. The self-test shared `idle_threshold_sec` with
  the context probe, so out of the box it loaded and benchmarked a model five
  minutes after the last request — an ordinary pause in Bob's use of the
  server. It now waits for `self_test_idle_threshold_sec`, 4 hours unless
  set, from 60 seconds to 86,400 (24 hours), in `config.json` and in
  **Self-test idle threshold** under **Settings → Self-test** alike; the
  panel's self-test lines name that threshold. `idle_threshold_sec` is the
  context probe's alone and keeps its five-minute default. A Mac that had
  set `idle_threshold_sec` to hold the self-test back should set the new
  setting too: nothing is carried across
  ([self-test](docs/self-test.md); iss-2610041956214381).

### Fixed

- **Dessau Chat shows a fast model's answer when it is ready.** `impact: fix`.
  A thinking model that streams hundreds of words a second got ahead of the
  chat window, which read every byte and redrew for every word in turn, so
  Bob saw "Thinking…" for seconds after the server had finished. The client
  now reads the stream beside the window and shows what has arrived a few
  times a second (iss-2612301516287826).
- **Dessau Chat no longer follows a server to another address.** `impact: fix`.
  When the server Bob chose answered with a redirect, the client repeated the
  request at the new address, and for two kinds of redirect that included the
  whole conversation, without a word. It now sends nothing there and says so,
  naming the address where it is a plain one, so Bob can decide whether to
  enter it. The API key was not passed on (iss-2612302115562594).
- **Dessau Chat checks an `https` server's certificate when it is not paired.** `impact: fix`.
  The client accepted any certificate from a server it was not paired with, so
  something on Bob's network could answer in the server's place and read the
  conversation, and the API key if one was entered for that address. It now
  accepts only a certificate the device trusts, and says so when it refuses
  one. A server accepted for a pairing that then failed, or that was forgotten,
  is no longer let in on the strength of it; until now it could be, for as long
  as the app stayed open. Everyday use of a paired server was not affected. A
  server with a certificate of its own making has to be paired with, or its
  certificate trusted on the device first (iss-2612302248130949).
- **Dessau Chat pairs only with the server it began pairing with.** `impact: fix`.
  If Bob changed the server address while a pairing was still waiting for an
  answer, the client could save the wrong server's key under the new address,
  and later conversations could go to that server. A pairing left waiting could
  also finish after a newer one and replace its key, even once Bob had compared
  it. Such a pairing is now given up, and none waits longer than 30 seconds for
  an answer (iss-2612302304454660, iss-2612302312574099).
- **A client's request no longer waits behind the tool-call check.** `impact: fix`.
  When Bob's request arrives on a model while Dessau is asking it whether it
  can call tools, the check stops and lets the model go at once, and asks
  again once the model is quiet, so Bob is answered without waiting for the
  check's own answer (iss-2610071035138788).

- **A Discord answer is no longer cut short at a fixed 1,024 tokens, and one
  that reaches its limit says so.** `impact: fix`. The bridge asked every
  model for at most 1,024 tokens whatever window it was served at, so a long
  answer stopped mid-sentence without a word, and a reasoning model could
  spend all of it thinking and be reported as having answered with nothing.
  An answer may now take half the model's served window, the conversation
  sent with it keeping the other half. When the model still stops on length,
  the bot says so in a message of its own after the answer, or, when nothing
  of the answer was written, says that the model reached its length limit
  before it wrote one ([Discord bridge](docs/discord-bridge.md);
  iss-2610041945020793).
### Changed

- **A model runs no more requests at once than its memory is charged for.**
  `impact: breaking`. Each model is charged one served window of attention
  cache per batched request, but its server was handed twice that many
  requests at once, so two long conversations on one model could build twice
  the cache the memory budget had set aside. A model now runs as many
  requests at once as **Settings → Batched requests** says, and the next
  waits its turn: at the default of one, when Alice and Bob ask the same
  model together, Bob's answer starts when Alice's ends. Raise **Batched
  requests** on a Mac that serves several clients at once
  ([getting started](docs/getting-started.md);
  [why there is a memory budget](docs/memory-budget-explained.md);
  iss-2610071035138788).

### Fixed

- **The conversations a model remembers between requests no longer grow
  past its memory charge.** `impact: fix`. A model's server keeps the
  caches of recent prompts so that the next turn of a conversation is not
  read again, and it kept up to ten of them with no limit on their size: a
  model serving Alice's, Bob's and Carol's long conversations could hold
  several windows of cache that the memory budget never counted. What it
  keeps is now held, all together, to one served window of the cache's own
  size. A model whose configuration does not say what its cache costs keeps
  none between requests. Dessau works out the new figure when it starts, so
  a model downloaded earlier gains it at the next start
  ([why there is a memory budget](docs/memory-budget-explained.md);
  iss-2610071035130302).
- **An update that will not load no longer leaves a model without a
  version to serve.** `impact: fix`. Dessau removed the old version of a
  model as soon as the new one passed the checks it makes before starting a
  model, so a new version that passed them and then failed to load left
  Alice with nothing to fall back to until she downloaded an older version
  by hand. The old version now stays aside until the new one has loaded and
  answered a request; if that first load fails, Dessau puts the old version
  back, the next request is answered by it, and the card says the newer
  version did not load. The old version is kept aside across a restart too,
  and goes when the model is removed
  ([model updates](docs/model-updates.md); iss-2610042101430192).
- **A newer version that ships its own code is no longer offered when its
  repository keeps `config.json` in Git LFS.** `impact: fix`. HuggingFace
  hands such a file to its content CDN, which the update check did not read
  from, so the check could not see whether the newer version names a
  `model_file` and marked it as available with **Update** offered; only the
  update's own checks refused it, after the download. The check now reads the
  file from the CDN, held to the hash HuggingFace lists for it and sending
  the CDN no access token, and a version that ships its own code is marked
  **newer version not run**. One whose `config.json` cannot be held to that
  hash is marked **newer version not checked**, and is not offered either
  ([model updates](docs/model-updates.md); iss-2610042101439623).
- **The access token goes to no host but HuggingFace's own, on any redirect
  a download or the update check follows.** `impact: fix`. The update check
  dropped the token on the hop that left HuggingFace's origin but sent it
  again on a hop that came back, so a host along the way could choose a
  request made with Alice's token; a download relied on Go's own rule, which
  keeps the token on a redirect to HuggingFace's host at another port or to a
  subdomain of it. Both now go through one redirect rule: once a redirect
  leaves HuggingFace's origin, no later hop carries the token, and a redirect
  from https to plain http is refused rather than followed
  (iss-2610071200187548, iss-2610071200187920).
- **A refusal from HuggingFace's content CDN is no longer worded as
  HuggingFace refusing the access token.** `impact: fix`. When the update
  check read a `config.json` from the content CDN and the CDN refused it, the
  error advised about the access token in Settings, which the CDN is never
  sent. It now names the content CDN that answered and gives no token advice
  (iss-2610071200183905).
- **The self-test and the context probe no longer start while a client is
  still sending requests that fail.** `impact: fix`. The idle check read each
  loaded model's last request, so a request that never reached a model, or
  one whose model was unloaded or stopped afterwards, did not count. When
  Bob's client kept retrying a stuck model and the model was then unloaded,
  the self-test could start a minute after his last request although the idle
  threshold was an hour, and load models while he was still trying. Every
  client request now counts from the moment it arrives until it ends, however
  it ends ([self-test](docs/self-test.md); iss-2610041945030758).
- **A model loaded just as its tool-call probe found it gone is now asked.**
  `impact: fix`. When Alice's request loaded a model at the moment Dessau's
  tool-call probe found that model not yet held, the probe dropped the model
  and the new load's report with it, so the card read **Tool calls: not
  measured** until the model was next loaded. Dessau now asks the model once
  its turn comes round again
  ([context probe](docs/context-probe.md#whether-the-model-calls-tools);
  iss-2610032231045098).
- **A request whose body is not valid UTF-8 is refused with a 400 instead of
  failing with a 502.** `impact: fix`. Dessau passed such a body on to the
  model server unchanged, which failed to decode it and dropped the
  connection, so Carol's client was told only that the gateway had a bad
  answer from upstream. The body is now checked to be valid UTF-8 before
  anything else is asked of it, and refused with
  `request body is not valid UTF-8`; text in any script, emoji included, is
  passed on as before. The check reads the body's encoding, not what any field
  says, and keeps nothing
  ([request fields](docs/request-fields.md#a-body-that-is-not-valid-utf-8);
  iss-2610042036094209).
- **A model you pin just as the self-test or the context probe unloads it
  now stays loaded.** `impact: fix`. Both checked the pin and then stopped
  the model as two separate steps, so a pin saved in the instant between them
  was overridden: the model was unloaded and left pinned but not in memory.
  The pin is now checked in the same step as the stop, so a pin saved before
  the stop always keeps the model loaded
  ([self-test](docs/self-test.md); iss-2610042033419572).
- **A decision model is never marked "newer version awaiting review".**
  `impact: fix`. The update check marked a decision model's newer version
  that no Dessau release had reviewed as awaiting review, although the
  update check was announced as never marking a decision model. Such a
  version now carries no mark and no **Update**, as a model with nothing
  newer does; a decision model is still offered, and fetched at, only a
  version a Dessau release has reviewed. A record left over with the old
  mark is dropped when Dessau starts, and the next check writes it again
  (iss-2610042101436891).
- **A machine on the network can no longer hold an unlimited number of
  connections open.** `impact: fix`. Neither port Dessau answers on, nor the
  pairing call, limited how many connections a peer could keep open at once,
  so a machine that reconnected in a loop could hold a socket and a goroutine
  per attempt for as long as it kept trying. Each address and port Dessau
  listens on now holds at most 512 open connections, and at most 32 from any
  one client address; a connection over
  either limit is closed as it arrives, before anything is read from it.
  Connections from this Mac count towards the 512 only, so the control panel
  is never locked out by a busy local client
  ([bind address](docs/bind-address.md#how-many-connections-each-address-may-hold);
  iss-2609190254516275).

## [0.10.0] - 2026-10-04

### Added

- **The models list says which models are builds of one model.**
  `impact: additive`. When Alice has a 4-bit and an 8-bit build of one
  model, each `/v1/models` entry keeps its own `id` and carries `build_of`,
  the model HuggingFace's own `base_model:quantized:` label names as their
  origin, beside `quantization_bits` (read from the model's own
  configuration) and `size_bytes`. Nothing is read from a repository's name,
  and a `build_of` value is not itself a name a request may use unless it
  names a model the server serves
  ([reference](docs/models-list.md#builds-of-one-model);
  itd-2610030932551549).
- **Dessau can check the models you downloaded for newer versions.**
  `impact: additive`. Off until you turn it on under **Settings → Model
  updates** (`update_check_enabled`), daily or every 1 to 720 hours
  (`update_check_interval_hours`). A check sends HuggingFace each model's
  name and no access token unless the repository refuses a request without
  one, compares only the files a model server reads — a README edit is not a
  newer version — and records whether a newer version exists or ships its
  own code; the model's card says which, with **Update** where there is a
  version Dessau would run. Turning checks off stops a check already running. When HuggingFace cannot
  be reached, what was recorded stays as it was and one line is logged
  ([how to](docs/model-updates.md); itd-2610030857275099).
- **A program can ask Dessau to unload a model it has finished with.**
  `impact: additive`. `POST /v1/dessau/unload` with `{"model": "<id>"}`
  unloads a loaded model that is not pinned, not in use or loading, and not
  inside its eviction grace, for a program on this Mac, a key holder or a
  paired client; everything else is refused at once, and a caller the
  server does not trust learns nothing about what is loaded. Nothing under
  `/v1` deletes a model ([reference](docs/unload-reference.md);
  itd-2610031024247803, adr-2610031153127219).
- **The operator can turn off unloading from a program, and an unload says
  who asked.** `impact: additive`. **Settings → Unloading from a program**
  (`api_unload_off`; absent means on) refuses `POST /v1/dessau/unload` for
  every caller and leaves the panel's **Unload** as it was. An unload through
  the route is recorded in the statistics and the log as `released`, with the
  kind of caller — a program on this Mac, a program elsewhere with the API
  key, or a paired client — and never the key; the log alone names a paired
  client, by its paired name and key fingerprint. The
  unloading page also documents the control panel's own load and unload
  routes for a script on this Mac ([reference](docs/unload-reference.md);
  itd-2610031024247803).

### Changed

- **Unload cancels a context-probe measurement it interrupts.** `impact: fix`.
  An operator's **Unload** of a model the context probe was measuring paused
  the run, and the probe loaded the model straight back at the next idle
  minute. It now cancels that measurement: the model stays unloaded, the card
  says the probe was incomplete, and **Measure now** runs it again
  ([context probe](docs/context-probe.md); iss-2610031818057157).
- **A chat request to a model that cannot chat is refused, and the panel
  no longer offers to load one.** `impact: breaking`. A model `/v1/models`
  marks `"chat": false` — a speech, OCR or decision model, or a base model
  the chat rule leaves out — was started as a chat server when a chat request
  or the panel's **Load** named it: it answered nonsense, and its window could
  evict a model someone was using. `/v1/chat/completions`, the Discord bridge
  and the panel's load route now refuse it before anything is loaded, the
  card shows no **Load** or **Measure now**, and the idle self-test leaves it
  alone; `/v1/completions` still serves every model
  ([models list](docs/models-list.md#the-chat-flag); iss-2610031010371709).

- **The model runtime moves to mlx-lm 0.32.0.** `impact: breaking`. The
  private runtime is mlx-lm 0.32.0 on MLX 0.32.3, with mlx-vlm 0.7.4 and the
  packages it declares, every one hash-locked as before; the first start after
  the update installs it in place of the old one (about 80 MB more to
  download). A model's measured window and tool-call check are taken again
  under the new runtime. No OpenTelemetry setting in the environment Dessau
  starts from reaches the runtime. A maximum completion tokens of 0 is no
  longer a setting — the panel refuses it and a hand-edited `config.json`
  drops it — and a request asking for an empty answer, or whose `stop` is
  not text, is refused with `400`: the model server fails on either, and on a
  model serving batched requests stops answering anyone until it is restarted
  ([request fields](docs/request-fields.md#an-empty-answer-budget);
  itd-2610030656210408).

- **Downloading a model you already have no longer takes it out of service,
  and can no longer leave it half one version and half the next.**
  `impact: fix`. The newer version is fetched beside the one being served,
  every file checked against HuggingFace's hash for it, and swapped in only
  once it has checked out and the requests the model was answering have
  finished; any failure leaves the old version serving, unchanged. Before,
  the model was marked as downloading for the whole re-download, and a file
  of the same size from the old version was kept unchecked while a file the
  new version dropped was never removed (iss-2610030913179523;
  [how it works](docs/model-updates.md)).
- **A download fetches every file at one commit, and Dessau records which.**
  `impact: additive`. A download first asks HuggingFace for the
  repository's current commit, then lists and fetches every file at that
  commit rather than at `main`, so a commit that lands on the Hub while
  Alice's download is running can no longer leave her with a model that is
  half one version and half the next. The registry records the commit and
  each downloaded file's hash as the Hub listed it; a model downloaded
  before this, or found on disk by a rescan, is "version unknown". This is
  the groundwork for checking downloaded models for newer versions
  (itd-2610030857275099).

- **A request carrying `draft_model` or `adapters` is refused.**
  `impact: breaking`. Security. The model server reads both as an
  instruction to load files from a path the request gives — a second model
  for speculative decoding, or adapter weights, with the served model
  reloaded to apply them — and a model it loads that way can name a Python
  file of its own that loading runs. Dessau checks the model it loads before
  the model server starts, and could not check one a request named. A
  request on `/v1/chat/completions` or `/v1/completions` whose top level
  carries either field, with any value, `null` included, is now answered
  with a 400 naming the field — for example `"draft_model" is not accepted:
  Dessau does not load a second model for a request` — before any model is
  loaded or evicted, and the model server never receives it. No sampling
  parameter is affected. See
  [Fields a completion request may not carry](docs/request-fields.md).
- **A server loads only a model whose folder and `config.json` belong to the
  account running it.** `impact: breaking`. Security. Any other model is
  refused before any process starts, and its card says why: "this model's
  files belong to another account, which Dessau does not load". A model
  downloaded through the control panel, by whoever asked, belongs to the
  serving account. A model folder copied in from another account does not;
  download it again from the serving account.

### Removed

- **Shared-cache mode is gone: Dessau serves from one macOS account.**
  `impact: breaking`. `make install-shared` is removed, and Dessau neither reads
  nor serves anything from the machine-wide folder under `/Users/Shared`: a
  model is served only from the serving account's own models folder, and at
  start-up any model the index still records elsewhere is dropped from the
  list when the serving account's models folder is there and holds no copy of
  it, and is otherwise re-pointed at its place in that folder — never served
  from where the index recorded it. Dessau keeps everything —
  models, settings, logs, statistics and its private runtime — in the serving
  account's own `~/Library/Application Support/Dessau` (or wherever
  `DESSAU_ROOT` points, as before). Other accounts on the same Mac use the
  server the way any client does, at `http://localhost:11535/v1`, with no key
  and no copy of the models; they do not launch Dessau Server themselves.
  Nothing is migrated. If you used the shared cache: choose the account that
  serves, start Dessau there, download your models again from its control
  panel (settings saved in another account's folder are not read), and remove
  the old folder under `/Users/Shared` once nobody needs it. `dessau
  uninstall` acts on this account's own folder only.

### Fixed

- **One unanswered Discord message no longer leaves the channel stuck on
  Gemma- and Mistral-style models.** `impact: fix`. A message the model
  refused before writing anything, or answered with nothing, stayed in the
  conversation unanswered, so the channel's next message sent two of the
  person's turns in a row. Models whose chat template insists the person and
  the model take turns raised an error on that, and every later message in
  the channel failed the same way until `/reset`. The history sent now leaves
  out a message that was never answered and keeps the newest
  ([Discord bridge](docs/discord-bridge.md); iss-2610042030092101).
- **A very long Discord message is cut to fit a small window whatever it is
  written in.** `impact: fix`. When one message was too long for the model's
  window on its own, the bridge kept its end by counting characters, not the
  bytes the request is judged by. A message of emoji, or of `<`, `>`, `&` or
  control characters, could still be over the window, and the person was told
  the conversation was too long. The end of the message is now measured as it
  is sent, so it always fits, and a message of plain text keeps more of what
  was typed ([Discord bridge](docs/discord-bridge.md); iss-2610042030098334).
- **A long Discord conversation no longer fails on Gemma- and Mistral-style
  models.** `impact: fix`. When the bridge shortened a conversation, the
  oldest turn it kept could be the model's own answer, and models whose chat
  template insists the history opens on the person raised an error, so the
  channel's next message failed. Past sixteen exchanges in one channel, it
  could happen on every message. The history sent now always opens on something
  somebody said, and still ends on their newest message
  ([Discord bridge](docs/discord-bridge.md); iss-2610032306154631).
- **The self-test no longer unloads a model you pinned while it ran.**
  `impact: fix`. When the self-test loaded a model to measure it, it unloaded
  the model at the end of the run even if you had pinned it in the meantime,
  leaving it pinned but not in memory. A model pinned during the run now stays
  loaded and pinned ([self-test](docs/self-test.md); iss-2610032241098944).
- **A paused context measurement no longer records a window the model is
  not served at.** `impact: fix`. A measurement that paused
  for a request or a pin resumed from the steps it had taken under the
  settings in force when it began, so after the served window was lowered it
  could record a window above the one the model is now served at, and mark
  it current. A paused measurement now starts again when the runtime, the
  memory budget, the decode concurrency or the served window has changed
  since it began, and one whose settings change while it runs records
  nothing and is taken again ([how to](docs/context-probe.md);
  iss-2610032241096901).
  loaded and pinned. The self-test also no longer loads a pinned model that is
  not in memory, as after a restart: it measures a pinned model only while the
  model is already loaded, and leaves it there
  ([self-test](docs/self-test.md); iss-2610032241098944).
  since it began. One whose settings change while it runs records nothing,
  and the model is measured again unless the figure saved before is current
  again under the settings in force (after **Measure now**, it is measured
  again regardless). A figure whose settings change just as it is recorded
  is marked stale rather than current, and the largest size a measurement
  tries is taken from the same settings it is recorded under
  ([how to](docs/context-probe.md); iss-2610032241096901).
- **Changing the memory budget marks a context measurement stale at once.**
  `impact: fix`. A save that changed the memory budget judged each
  measurement against the budget in force before the save. A model whose
  automatic served window follows the budget still read stale, for its
  served window; but for a model with a served window set by hand, with no
  per-token memory charge, or whose automatic window stops at the size it
  declares, a figure taken under the old budget kept reading current, and
  could still be adopted, until Dessau restarted. The measurements are now
  judged once the new budget is in force. The same change lifts a model's
  **did not load** mark as soon as a save changes the memory budget, as the
  guide says it does; before, the mark stood until Dessau restarted
  ([how to](docs/context-probe.md); iss-2610042040451551).
- **A failed update is on the model's card as soon as the update stops.**
  `impact: fix`. The reason was written a moment after the update stopped
  counting as a download, so the panel could draw the card in between with
  nothing said about the failure until its next refresh
  (iss-2610040756460648).
- **An empty prompt no longer leaves a model unable to answer anyone.**
  `impact: breaking`. One `/v1/completions` request with an empty prompt left
  the model server running but answering nothing, so every later request to
  that model waited without an answer until the model was unloaded.
  Such a request is now refused with **400**: a `prompt` that is empty, only
  whitespace or an empty array, and a chat request whose `messages` is an
  empty array. Dessau reads only whether they are empty, and keeps nothing
  ([reference](docs/request-fields.md#nothing-to-answer);
  adr-2610040749545010; iss-2610031758029994).
- **A prompt that is a list no longer leaves a model unable to answer
  anyone.** `impact: breaking`. A `/v1/completions` request whose `prompt`
  was an array of strings, such as `["hi"]` or `[""]`, froze the model server
  as an empty prompt did. A `prompt` that is not a string — an array of any
  kind, a number, an object, a boolean or `null` — is now refused with
  **400** and `"prompt" must be a string`. None of these produced an answer
  before: an array of token ids was already refused by the model server.
  Dessau reads only whether the prompt is a string, never what an array
  holds, and keeps nothing
  ([reference](docs/request-fields.md#nothing-to-answer);
  adr-2610042021365934; iss-2610040805353721).
- **The Discord bridge holds at most 8 MiB of conversation.**
  `impact: fix`. Its limits were counted in characters and channels, so
  anyone who could reach the bot could make it hold half a gigabyte of text
  for as long as the bridge was on. A turn is now bounded in bytes (16 KiB,
  which every message Discord delivers fits), the bridge keeps 64
  conversations of 32 turns rather than 256 of 64, and all of them share one
  8 MiB budget, with the oldest turns going first
  ([Discord bridge](docs/discord-bridge.md); iss-2609190312188937).
- **The Discord bot shows as typing while a message waits its turn.**
  `impact: fix`. The indicator went up only when one of the bridge's two
  answering slots took the message, so a message sent while both were busy
  showed nothing until one freed. It now goes up when the message is taken,
  and stays up while it waits ([Discord bridge](docs/discord-bridge.md);
  iss-2609190242078205).
- **Saving the settings restarts a Discord bridge that Discord stopped.**
  `impact: fix`. After Discord closed the connection for good, saving the
  same switch and token did nothing, because the bridge still counted as
  running under them, and the only way to try again was to switch the bridge
  off and on. The save is now the restart
  ([Discord bridge](docs/discord-bridge.md); iss-2609190312326963).
- **The context probe no longer unloads a pinned model.** `impact: fix`.
  The probe unloads the model it measures before every step, and that unload
  ignored pins, so measuring a pinned model took it out of memory. A pinned
  model is now never picked, **Measure now** on its card says why, and a model
  pinned mid-measurement has its measurement stopped at the next step, keeping
  what it has verified
  ([context probe](docs/context-probe.md#which-models-it-measures);
  iss-2609211754251373).
- **The tool-call probe no longer waits on a load somebody else started.**
  `impact: fix`. The probe only ever uses a model that is already loaded;
  when it arrived while another request was loading that model, it waited
  out the whole load, up to the start-up timeout, instead of passing the
  model by. It now passes it by at once, and the load goes on for the
  request that started it (iss-2609202010357676).
- **Merge system messages applies whichever way the model's id is spelled.**
  `impact: fix`. The gateway, the Discord bridge and the panel's box read the
  setting by the model's exact id, so a setting kept under another spelling,
  such as `ORG/Model` against `org/model`, could be missed and the messages
  sent unmerged. Dessau moves saved settings onto the registry's spelling, so
  this was rare. The setting is now read folded, like every other per-model
  setting ([system-message merging](docs/system-message-merging.md);
  iss-2609201015464436).
- **Ticking a model's transcript box takes it off the debug-logging list.**
  `impact: fix`. The panel and the transcript page said so, but a save left an
  arming made before the box was ticked in place, so the model still launched
  at debug and wrote every prompt and answer to its log. A save that marks a
  model as keeping no transcript now disarms it ([transcript](docs/transcript.md);
  iss-2610032212269524).
- **A start keeps an old version left aside whenever the rescan would refuse
  the model's folder.** `impact: fix`. The start judged the folder with a
  looser check than the rescan's, so a folder holding a part file from an
  unfinished download could pass it and the copy left aside be removed. It
  now uses the rescan's own check (iss-2610031807030740).
- **A model server that can no longer generate is restarted.** `impact: fix`.
  The pinned mlx-lm answers every request from one generation thread, and a
  request value that raises there kills it for every client while the process
  stays up, so every later request to that model failed until someone
  restarted Dessau. The pool now asks each loaded model server's `/health`
  every ten seconds and stops one that answers `503` as crashed; the next
  request starts it again ([models list](docs/models-list.md);
  iss-2610031444343397).
- **Sampling values the model server would fail on are refused.**
  `impact: breaking`. An audit of mlx-lm 0.32.0 found values that pass its own checks
  and then stop the model answering anyone: an `xtc_threshold` above 0.5, a
  `top_k` at or above the vocabulary, numbers too large to hold, a stop string
  with a lone surrogate, and `chat_template_kwargs` that set the template
  call's own arguments. Each is refused with `400` before anything is loaded,
  within bounds far beyond any useful value, on the network and the bridge
  alike. `logit_bias` is refused outright for now: its token ids reach an
  unchecked write into the model's scores, and Dessau cannot yet hold them to
  the model's vocabulary. A `max_tokens` too large to hold now counts against
  the served window instead of skipping it
  ([request fields](docs/request-fields.md#sampling-values-the-model-server-would-fail-on)).
- **A failed update says why on the model's card.** `impact: fix`. An update
  that failed was only logged: the progress bar went and the card offered
  **Update** again with no word of why. The card's version line now says
  which of five things stopped it — a file that did not download or match its
  hash, no room on the disk, a version that did not pass the checks made
  before a model starts, a model still answering requests when the wait ran
  out, or a version Dessau does not run — until an update succeeds. The
  registry records the class (`update_failed`), never the error's text
  ([how-to](docs/model-updates.md); iss-2610031320392078).
- **A link re-planted in the staging folder during an update no longer
  reaches the served model.** `impact: fix`. A program running under the
  same account that replaced the staging folder's org folder with a link to
  the model's own org folder, while a new version downloaded, made the failed
  update's clean-up remove the served model's whole folder. Every removal
  under the staging folder, and both of the swap's renames, now go through
  the folders Dessau checked and opened rather than through their names, and
  each rename is checked to have moved the directory it meant to; one that
  did not is undone and the update abandoned. A start keeps an old version
  left aside that it cannot put back, rather than removing it with the rest
  of the staging folder (iss-2610031324593822).
- **An update lands on a model in steady use.** `impact: fix`. The swap
  waited up to two minutes for the model to fall idle, and under overlapping
  requests it never did, so the update was abandoned and its download thrown
  away. While the swap waits, a new request for that model is now refused
  with `503`, saying it is being updated, so the requests in flight finish and
  the swap goes ahead ([model updates](docs/model-updates.md);
  iss-2610031317470004).
- **An update no longer fails while the runtime is still being installed.**
  `impact: fix`. A newer version was held to the whole check a model has
  before it starts, which needs the runtime, so on a fresh install every
  update failed until provisioning finished. Without the runtime, the new
  version's own files are checked — a version that ships its own code is
  still refused — and the full check runs when the model starts
  ([model updates](docs/model-updates.md); iss-2610031317475284).

- **The panel's memory line says what is reserved, in the units it
  measures.** `impact: fix`. The line at the head of **My Models** called the
  sum of each loaded model's charge "resident", and the default window is
  worked out to fill the budget, so Alice's one 16.6 GiB model read as the
  whole 76.8 of 76.8 budget resident while far less memory was in use. It now
  reads `memory budget: 76.8 GiB of 76.8 GiB reserved by 1 model in memory
  (weights 16.6 GiB)`. The panel's sizes were worked out in units of 1,024
  and labelled GB, MB and KB; they are now labelled GiB, MiB and KiB
  (iss-2610031010360026).
- **A hybrid model whose layer pattern is written as a list is charged
  for its attention layers alone.** `impact: fix`. Dessau read
  `hybrid_override_pattern` only as a string, so a configuration writing it
  as a list, as mlx-lm types it, was charged for every layer
  (iss-2610031018231170).
- **A repository HuggingFace refuses is no longer always called gated.**
  `impact: fix`. HuggingFace answers a request without a token for a
  repository that does not exist exactly as it answers one for a gated
  repository, and Dessau said every such refusal "may be gated; add an
  access token", sending Alice to add a token that could not help when her
  model had been deleted or renamed. A refusal without a token now says the
  repository is missing, private or gated; one with a token says the token
  was refused (iss-2610030913177383).
- **A hybrid model that lists its layer kinds by name now leaves room for
  others beside it.** `impact: fix`. Dessau charges a model's memory per
  token of its window from the layers its configuration says keep a cache,
  and it did not read the `layers_block_type` list Nemotron-3.5-Lightning
  uses to name them, so it charged all 52 of that model's layers rather than
  its 6 attention layers — almost nine times what it costs. On a 128 GB Mac
  at the default budget and four batched requests, Alice's Nemotron was
  served at 57,384 tokens and its charge filled the whole budget, so nothing
  else would load beside it. It is now served at its whole 262,144-token
  window with about 27 GB of the budget left over, and at the default single
  batched request with about 49 GB left (iss-2610031010368266).
- **A reply to a request that names no maximum is no longer cut off at 512
  tokens.** `impact: fix`. The model server answers a request with no
  `max_tokens` (or `max_completion_tokens`) at the length it was started
  with, and Dessau started it with none, so it used its own 512: Alice asked
  for a long answer and got the first 512 tokens of it. With **Maximum
  completion tokens** blank, each model now starts with the window it is
  served at as that length — `served_context` in the models list, at most
  1048576 — and the panel's placeholder and the sampling reference say so. A
  figure of the operator's still wins, and a request's own `max_tokens` still
  wins over both; nothing is added to a request on its way to the model. Two
  things stay true and are documented: the model server does not take the
  prompt off that length, so a long prompt with no maximum can use more
  memory than its window is charged for; and the length is fixed when the
  model starts, so a default window that moves with the budget or the
  batched requests reaches it at the model's next load. A model whose
  configuration declares no window keeps the model server's 512
  (iss-2610030652514762).
- **A long answer asked for without streaming is no longer cut off with a
  504.** `impact: fix`. The model server sends nothing of an unstreamed
  answer until the whole of it is written, so Dessau's wait for the model
  server to start answering — at least ten minutes — was timing the answer
  too: Bob asked a reasoning model for a long answer without streaming and
  got a `504` that blamed the prompt and pointed at a Settings control that
  does not exist, while the model server went on writing the answer for
  nobody and slowed his retry. Dessau now asks the model server for a stream
  and returns the answer as the one JSON object the request asked for, field
  for field. The wait ends once the model server starts answering, a client
  that hangs up stops the answer being generated, an answer the model server
  stops part-way through is a `502` rather than part of an object, and one
  larger than 64 MiB is a `502` that says to ask for it streamed. A request
  asking for `logprobs` or `top_logprobs` is still answered unstreamed,
  because the model server returns those only there. The `504` now says the
  model server did not start answering in time and names
  `upstream_header_timeout_sec` in `config.json`, where the wait is set
  (iss-2610030919536329).

- **Dessau no longer loads a model whose `config.json` names code of its
  own.** `impact: fix`. Security. A repository can ship a Python file of its
  own and name it in the `model_file` field of its `config.json`; the model
  server imports and runs that file, under the account serving Dessau, the
  moment the model loads, so downloading a hostile repository was enough to
  run its code. A model whose `config.json` names a `model_file` is now
  refused before any process starts — for a client's request, a preload, the
  context probe and the self-test alike — and its card says why: "this model
  ships its own code, which Dessau does not run". A client on this Mac, or
  one holding the API key, is told the same reason; the probe and the
  self-test leave the model alone. The files are still downloaded and
  nothing in them is run. A `config.json` that is present but cannot be
  read as JSON is refused too, since the model server's parser accepts some
  of what Dessau's does not, and so is a model with no `config.json`, which
  the model server cannot load anyway.
  the model server cannot load anyway. One case is not closed: with the
  shared cache, an account that owns a folder above a model's own folder can
  swap the model's folder in the seconds between Dessau's check and the
  model server's start.
- **Only the account running Dessau can reach its model servers.**
  `impact: fix`. Security. Each model server listened on a port on this
  Mac that every account on it could reach, around Dessau and its checks,
  and a model server does what the request in front of it asks. Each one
  now listens on a private socket, in a folder only the account running
  Dessau can open, and has no network port at all; Dessau reaches it there
  and nothing else can. It is started through a small launcher of Dessau's
  own, which also answers every request with the model Dessau loaded and
  refuses `draft_model` and `adapters`, as the gateway does. Clients are
  unaffected: they talk to Dessau's own port, as before. The control panel's
  list of loaded models no longer carries a port for each one. A program
  already running as the account that runs Dessau can still reach the
  socket, as it could reach anything else that account owns
  (iss-2610030846581757).

## [0.9.3] - 2026-09-21

### Added

- **A model can be marked as one that keeps no transcript.**
  `impact: additive`. Settings gains a **Transcript** group with one box per model. The
  mark is a per-model setting (`no_transcript` under `models` in
  `config.json`), off by default, matched whichever way the repository id is
  spelled, and settable on a model that is not downloaded yet, so it bites
  from the first request that model ever serves. A marked model is not offered
  over the Discord bridge — `/model` leaves it out, naming it is refused with
  the reason, and a channel already on it is refused at its next message — and
  arming per-model debug logging on it is refused, with both controls saying
  so before anyone tries. Every models-list entry now carries `recording`, to
  every client with or without a key, saying whether a conversation with that
  model is written down; Dessau keeps no transcript, so it is `false` for
  every model, and Dessau Chat's picker and the control panel's model cards
  show it as an icon labelled in words before the model is chosen.
- **A settings save merges the per-model map field by field.** The save
  used to replace the whole map with what the form sent, so a per-model
  setting written into `config.json` by hand after the panel loaded — a pin,
  a window, an exception — was dropped in silence by the next unrelated
  save. It is now kept unless the form posted that field for that model, for
  every per-model setting; a save of an untouched form is still accepted,
  and a cross-field refusal still names a field the save changed.

### Fixed

- **A model the server cannot load no longer holds every chat request off
  for hours.** `impact: fix`. On a server with the context probe switched
  on, the probe picked a model the runtime has no support for — an OCR
  model, which the models list already said was not a chat model — and
  loaded it thirty-two times over six hours, each time waiting the whole
  ten-minute readiness timeout while the model's charge filled the memory
  budget, so every request Alice sent was refused for want of memory.
  Three things change. The probe measures only models the server offers to
  chat, and **Measure now** on any other says so. A load the model server
  has already given up on — its own log says the model type is not
  supported, or a module is missing — fails in seconds with that reason,
  not after ten minutes; a model that failed to load is marked on its card
  ("did not load", with the reason) and is left alone by the probe and the
  self-test, and a request for it is refused at once with the reason, until
  the runtime, the memory budget or its served window changes, or Alice
  presses **Load** or **Measure now** to try it again (a mark that is only
  Dessau's own timeout also goes at the next restart). And when a request
  is refused for want of memory while the server's own idle work holds it,
  the refusal says so to a client on this Mac or one holding the API key —
  which model, which job, for how long, and that **Unload** on its card
  releases it — which it now does even while the job's own request is in
  flight, where it used to answer that the model was busy — and the card
  says "loading for the context probe" rather than "loaded". A stranger on
  the network is still told nothing.

## [0.9.2] - 2026-09-21

### Added

- **Debug logging for one model, for one run.** `impact: additive`. A model's
  card in the control panel gains **Debug logging**, a two-click action that
  arms that one model so its next start runs the model server at its debug
  level. From that start until the start after it, the model server's own log
  holds every request sent to it and every answer it produced — the prompts
  and the completions, whoever sent them, and the requests Dessau's own probes
  and self-test send — so an operator can see what a client is actually
  sending when a model answers strangely. Arming changes nothing about the
  run going on now; unloading the model starts the logged run, and the run
  after that is back at INFO. The card shows "debug armed" while the mark
  waits and "logging at debug" while the run is on, the Posture tab names the
  model while either is true, and the paragraph at the control says in plain
  words what is written. The armed run's log stops at 64 MB rather than
  filling the disk, and every model server start now keeps the previous run's
  log as `<org>@<name>.previous.log` instead of emptying the file, so the
  restart that ends the mode leaves the evidence to read. It is per model,
  never on by default, never reached from the statistics switch or
  `log_level`, and a model that keeps no transcript refuses it; deleting the
  model drops its mark, so a copy downloaded later under the same id is
  not armed; nothing is
  sent anywhere, and clients are not told. The control plane serves it as
  `POST /api/models/debug-log`, and the state snapshot carries `debug_armed`
  and each resident entry's `debug_log`. No setting is added and
  `config.json` is unchanged. adr-2609201008477513 records the exception this
  makes to the telemetry decision.

## [0.9.1] - 2026-09-21

### Fixed

- **A model found in the shared cache can be talked to.** `impact: fix`. A
  model adopted from disk rather than downloaded — every model a second
  account on the Mac sees in the shared cache — carried no HuggingFace
  pipeline tag and no tags, so the chat rule marked every one of them
  `chat: false` and Dessau Chat offered none. The model's own files now
  answer when the Hub's words are absent: a model with a chat template in
  its `tokenizer_config.json`, or a `chat_template.jinja` beside it, counts
  as able to chat, and the models list carries that fact as `chat_template`.
  The rule decides exactly as before for a model the Hub has words for, and
  the missing words are fetched from the Hub in the background after each
  start, one model at a time, so the rule takes over as they arrive. No
  setting changes.

## [0.9.0] - 2026-09-20

### Changed

- **One batched request by default.** `impact: breaking`. The default decode
  concurrency is 1, so that a model with no served context of its own is
  served at the largest window the memory budget allows: each batched request
  holds its own attention cache, and the default window is what the budget has
  room for per request — on a 128 GB Mac, over 100,000 tokens for the
  long-context models at one request and a quarter of that at four. A
  `config.json` that says 4 keeps 4: a change of default never rewrites a
  saved value. Raise **Settings → Batched requests** on a Mac that serves
  several clients at once; it reaches the model servers at the next start.

### Fixed

- **A fresh install serves the models it downloaded.** `impact: fix`. A model
  with no served context of its own is served at the largest window that fits
  the memory budget at the batched requests in force — up to the window the
  model declares, and never below 4,096 tokens — instead of at its declared
  window, which for every current long-context model costs more cache than any
  Mac holds at the default concurrency, so a fresh install refused every model
  it had. The window is derived, never written to `config.json`, and follows
  the budget and the concurrency as they change; a model that does not fit
  even at 4,096 tokens is refused as before, with the message that names what
  to change. An explicit served context is honoured exactly as it was. The
  models list carries the window in force as `served_context` and says whether
  it is the default in `served_context_default`; the model's card and the
  Served context field show the derived figure and what it fits. The warning
  for a budget too small for the smallest model names the served window, the
  batched requests and a smaller quantisation as the things to change, rather
  than the budget alone.

## [0.8.1] - 2026-09-20

### Added

- **Dessau Server knows which models call tools, and tells every client.**
  `impact: additive`. The models list carries `tool_calling` on every ready
  entry — `yes`, `no`, or `unknown` while the model has not been asked — and
  the model's card in the control panel shows the same answer as "Tool calls:
  yes / no / not measured", beside the measured context. The answer is the
  server's own: the first time a model is served, once the request that loaded
  it has been answered, the server asks the model one fixed question with one
  small tool declared and records whether it answered with a tool call. It
  asks once per model per runtime version, against the model's own server
  rather than through the OpenAI endpoint, so the question appears in no
  request statistic and no request log line, and it asks again only when the
  model is downloaded again or the runtime changes. The field refuses nothing:
  a request carrying tools for a model marked `no` is relayed exactly as sent.
  No setting is added and `config.json` is unchanged.

## [0.8.0] - 2026-09-20

### Changed

- **The family name is Dessau, and every name the product speaks carries it.**
  `impact: breaking`. The menu-bar server is **Dessau Server** and the chat
  client is **Dessau Chat**. The repository is `intentdriven/Dessau` and the Go
  module `github.com/intentdriven/Dessau`; the bundles are `DessauServer.app`
  and `DessauChat.app` and the release assets `DessauServer.app.zip` and
  `DessauChat.app.zip`; the binary is `dessau` and the bundle identifiers
  `sh.intentdriven.dessau.server` and `sh.intentdriven.dessau.chat`; settings
  live in `~/Library/Application Support/Dessau` and the shared model cache in
  `/Users/Shared/Dessau`; the Bonjour service type is `_dessau._tcp`, the queue
  headers are `X-Dessau-State` and `X-Dessau-Queue-Time`, and every model's
  `owned_by` reads `dessau`. Nothing is migrated and nothing is advertised
  twice: the old service type is not announced beside the new one and the old
  settings directory is not read, so Alice re-creates her server state and Bob
  pairs his clients again, once each. A server is announced under its own Mac's
  name — "Alice's Mac", the name System Settings gives it — with no product
  name in front of it, the service type being what says which service it is.
  A Mac running the previous build keeps it, since nothing here knows the old
  bundle: quit that build and remove it with its own `uninstall` verb before
  installing this one, or the two contend for port 11535 and neither reads the
  other's settings. The data-root variable is `DESSAU_ROOT`, the command link
  is `~/.local/bin/dessau`, and the landing page is at intentdriven.sh/Dessau/,
  the old path redirecting to it.
  The superseded name is refused in user-facing content by the name guard from
  this change on (decided in [an architecture
  decision](.abcd/development/decisions/adrs/2609200729102059-dessau-replaces-gropius-as-the-family-name-components-are-na.md)).
- **The product floor is macOS 27 on Apple Silicon, for the server and the
  chat client alike.** `impact: breaking`. Both bundles declare macOS 27 as
  their minimum, and `install.sh` checks the version and the architecture
  before it downloads anything, and a Mac below the floor is refused in one
  sentence naming it. Since macOS 27 runs on no Intel Mac, that is the sentence
  an Intel Mac sees; the architecture refusal behind it names Apple Silicon.
  `dessau update` refuses the same Mac too, before it downloads anything and
  before it quits the running server — the route that goes through neither the
  installer nor Launch Services. Support for macOS 26 and for Intel Macs is
  dropped and nothing is kept for either: the installer has one floor, one
  release path and one checksums file per run, and no build is fetched for a
  Mac that cannot run it. Nothing points at release v0.6.0 any more, and its
  tag stays; there is one release again, with no exception. Every page states
  one requirement.

## [0.7.2] - 2026-09-19

### Added

- **Answer Discord direct messages and mentions with a model on this Mac.**
  `impact: additive`. Off unless you turn it on. Paste a Discord bot token in
  Settings, switch the bridge on, and a direct message to that bot — or a
  mention of it in a channel it has been invited to — is answered by one of
  your models: the bot shows typing, a placeholder reply appears and fills in
  as the answer is written, a long answer continues in a second message cut at
  a paragraph, and each channel or direct message keeps its own conversation in
  memory. `/model` shows or sets the model answering a channel and `/reset`
  clears its conversation. The egress: **messages to the bot and the model's
  answers pass through Discord and are kept under Discord's terms**, stated
  beside the switch and on the docs page. Gropius connects out to Discord —
  no port is opened, the bind address and every inbound surface are untouched,
  and switching the bridge off closes the connection. A message in a channel
  that does not mention the bot is never read, so the privileged
  message-content intent is never requested. The bot token is a secret on
  every surface the API key is, and a save is never refused over it. A bridged
  request is recorded like any other with one new fixed field, its `source`;
  the log line carries the channel and user identifiers as plain numbers and
  no part of a message or an answer
  ([how to](docs/discord-bridge.md), decided in
  [an architecture decision](.abcd/development/decisions/adrs/2609181004167097-an-opt-in-bridge-may-carry-a-conversation-off-the-mac-to-a-t.md)).
- **A chat client pairs with the server once, and from then on proves itself
  with a key of its own.** The client makes a keypair on the device it is on,
  the server signs it a certificate, and paired requests travel over a second
  port with that key instead of the shared API key, which a paired client is
  never asked for. The control panel gains a **Clients** pane listing every
  paired client with the name it chose, its key fingerprint, when it paired and
  when it was last heard from, and a button to revoke it — enforced on that
  client's next request, including on a connection it already had open. The
  server's own fingerprint is shown on that pane and travels in the Bonjour
  announcement, so it can be compared against what a client shows: anything on
  the network can pair with a Gropius server, and reading the list is how an
  operator finds out that something did. Unpaired OpenAI clients keep the
  ordinary port and the shared key, unchanged. `impact: additive`
  ([how to pair a client](docs/pairing.md), [what pairing is
  worth](docs/pairing-explained.md)).

### Changed

- **The chat client is installed by the same swap that installs the server.**
  `install.sh` no longer puts `GropiusChat.app` in place itself; it hands that
  to `gropius place`, a verb on the Gropius binary, from the release archive it
  has just downloaded and verified. Installing the client therefore downloads
  the server's archive as well, for the binary inside it, and the installer
  needs Apple Silicon for either app — an Intel Mac is turned away before
  anything is downloaded, with the manual route named.

### Fixed

- **The chat client's message field has the proportions Messages and WhatsApp
  give theirs.** The composer's capsule was 24 points tall with the placeholder
  almost against its curve. It is now at least 34 points tall with a clear gap
  before the first glyph, it still grows to eight lines as the message does,
  and both measurements scale with the text size chosen in Settings, so the
  field grows with the words instead of the words outgrowing the field. The
  send button keeps its circle, now matched to the field's height.
- **A request whose model needs the memory the self-test is holding now takes
  it, instead of being refused once.** A self-test run held its model the way
  any request does, so a client whose own load needed that memory was told the
  machine was full, and only its retry — after the run noticed the refusal and
  let go — found the room. The run's hold is now a soft one: the pool asks the
  run to let go, the run does, and the model it was holding is unloaded for the
  client's. A client's own hold is never soft, a pinned model is never taken,
  and a run that will not let go costs the client the refusal it would have had
  anyway.
- **The chat client's message field shows the focus ring again.** Drawing the
  composer's capsule cost it the ring a bordered field shows for itself, so the
  field gave no sign of holding the keyboard. The capsule now draws that
  indication itself, in the system's own focus colour and at the thickness the
  system strokes, and it stays hidden wherever the system's focus-effect
  preference says focus is not to be shown.
- **Replacing the chat client can no longer be raced on a Mac several people
  share.** The bundle was moved into place with the shell's `mv`, which nests
  inside a destination that is already a directory and writes through one that
  is a symbolic link, reporting success in both cases — so an account that can
  write the applications directory could leave every launcher opening its own
  bundle instead. The placement is now the staged swap the server's own
  installer performs: it stages under an unguessable name inside the
  destination, refuses a destination directory that is a symbolic link,
  replaces rather than follows a symbolic link at the bundle's own name, never
  nests inside a bundle that is already there, and keeps the installed copy
  until the new one is in place.
- **The installer refuses a release archive that carries a symbolic link.**
  `install.sh` unpacks the archive it has verified and then executes a binary
  four path components deep inside it — once for the server, and again for the
  placer the client half runs. It tested only the last of those four components
  for a symbolic link, and `ditto` restores a link at any of them, so a link at
  the bundle, at `Contents` or at `MacOS` would send that execution outside the
  directory the checksum covers. Both halves now scan the whole unpacked tree
  before anything is read or run, and refuse the archive over a symbolic link
  anywhere in it: the bundles this project publishes carry none.
- **`gropius update` refuses a release whose bundle is a symbolic link.** The
  verb unpacks the archive it has verified and then runs the staged build's own
  version verb, to report the version it is installing. The check in front of
  that execution was made on the bundle itself, which meant every path
  component inside the bundle was tested but the bundle's own name was
  followed — so a link there would have run a program outside the directory the
  checksums cover. The check is now made on the unpacked directory and reaches
  the bundle through it, so the bundle's name is tested like every component
  below it, and the refusal comes before anything is run.
- **A statistics file Gropius did not write is left alone.** Every bounded file
  Gropius keeps on this Mac — its own log, the request statistics store and the
  self-test's results — is created owner-only, and a file standing under one of
  those names that any other account could read or write is now refused rather
  than appended to, the way a link or a named pipe under one of them already
  was. The reference pages say so.
- **A self-test run is named as a record kind where the records are described.**
  The request statistics reference now says that a run is the one record kind
  Gropius writes outside the statistics folder, why it has a file of its own,
  and where its fields are written down.
- **The chat client counts the message you just typed against the device's own
  model's context window.** The trim shared the window out between the client's
  instructions and the conversation so far, and then sent the new message on
  top of a full window; a long message overflowed and was left to a single
  retry to absorb. The new message is now budgeted with the prior turns, so the
  older turns make way for it, and a message too long for the window on its own
  is not sent at all — the chat says so in one sentence and points at a server,
  instead of a failed turn and a framework error.
- **The chat client's header is one thin toolbar, whatever the chat shows.**
  The title was drawn large on a chat that fitted the window and collapsed as
  a long reply scrolled, so the header had two heights; the toolbar's
  scroll-edge effect was a soft blur that reached well past the bar and washed
  out the reply being read; and the transcript was anchored to the foot of the
  window, which opened an empty band between the toolbar and the first bubble
  on a fresh conversation. The title is now pinned inline on the Mac and the
  iPad, the scroll-edge effect ends at the toolbar, and a chat shorter than
  the window starts under it. A long chat still opens at its newest message.
- **A half-finished upgrade leaves the application where only your account can
  reach it.** Where an upgrade cannot put the previous bundle back, that copy
  is the only one there is and it waits until you move it — and it waited in
  the applications folder, which every administrator account on this Mac can
  delete an entry from. It now waits in your account's own Application Support
  folder, and the command still says where it is. Where that folder is on
  another volume, the copy is staged as before and a warning says so.
- **The pinned-models figure is worked out from the batching Gropius is
  actually running with.** Batched requests (decode concurrency) reaches the
  model servers only when Gropius starts, and the control panel was charging
  pinned models at the figure last saved — so between saving a new one and
  restarting, the panel showed a memory figure the server itself did not agree
  with, and a set it said would fit could be refused on save. The panel now
  reads the concurrency in force, and says under the field when the saved
  figure is waiting for the next start.
- **A model typed as a full repository id is found, whatever account owns it.**
  The Find Models search asks the `mlx-community` organisation, so an MLX
  conversion published under someone else's account was not offered even to a
  person who knew its name to the letter. A query that is a well-formed
  repository id is now also looked up exactly on HuggingFace and offered first
  when the repo is there and is an MLX one; the organisation search still runs
  alongside it. Both routes out of the default organisation — the typed id and
  the `author:someone` prefix — are stated in the search box and in
  [Getting started](docs/getting-started.md).
- **A measurement no longer gives way to itself.** The idle loop watches the
  pool while a run of its own is in flight and stands aside the moment anyone
  else asks for a model. It counted its own load as somebody else's: the pool
  reports a model as in use from the moment the load starts, and the loop only
  claimed the load as its own once the model was ready. Every measurement that
  had to load a model was abandoned seconds into it and recorded as having
  given way, and the same mistake cut short the concurrent test of a run that
  got past the load. The loop now claims its place before it asks for it, so a
  measurement gives way to a real request and to nothing else.
- **The chat client's Default text size means no preference, not a size.** The
  standard step pinned the system's large size on every window, so a Mac whose
  own text size is set to something else was overridden by the client. Default
  now applies no size at all — the shape the appearance setting's System case
  already had — and the other four steps keep theirs. The picker moves out of
  the combined Appearance section into its own **Text** section in Settings.
  `impact: fix`
- **A chat client's sidebar card shows the date the way the Mac does, and
  counts exchanges as exchanges.** The card drew the date it started as its own
  day, month and year rather than in the system's short date style, and it
  called each of the model's replies an exchange — so a message still waiting
  for its answer, or a reply that arrived in two parts, made the count read
  wrong. An exchange is a person's message and the reply that answers it, and
  that is what the card now counts. `impact: fix`
- **The chat client's messages name the device you are holding.** The
  built-in model's error sentences spelled the Mac out whatever they were
  running on, so the iPad build named a device that was not there; they now
  use the same device noun as the rest of the client, as does the model
  picker's filter help — the promise that the device's own model is always
  offered. The server's address help still says Mac, because the machine at
  that address is one.
- **The chat client's bubble colours follow the appearance.** The model's
  bubble defaulted to a grey that is the same in Light and in Dark, and a
  colour chosen in Settings was drawn as the one value it was stored as, so a
  bubble that read in the appearance it was picked in could be lost in the
  other. The defaults are now the system's own — your accent colour and the
  system's secondary fill — which follow Light and Dark by themselves; a
  picked colour keeps its hue and its saturation and is drawn a shade apart
  from the window it sits on when it would otherwise be lost in it; and the
  message on a bubble is the system's label colour, read in the appearance
  the bubble it sits on reads as, rather than a fixed white.
- **What HuggingFace says about a model is believed only when HuggingFace said
  it.** Looking a repository up followed a redirect to any host, so another
  server could answer in the Hub's place and have its answer read as fact about
  the model — which files it holds, what kind of model it is. Every request for
  what the Hub says — the model search, a repository lookup, and each page of a
  file listing — now refuses an answer that arrives from anywhere but the Hub's
  own address, and refuses it the same way whichever request it was. The
  refusal comes before the redirect is followed, so nothing — the access token
  included — is sent to the other address. Fetching the files themselves still
  follows the Hub's own redirect to its content store, where each weights file
  is checked against the hash the Hub stated for it.
- **A download takes no more disk than the repository said it would, and every
  request asks HuggingFace for exactly the model named.** A file was written
  out in full before its length was compared with the size the repository
  listed, so a repository that declared ten bytes and then sent tens of
  megabytes had every one of them written — for as many files as were being
  fetched at the time. A download is now held to the smaller of the length the
  response declares and the size the repository listed, and stops at that
  boundary rather than after it; a body that ends short of it is refused too,
  and neither is left behind for a later run to mistake for progress. Every
  HuggingFace address is also built one way now: the repository name was
  escaped into the address on one request and put in raw on another, so a name
  carrying a `#` or a `?` reached a different page than the one asked for. And
  a file listing that runs to a second page follows it even when HuggingFace
  gives the address of that page relative to the first, instead of stopping
  there and reporting the Hub's own address as another server's.
- **A sidebar search finds every word, wherever it falls.** The chat client
  matched the whole query as one literal piece of text, so a search for two
  words found only the chats that carried them side by side, in the order they
  were typed — a chat whose title held one word and whose answers held the
  other was hidden. The query is now split into its words and a chat is listed
  when every word is somewhere in its title or its messages, in any order and
  any distance apart. The match ignores accents as well as case, the way search
  does elsewhere on the Mac. `impact: fix`
- **A chat client's pairing key is made outside the Secure Enclave only where
  the Enclave is closed to it.** The client tried the Enclave and treated any
  failure as the signal to make an ordinary Keychain key instead, so a device
  that refused the Enclave for some other reason would quietly have been given
  a software key while the app went on reporting a hardware one. The reason is
  now read: the fallback is taken for the missing-entitlement status alone —
  the case of a build signed the way this app is — and any other refusal stops
  the pairing and says what the device reported. Which kind of key was made is
  written to the log either way.
- **A reading of a model server's memory always gives up.** The reader shells
  out to the process listing and bounds it at three seconds, but it then waited
  for the listing's output to finish arriving — and the listing's output pipe
  is not Gropius's to close, so a listing the Mac had not finished with left
  the reading parked for as long as that lasted. Quitting waits on that
  reading, so the Mac under memory pressure that the bound exists for was
  exactly the one that could be left waiting. The wait for the output now ends
  a second after the listing does, and a reading that could not be taken is no
  reading, which is what the panel already shows for one.
- **An oversized pairing request is refused rather than half-read.** The
  pairing endpoint takes no credential, so the body it accepts is bounded — but
  the bound stopped the reading and not the acceptance, and a request whose
  opening bytes were a well-formed pairing paired whatever followed them. A body
  over the limit is now answered `413` and nothing is written.
- **A Discord channel keeps its conversation and its model when the bridge
  reconnects.** The bridge resumes by itself after the Wi-Fi blinks or the Mac
  sleeps, and every one of those reconnections used to be a silent `/reset`:
  the channel's history was gone and it was back on the server's default model,
  with nothing said in the channel. A conversation now belongs to the bridge
  rather than to the connection, so it survives a reconnection and still goes —
  as it always has, and still without ever reaching disk — when the bridge is
  switched off.
- **The panel says when the Discord bridge last connected, and says at once
  when it drops.** A dropped session left the card reading "connected since"
  for as long as the wait before the next attempt — up to half a minute — and
  then dropped the moment from the card altogether while it re-opened. The
  bridge now reports a lost session the moment it is lost, and the card reads
  "last connected at …" whenever the bridge is not connected, which is the one
  time a person is asking. A token you have just pasted is credited with no
  moment until it connects.
- **A request that stalls halfway through is let go of.** Both listeners bound
  how long a peer may take over the headers, and the endpoints bound how large
  a body they will accept, but nothing bounded how long a body was allowed to
  take to arrive: a caller that sent headers and then trickled — or stopped —
  held a connection and a goroutine for as long as it kept the socket open, on
  a pairing endpoint that asks for no credential. The whole request now has
  thirty seconds to arrive on either listener — the bound the completions
  endpoint already put on its own body, now covering every other route as well.
  Answers are untouched: a completion still streams for as long as the model
  takes.
- **A model's file listing is bounded as a whole, not one page at a time.**
  The listing that names a repository's files is paged, and each page was
  bounded on its own while the number of pages was bounded separately — so the
  two bounds multiplied, and a hub that paged a large listing forever could
  make Gropius hold far more of it than any real model needs, before a byte of
  the model was downloaded. A whole listing may now cost at most what a single
  page may, and may name at most a hundred thousand files; past either, it is
  refused the way an oversized answer already is. A genuinely sharded model is
  still followed to the end of its pages. `impact: fix`
- **A pairing key the Secure Enclave cannot guard refuses the pairing instead
  of quietly becoming a software key.** The chat client asks the Enclave for a
  key and falls back to an ordinary Keychain key for one measured condition:
  the entitlement an ad-hoc signature cannot carry. Building the access control
  that guards the key was a second way out of that path, and it fell through to
  the software key with nothing said and nothing logged — in the one place the
  client reports a key as hardware-backed. A refusal there is now read for its
  reason and shown to the person pairing.

## [0.7.1] - 2026-09-18

### Fixed

- **A reply's words animate when the reply finishes, and only on the reply
  that earned it.** The chat client decided whether to animate at the reply's
  first streamed token, before it could know what the reply would say, so a
  finishing reply never animated — and the animation it had been promised
  fired instead on whatever older reply came back into view next. It is now
  played by the reply finishing, once, on the reply that earned it; and the
  reply can be selected while it plays, which it could not before.
- **A second chat window is one shortcut away again.** The client's own New
  Chat item had replaced the whole of the File menu's new group, taking the
  system's New Window with it and leaving no route to a second window onto the
  same chats. **New Window** is back on Cmd-Shift-N, and New Chat keeps Cmd-N.
- **A light bubble colour no longer hides the text on it.** The person's
  message was drawn in white whatever colour the bubble was, so a light colour
  chosen in Settings left white text on a light fill. The text now follows the
  bubble it sits on, and a colour already chosen is untouched.
- **A measurement queued with "Measure now" no longer goes quiet when the model
  will not fit.** The idle loop used to pass over a queued model that could not
  be loaded beside what was already in memory, leaving it queued for ever with
  nothing on the card and nothing in the log. It now says the measurement is
  held because the model does not fit the memory budget — on the model's card,
  whatever else the Mac is measuring, and once per model in the log — and runs
  it when the memory falls free.
- **`gropius update` reports which version this Mac is serving.** The running
  server publishes its version on the state snapshot the control panel already
  reads, so the update's second fact is read rather than guessed at; it still
  says plainly when it cannot be known, and never shows the version just
  installed in its place.
- **A network advertisement that died during an outage can be put back.** An
  advertisement whose responder had given up on its own was marked as
  withdrawn although nothing had been withdrawn, which left the registration
  unusable: every later attempt built another one and opened another socket.
  It is now stood down only when there is something there to withdraw, so a
  later attempt serves the registration that already exists.

### Added

- **The chat client's sidebar shows each conversation as a card, with a
  search bar above it.** Every row carries an icon for who answered, the
  title, the date and a summary of exchanges and words; typing in the search
  bar filters the list by title and message text. The Thoughts row renders
  a model's reasoning as markdown, like the reply.

- **The chat client's appearance, text size, bubble colours and composer are
  yours to shape.** Settings offers Light, Dark or System, five text sizes that scale the whole window
  through the system's own sizes; each speaker's bubble colour has a picker
  (the system's accent colour and grey by default); the composer takes the
  form of Messages' composer; the Thoughts row toggles on a click anywhere;
  and a server that needs an API key asks for it where it is picked, once.

- **GropiusChat runs on the iPad.** The client's Swift files build a second
  way, against the iOS SDK, into an iPad app: the same sidebar of chats, the
  same composer and model picker, the same menu bar when a keyboard is
  attached, with Settings behind a gear in the toolbar where iPadOS has no
  Settings window. On an iPad eligible for Apple Intelligence the picker reads
  **On this iPad** and it answers on the device; on any other iPad the empty
  chat says so and offers a Gropius server on the network instead. Discovery
  moves to a file both clients share and resolves on the Network framework, so
  the Mac client loses its deprecated resolver too. `client/build-ipad.sh`
  builds it — `SIM=1` for a simulator run, otherwise a device build signed with
  your own free personal team for your own iPad, which refuses to produce a
  bundle no iPad would install. Nothing is published: the iPad bundle is not a
  release asset and the installer is untouched (`impact: additive`).

## [0.7.0] - 2026-09-18

### Changed

- **The chat client is a native macOS 27 app, and it chats with the Mac's own
  model out of the box.** GropiusChat's floor moves from macOS 26 to 27
  (`impact: breaking` for the client: a Mac on macOS 26 keeps the last client
  built for it, from release v0.6.0, which stays published and is not
  updated; `install.sh` picks it by the Mac's version). The client drops
  every style of its own for the system's controls, gains a real menu bar
  with a shortcut on every action, a Settings window behind Cmd-,, windows
  that come back after a relaunch, and a text file dropped on the composer.
  By default it answers with the language model Apple ships with the system,
  on the Mac, with nothing sent anywhere; when it cannot, it says why. The
  model picker offers the Gropius servers it finds on the network, but only
  while the picker is open, and never switches by itself; the stored API key
  goes only to the server it was entered for. Replies render their markdown,
  the composer and the replies are standard text views, so the system's
  Writing Tools are in their context menu, a few words animate once
  (switchable in Settings), and the client's actions are declared as App
  Intents, written into the bundle at build, for Shortcuts and Spotlight. The client is built with the installed Xcode's
  toolchain and ships one Apple Silicon slice, since macOS 27 runs on no
  Intel Mac.

### Added

- **The usage dashboard shows what the models actually do, so the settings
  that matter can be seen before they are chosen.** Every request record now
  carries the two windows it was judged against, Gropius's own estimate of
  the prompt's size (for a refused request too), how many requests the model
  already had, which sampling parameters the client set — the names, never
  the values — and the model server's memory as last sampled; every load
  carries the sampling the server was launched with; and a new record kind,
  `footprint`, is a reading of each running server's memory every thirty
  seconds. The Statistics tab gains three views: prompts against the served
  window, sampling overrides per parameter, and memory over time. Nothing in
  any of it is a prompt or an answer, nothing is exported, and the
  [reference page](docs/statistics-store-reference.md) names every field.

- **The Models tab adds up what your Mac is spending on Gropius.** A line at
  its head says how many models are downloaded and loaded, how much disk they
  take and how much the volume has left, and the memory budget against what is
  resident, naming the part still exiting. Each card says the window the model
  declares and, when you have set one below it, the window it is served at.
  Nothing new is measured: the figures are the ones the panel already had,
  and free disk now rides the state snapshot from the one reader the search
  tab uses ([the memory budget](docs/memory-budget.md#what-the-models-tab-adds-up)).

- **The context-window probe: Gropius measures the largest prompt each
  model on this Mac will actually take.** Off until you turn it on —
  **Settings → Context probe**, `context_probe` in `config.json` — or per
  model with **Measure now** on its card. While the Mac is idle, Gropius
  sends prompts of growing length through its own OpenAI endpoint, bisects to
  the largest the server accepts, and records the window on the model's entry
  with what stopped the next step: the model itself, or one of Gropius's own
  limits — the prefill deadline, the served window, the memory guard — in
  which case the figure is a floor and says so. It is published on the models
  list as `measured_context` and `measured_bound`, changes no charge and
  refuses no request until you press **Use this window**, and is marked stale
  when the runtime, the budget, the concurrency or the served window changes.
  A probe costs about forty minutes of GPU per model, never evicts another
  model, and stands down the moment anyone sends a request. The idle threshold
  the probe and the self-test share is now a setting, `idle_threshold_sec`
  ([how to](docs/context-probe.md)).

- **The self-test: Gropius measures its own models while nobody is using the
  Mac.** Off until you turn it on — **Settings → Self-test**, `self_test` in
  `config.json`. While it is on, once the Mac has been idle for five minutes,
  Gropius loads one model at a time through the same path a request takes —
  and never by evicting another — runs llama-bench's pair and a concurrency figure against it — `pp512`,
  `tg128`, `tg128xN` at the decode concurrency — plus the load time, writes
  one line of figures to `selftest/results.jsonl` in this account's data
  folder, and unloads what it loaded. A request from anyone cancels the run
  at once and is recorded as such; a request refused room during a run is
  served on its retry. Each model is measured once a day. The
  file holds counts and timings only, never a prompt or an answer, and is
  bounded at 4 MiB ([how to](docs/self-test.md),
  [reference](docs/self-test-reference.md)).

### Fixed

- **`gropius install` no longer prints your home directory in its warnings.**
  A running copy that would not quit, a firewall grant that was not made, a
  bundle that could not be opened and a repair with nothing to repair each
  printed the error text as it came, with the path inside it; every line the
  verb writes is now redacted to `~/`, the way its failure line always was.

## [0.6.0] - 2026-09-12

### Changed

- **The one-line installer hands over to the binary it just verified, and does
  less itself.** `install.sh` is a bootstrap and only a bootstrap: it downloads
  the release, verifies it against the checksums published beside it, clears
  the quarantine attribute, and then executes `gropius install` **inside the
  bundle it verified** — never the copy already on this Mac — so the script and
  the binary it calls are always the same build. The staged swap, the firewall
  grant, the runtime provisioning, the per-user command and the launch all move
  into Go, where they can be tested and where a rename can refuse a destination
  instead of nesting inside it. A downloaded bundle whose binary predates the
  verbs refuses the handover with exit 2, and the script reports the version
  mismatch rather than starting anything. The command you type does not change.
- **Every setting Gropius holds now has a control in the panel or a written
  exemption, and the build fails on a setting with neither.** The rule is
  checked in both directions, so a setting removed in Go cannot leave a control
  behind either. Two settings are exempted deliberately — the `preload` list
  and `upstream_header_timeout_sec` — and the
  [getting started page](docs/getting-started.md) now says what each does and
  how to set it by hand.

### Added

- **Gropius updates itself from the terminal, and says which version is
  serving.** `gropius update` fetches the current release, verifies it against
  the checksums published beside it, and places it with the same staged swap
  the installer uses. Then it tells you two things rather than one: the version
  it installed, and the version this Mac is serving. On a Mac where another
  account is logged in with the server running, those are different facts, and
  the command says so instead of reporting success — the new bundle is in
  place, the Mac is still serving the old version, and it names what finishes
  the job. It never quits another account's server: a quit request reaches only
  the session that sent it, and the report says so rather than trying. Other
  accounts are counted, never named. The firewall grant is re-made on every
  update — the panel is expected, and the report says why — and a declined
  panel is not a failed run. Where the server port is held by a process that
  answers the identity challenge wrongly, the command refuses before it
  downloads anything. There is no way back: one release is published at a time,
  so the previous release cannot be fetched, and the verb takes no version.
  Until the running server publishes its own version, the serving line reads
  "cannot be determined" rather than repeating what was just installed.
- **Gropius installs, repairs, removes and diagnoses itself, from the
  terminal.** The binary answers to four verbs. `gropius install` is the second
  half of the one-line bootstrap: it places the application with a staged swap
  that cannot leave this Mac without one, asks once — through the system
  authorisation panel, with the reason on the panel — for the firewall grant a
  standard account cannot make for itself, installs the private Python and MLX
  runtime in the foreground naming the stage and how many of the three are
  done, and links a `gropius` command into `~/.local/bin`, printing the line
  that adds that directory when it is not on the search path. Run it again and
  it repairs what is missing rather than reinstalling what is not, and says
  which of the two it did; a stage that fails names itself, says why, and names
  the command that retries it. `gropius uninstall` removes the application, the
  runtime, the settings, the model list, the logs, the statistics, the command
  itself and **the firewall entry every hand-written instruction forgets** —
  and leaves the models you downloaded, with their total size and the flag that
  removes them too. That flag, `--purge`, deletes nothing where there is no
  terminal to confirm with unless `--yes` answers for you. Under a shared model
  cache your own account's directory is what goes: the shared root is untouched,
  and the output names what remains in it, its size, how many other accounts it
  belongs to counted rather than named, and the one deliberate command that
  removes it. `gropius status` answers what is true right now — serving or not,
  on which address, which models are in memory — from state that already
  exists, so polling it is safe, and `--json` is the contract rather than the
  human text. `gropius doctor` runs the expensive checks and labels every one:
  **verified** for state Gropius owns, **observed** for the firewall entry,
  which is never a verdict in either direction because the system query answers
  "permitted" for a path it has no entry for and for a path that does not
  exist, and **cannot be determined from here** for Local Network Privacy,
  which macOS offers no way to read at all. Warnings exit zero and the
  severities travel in `--json`. Every verb's output is written to be pasted
  into a bug report: home directories abbreviated, other accounts counted
  rather than named. No verb reads standard input, none contacts the network,
  none derives a deletion path from the environment, and none elevates but for
  that one firewall panel. ([how to](docs/lifecycle.md),
  [reference](docs/lifecycle-reference.md))
- **A control for announcing this server on the local network, in Settings.**
  Whether Gropius announces itself over Bonjour was a setting the panel could
  only report, on the Posture tab, and only a hand edit of `config.json` could
  change. It is a switch now, with the notice the save owes it: the advert is
  started once when Gropius starts, so a change applies at the next start, and
  the save says so. ([bind address](docs/bind-address.md))
- **`gropius config show` — the settings in force, read from a terminal.**
  Every setting Gropius holds, spelled the way `config.json` spells it, so a
  figure you want to change by hand can be searched for in the file. Settings
  the file leaves out are reported at their defaults rather than omitted, and
  the two that carry a default behind a blank are reported as what is in force.
  Reading only: nothing is written, and the API key and the HuggingFace token
  are shown as `********` and never as their values. `--json` for a script.
  ([reference](docs/lifecycle-reference.md))

### Security

- **The checksum check now proves the archive it downloaded was checked.**
  Both the one-line installer and `gropius update` verified whatever files the
  published checksums file named, and accepted a pass for any of them: a
  checksums file naming some other readable file with a correct digest, and
  no line for the archive at all, passed the download through unverified. Each
  now narrows the checksums to the archive's own line before it is verified,
  refuses a line that names a path, and requires the pass to be reported for
  that exact name; a checksums file with no line for the archive stops the
  install and says so.
- **`gropius update` no longer prints what the running server hands it.** The
  version the control plane reported was written straight into the report, so
  a server returning a line break could forge a second report line and a
  control character reached the terminal. The value is now checked as a
  version string before it is shown, the control-plane read follows no
  redirect, and the staged binary's version query runs in the verified
  directory with an empty environment and a bounded read.

### Fixed

- **A save that changes whether this server is announced now says a restart is
  needed.** The Bonjour advert is started once, at launch, so changing the
  setting changed nothing until the next start — and the save answered
  "saved" and nothing else. A script switching the announcement off was told it
  had, while the server went on announcing itself. The port has always said
  this; announcing now says it too.
- **A refused save says which settings it would have changed.** A rule that
  spans two settings is refused in the words of the settings the rule is
  about, which are not always the ones you touched: widening the bind address
  with the eviction grace already on and no API key set was refused with a
  sentence about the grace and the key, and no mention of the bind. Every
  refusal now names what the save would have changed.
- **Two Settings fields refused figures the server accepts.** The idle timeout
  would not take a negative and the batched-requests figure would not go above
  64, while `config.json` accepted both — so a file holding either could be
  loaded and then the Settings page could not be saved at all, over a field
  nobody had touched. Both limits are gone; the guidance is in the labels.

## [0.5.0] - 2026-09-11

### Changed

- **BREAKING: a model is served, charged and reported at one context window,
  and you choose it.** Every model now has a served context — **Settings →
  Served context**, `served_context` in `config.json` — which defaults to the
  window the model's own configuration declares. Three things follow from that
  one figure. The memory budget charges the attention cache the window costs,
  worked out from the model's own configuration rather than a flat fifth over
  its weights: measuring four models on a 128 GB Mac found the old charge
  budgeting 35 GB for a model that took 49 GB at the largest prompt it could
  serve, and 38 GB for one that took 59 GB. The gateway refuses a request whose
  prompt plus `max_tokens` is estimated to be larger than the window, with a
  400 in the OpenAI error shape naming the window and the estimate — an
  over-long prompt used to be answered by the model server filling this Mac's
  memory. And `GET /v1/models` publishes `served_context` beside
  `context_length`, so a client can size its prompts to what this Mac accepts.
  **What changes for you is which models load together, and which load at
  all**: a long-context model can cost several times what it used to, so a pair
  that used to co-reside may not any more, a pinned set that used to save may
  be refused, and a model whose window will not fit the budget is refused with
  a message naming the window and the batch size that would fit. Lowering its
  served context is how such a model is made to fit — the charge falls in
  proportion, and so does lowering **Batched requests (decode concurrency)**. A
  model whose configuration cannot be read keeps the flat 1.2 times its size.

- **BREAKING: every per-model setting now lives in one place in `config.json`,
  and the settings from before this change are dropped.** Sampling overrides,
  pinned models and the system-message-merging switches were three separate
  sections of the settings file — `model_sampling`, `pinned` and `per_model` —
  each with its own ceiling, its own handling of an unusable entry and its own
  rules, held together by nothing but care. They are one `models` section now,
  keyed by the model's repository id, with a model's sampling override, its pin
  and its merging switch sitting side by side on the same entry. Gropius is
  before 1.0 and carries no migration code, so the three old sections are no
  longer read: the control panel warns that they are not in force and names
  them, the startup log says the same, and the next time you save settings they
  are gone from the file. A settings request that posts one of the old sections
  is refused rather than answered "saved", naming the section and where it
  lives now. Per-model sampling defaults, pinned models and merging switches
  set before this change must be set again in **Settings**. Everything else in
  the file — the API key, the bind address, the memory budget, the machine-wide
  sampling defaults, the preload list — is untouched.

- **The chat client reads as a Mac app, and says when it is waiting on a
  model.** The message box is a real multi-line control — bordered, with focused
  and disabled states you can see, growing with what you type and scrolling once
  it is about seven lines, **Return** to send and **Shift-Return** for a new
  line — instead of a plain field on a grey rectangle. Messages are bubbles
  again: yours on the right tinted with the accent colour you chose, the model's
  on the left in a neutral one, both drawn from the system's own colours so they
  follow light and dark, a changed accent and Increase Contrast, rather than the
  two fixed shades of another chat app they were. And a first message to a model
  that is not yet in memory now reads **Loading**, with the model's name, rather
  than showing the same spinner a slow answer shows — a wait that looked like a
  hang. The client works it out from the residency the models list already
  publishes, read once a second while it waits and dropped the moment the answer
  starts; where a server publishes no residency it shows the plain spinner, as
  before. And the model menu now honours a chat capability where a server
  publishes one: a model marked as unable to hold a conversation is left out of
  the menu and stays callable over the API by name, while a server that says
  nothing about the matter offers everything it serves — which is every Gropius
  in the field today.

- **A request waiting for memory now looks again by itself, rather than only
  when something wakes it.** The pool wakes every waiting request whenever room
  might have appeared, and each request sleeps in between for as long as it can
  work out that nothing can have changed on its own. Those two together were
  correct — no wake-up was being missed — but the second had gaps in it: behind
  a model that was busy serving someone else, a request could work out a sleep
  of the whole maximum eviction wait, and was then relying entirely on being
  woken. It now also looks again once per grace period regardless, so the
  waiting is no longer answered by the wake-ups alone. **No request is served
  differently.** This is one less thing that has to hold for the queue to
  behave, not a stall anyone was hitting.

- **A client connecting over loopback is told which models are loaded, whether
  or not an API key is set.** `GET /v1/models` carries `state`, `in_flight`,
  `last_used` and `pinned`, and used to carry them only on an install that had
  a key — so the common first-run setup, a chat application beside the server
  on one Mac with no key, had nothing to show in its model picker and no way to
  tell a warm model from a cold one. A client reaching the server at
  `localhost` is the same person at the same machine the control panel already
  shows exactly these facts to, so it is now served them too. It is the
  connection that decides, not the computer: a program on this Mac that dials
  this Mac's network address instead is a network client here.
  **Nothing changes for the network:** on an install with no key, a client that
  did not connect over loopback is still served exactly the OpenAI fields and
  the context figure, and learns nothing from the listing about what this Mac
  is running or when. Nor can a page in a browser borrow the rule — it is the
  same `Host` and `Origin` check the control panel is gated on, so a site that
  points its own hostname at `127.0.0.1` is refused. An install with a key
  behaves as before.

- **Under a shared model cache, every account now keeps its own settings and
  its own model list.** They used to be one `config.json` and one
  `registry.json` beside the models, which worked for whichever account ran
  first and for no other: the second account could not read the first's
  settings, and the shared folder's sticky bit — the thing that stops one
  account deleting another's models — made its every attempt to save its model
  list fail. It could serve, and it could record nothing. Both files now live
  in the account's own folder, where it owns them; the models stay shared,
  which is what the shared cache is for. A HuggingFace token or an API key one
  account sets is now unreadable by the others, rather than shared by accident.
  On an account's first start after this change, its model list is rebuilt from
  the models already in the shared folder, so nothing is downloaded twice, and
  the settings it had kept in the shared folder are moved into its own — only
  ever its own: settings belonging to another account are left untouched and
  unread. Moved, not copied: a key left in the shared folder would still be
  readable there, and would come back into service under an older build.
  **A single-account install is unaffected.** In an existing shared install the
  second and later accounts genuinely behave differently, which is the point:
  they can now save what they change.

### Security

- **The model actions bound the body they read.** Loading, unloading,
  downloading, cancelling and deleting a model each take one model name, but
  the body carrying it was read without a limit, so a local caller — or a page
  in a browser reaching loopback — could make the server buffer as much as it
  cared to send; the body is now capped at the same size the settings save
  uses, and one over it is refused as too large.

- **A page in a browser can no longer reach the control panel blind.** The
  panel refuses any request that did not come from this machine, and one of the
  things it looked at was the `Origin` header a cross-site request carries. A
  browser does not send that header on a fetch a page makes without reading the
  answer — an `<img>` pointed at the panel's address, say — so a site the
  operator visited could make the panel *do* things it could not then read
  back: every listing, and every search of HuggingFace the panel offers. The
  panel now also reads `Sec-Fetch-Site`, which the browser sends on that
  request too and a page cannot forge: a request that says it came from
  anywhere but the panel's own page is refused. **Nothing about a client that
  is not a browser changes** — `curl`, an OpenAI client and an older browser
  send no such header, and are admitted exactly as before, and **neither does
  following a link**: opening the panel from a link on another page, a
  bookmark, the menu bar or a typed address all still work, because a
  navigation shows the answer to the person who asked for it rather than to the
  page that asked. The panel cannot be put in a frame by a site, and a
  navigation straight to an API address is refused like any other blind read.
  The same rule now guards what `GET /v1/models` reports about which models are
  loaded, because that listing is gated on the same "came from this machine"
  test.

- **An open server no longer tells the network how busy it is when it refuses
  a request.** Asking for a model that is already at its request ceiling, or
  one too large for the memory budget, came back with a message naming how many
  requests that model was already handling, or the budget in bytes — which is a
  fraction of this Mac's memory, and so says roughly how much it has. Any
  client could induce either by saturating a model or asking for a large one.
  Those are the same facts the models list withholds from an open server's
  network clients, so the refusal now withholds them on the same rule: a client
  on this Mac, and any client an API key admits, still gets the message that
  says what is actually wrong; everyone else gets `cannot serve this model
  right now`. A request naming a model that is still downloading is answered
  the same way, since the models list an open server serves the network carries
  ready models only — otherwise a client could have found out what this Mac was
  fetching by guessing names at it. **Backing off is unaffected** — the status
  code and every response header are the same for both, so a client that
  retries on the status behaves exactly as it did. **And the operator keeps
  what the client no longer gets:** the reason is written to this Mac's log,
  once a minute per model, so a busy client cannot fill the log with it.

- **Every command Gropius runs is now named by its full path.** Reading this
  Mac's Bonjour name, opening the control panel in a browser and copying the
  endpoint each started a small system command by bare name, so the one that
  ran was whichever the account's `PATH` pointed at first. Gropius is built for
  a Mac shared by several accounts, and a directory another account can write
  is a normal thing to find on a developer's `PATH` ahead of the system ones —
  which made those three commands a way into the account running the server.
  The Bonjour lookup was the one that mattered: it runs once, early, in every
  account that launches Gropius, with no click to invite it. A test now holds
  the rule for any command added later.

### Added

- **One page that says what is on.** The control panel has a **Posture** tab:
  one page that states, in the present tense and as fact rather than warning,
  who can reach this server and by which addresses; whether a request arriving
  from another machine has to carry the API key and, on its own line because it
  has a different answer, that a request from this Mac — another account on it
  included — is served without one; whether Gropius is announcing the server
  over Bonjour and what that announcement carries; what the request log writes
  down about a call and what it leaves out; and whether request statistics are
  being recorded, what a record holds, and for how long and within how much
  room they are kept. Where an address is on a private network the page says
  which, and says what the mark cannot see: that sharing the network or
  publishing the port to the internet changes who reaches the address without
  changing the address or the mark, and that every address is plain HTTP.
  Every line is read from the state snapshot the rest of the panel already
  draws from, so the page adds no observation and changes nothing; the warning
  for a server that is reachable from the network with no key stays where it
  is. ([what each line is read from](docs/posture-reference.md))

- **Every model says what kind of model it is, and a client can pick by it.**
  `GET /v1/models` now carries HuggingFace's own `pipeline_tag` and `tags` for
  each model — recorded from the Hub when the model was downloaded, republished
  as they are, absent when the Hub said nothing — plus a `chat` flag saying
  whether this server counts the model as able to hold a conversation. Until
  now, every downloaded model was offered for chat, including the ones that
  cannot chat: the browse step saw the Hub's words and the registry forgot them,
  so a picker had nothing to go on and put an OCR model beside a chat model.
  Gropius invents no taxonomy for this — the words are the Hub's, and the only
  judgement is the rule, **Settings → Which models can chat** and `chat_rule` in
  `config.json`: a list of pipeline tags that count and a list of tags a model
  must carry, shipped as `text-generation`/`image-text-to-text` and
  `conversational`. The search tab shows each result's pipeline tag, or "no
  tag", before you download anything, and GropiusChat's menu now runs the same
  rule as its own default, changeable in its Settings. **Nothing is filtered:**
  every model stays callable over the API by name whatever the rule says of it.
  A model downloaded by an earlier build carries no words — nothing on disk says
  what kind of model it is — and is marked as unable to chat until it is
  downloaded again. See [docs/chat-models.md](docs/chat-models.md) and
  [docs/models-list.md](docs/models-list.md).

- **Gropius keeps its own log, in your account's folder, at a level you
  choose.** Everything the server knew about a refusal, a model that would not
  start or a model leaving memory went to standard error and nowhere else — and
  macOS discards a Finder-launched app's standard error, so on the way most
  people run Gropius it went nowhere at all. The reason behind a refusal a
  client saw was unreadable on the machine doing the refusing. There is now a
  `gropius.log` beside the model servers' own logs, owner-only, rolled over at
  5 MB with five files kept, and written at the same time as the stream a
  terminal shows. The new `log_level` setting — **Server log** in Settings, or
  `log_level` in `config.json` — chooses between `sparse`, one line per event
  that mattered, and `detailed`, which adds the figures those lines leave out:
  how long a load took, how many requests were in flight, the memory budget,
  the wait, and the error behind a launch that failed. It takes effect on the
  next line, so there is nothing to restart, and a save that does not mention
  it leaves it alone. Neither level ever writes a prompt, an answer, an API
  key, a HuggingFace token or the address of the client that sent a request,
  and the split is partly why: a client can cause a refusal every time it asks,
  so the figures that describe this Mac are not written at the default level at
  a rate a stranger sets. It is Gropius's own level and never the model
  servers', which are still always run at their INFO level
  ([reference](docs/logging.md)).

- **Gropius answers on this Mac whatever else it answers on.** Every bind
  acquires loopback as well as the address it names, so choosing who on the
  network may reach the server no longer costs you the ability to reach it
  yourself. Binding one specific address used to leave the control panel
  unreachable from anywhere — it is served on loopback only, and the bind took
  loopback away — so the setting that most deserves to be used was the one that
  locked you out of your own app, and the recorded recovery was to edit
  `config.json` by hand. The list of endpoints in the panel changes with it: it
  is derived from the addresses the server actually acquired, so every address
  it offers is one the server answers on, and an address that goes away while
  the server runs stops being offered.

- **A third bind choice: serve on a private network and this Mac, and nothing
  else.** With it chosen, a machine on your mesh VPN reaches the server and a
  machine on the local network does not. Gropius reads this Mac's own
  interfaces to find the address — it never asks the VPN, and it names no
  product — and it shows you which address it chose. Where two addresses look
  alike to it, it refuses to choose between them, names both, and serves this
  Mac; where none matches, it serves this Mac and says why. It never widens.
  Bonjour is quiet under this choice, because the advert travels over the
  network the choice excludes. The setting lives in its own `bind_mode` field,
  so switching it off puts back the bind you had
  ([how to](docs/mesh-vpn.md), [what each choice binds](docs/bind-address.md)).

- **A reference page for the bind address.**
  [docs/bind-address.md](docs/bind-address.md) is the table of what each choice
  binds and who can reach it, what `config.json` carries, what happens when a
  choice cannot be honoured, and when an API key is required — which follows
  what the server answers on rather than what is stored, so a choice that
  narrowed to this Mac is asked for none.

- **A how-to for serving over a mesh VPN.**
  [docs/mesh-vpn.md](docs/mesh-vpn.md) takes the walk-through's "talk to it from
  another machine" steps and runs them over a mesh network instead of the local
  one, and it is where the mark beside an endpoint is explained: it names the
  network the address belongs to, and says nothing about how safe it is or who
  else can reach it. The page also lists the four things Gropius cannot see and
  the reader can — publishing the address to the public internet through the
  VPN's own tunnelling feature, a sharing rule that widens who reaches it, that
  the mark is not a statement about encryption, and that Gropius speaks plain
  HTTP either way, so whatever protection the traffic has is the VPN's and stops
  where the VPN stops. Linked from the README and from the getting-started
  guide.

- **The chat client finds servers instead of asking you to name one.**
  Settings now lists every Gropius server advertising itself on your network,
  with the name it publishes, whether it wants an API key, and how many models
  it can serve. Clicking one fills the address in. It never connects on its
  own: which machine receives your API key stays your decision, and a server
  that has left the network is reported when you pick it rather than quietly
  failing later. The server has advertised itself over Bonjour all along —
  until now nothing on the client side listened.

### Fixed

- **A swapped-out model keeps its share of the memory budget until it is
  really gone.** Evicting a model handed its memory back on paper the moment it
  left the pool, and the replacement was started straight away — while the
  first server was still shutting down and still holding its weights. On a
  server that does not stop at once the two overlapped by the whole of the
  first one's footprint, which is the memory blowup the budget exists to
  prevent. The model being replaced is now told to go at once, as before, but
  the request that wanted its room waits for the process to actually exit
  before its own model is started — and so does a request whose own model
  failed to load, which leaves a server shutting down in just the same way. A
  request that has not got that long to wait no longer takes a model down on
  its way to being refused, and requests waiting for a server to exit count
  towards the same queue limit as every other request waiting for memory.

- **The panel says when a stopped model server is still holding memory.** A
  server that survives being stopped and then killed keeps its memory until the
  system lets go of it, which makes the budget smaller than the models on
  screen account for. Settings now reports how much is held that way and by how
  many servers, and the log says so once when it happens, again if the server
  does go later, and again at shutdown. Meanwhile models go on loading and
  swapping inside what is left, rather than every request for room being
  refused from then on. If such a server never goes, restarting Gropius is the
  remedy.

- **A burst of requests for several models that are not loaded can be refused
  rather than queued.** Requests waiting for memory share a queue with a small
  number of places overall and a smaller number per caller, and callers that
  present no API key count as one caller between them. Because a request now
  waits for the model it is replacing to actually exit, it occupies one of
  those places for a moment where it previously did not, so the third and later
  requests of such a burst can get the ordinary "not enough memory" refusal
  straight away. A retry a moment later succeeds, and requests for models
  already in memory are unaffected.

- **Model servers left behind by a crash are cleaned up even after the Mac's
  clock has been corrected.** If Gropius is force-quit or crashes, the model
  servers it started keep holding their memory, and the next start kills them
  using a small file recording what was running. That file was stamped with the
  system's boot time — a figure macOS quietly adjusts whenever the clock is
  stepped, which happens on the first time sync after a start-up and after
  sleep. A stamp that no longer matched read as "a previous boot", and the
  clean-up did nothing: the abandoned servers held their memory until the Mac
  was restarted. The stamp is now the identifier macOS gives each boot, which
  does not move, and the per-process check that stops the clean-up ever killing
  something it did not start is unchanged. A file left by an earlier version is
  ignored rather than acted on.

- **The committed identity pin now has a gate behind it.** `.abcd/config/identity.json`
  records the author identity every commit here is expected to carry, and until
  now nothing enforced it: the pre-commit hook never mentioned identity, so the
  pin was a record rather than a rule. The hook now checks it first — before the
  private name guard, which is allowed to be inactive and must not be able to
  skip the identity check — and refuses a commit whose `user.name` or
  `user.email` diverges, naming the pin and the command that fixes it. The check
  is self-contained shell, so it holds without any tool on `PATH`; it fails
  closed on a pin it cannot read; and a repository with no pin is unaffected.
  Contributors whose git identity already matches see no change.

- **A first launch of the chat client no longer dead-ends.** It opened on a
  documentation example's host name, which resolves for nobody, and the message
  box stays disabled until a server answers — so the first thing a new user met
  was a text field that would not take a keystroke and a sentence telling them
  to connect, in a window offering nothing to click. It now opens on
  `http://localhost:11535`, the server on the same Mac that the documented
  install order puts there; the empty chat names Settings and has a button that
  opens it; and the disabled message box says why it is disabled.

- **Saving settings no longer empties the bind address.** The bind control
  offers two addresses, and a browser's `<select>` has no notion of a value it
  does not offer: a Gropius bound to anything else — `localhost`, IPv6
  loopback, or one specific address, each of which `config.json` accepts and
  the server starts on — posted an empty host on *every* save, including saves
  that changed nothing about the bind. The save was refused with "host must not
  be empty", naming a field the pane never showed as wrong, and nothing on the
  pane could be saved again until the operator edited `config.json` by hand.
  The bind in force is now offered as an option of its own, labelled with the
  address itself, so the pane shows the address Gropius is serving on and saves
  it back unchanged.

- **A disk that has stopped answering no longer holds the usage dashboard
  open.** Every reading of the statistics store starts by flushing the writer,
  so that it shows what has been recorded rather than what happened to have
  reached the disk. That flush waited with nothing to interrupt it: closing the
  panel did not stop it, and while it waited it held one of the two readings the
  store allows at once, so a stalled disk could leave the dashboard unable to
  answer anyone. The wait now ends with the reader — closing the panel stops the
  work — and, for a panel left open, after ten seconds. The two views say so in
  the two ways that suit them: the historical tables report a reading that
  failed, and the live figures, which are in memory, are still shown, with
  Settings saying beside them that the disk did not answer in time and that they
  may not include the newest records. Either way it is said out loud rather than
  left as a figure quietly missing part of the story, and it clears itself as
  soon as the disk answers again.

- **A streamed answer the client hung up on is no longer recorded as
  cancelled.** An SSE client that treats `data: [DONE]` as the end of the
  answer — most of them do — closes its socket on that line, without reading
  the blank line after it. That close made the last two steps of relaying fail:
  writing the terminator, and reading the model server's body to its end. The
  request was then filed as cancelled and its token counts thrown away, so the
  usage figures were short by exactly the requests that went best. An answer
  that reached its terminal event is now recorded as delivered, with its
  counts, whatever happens to the tidying-up after it.

- **The Bonjour advertisement is republished, not edited, when what it says
  changes.** Setting or clearing the API key, or a change in how many models
  are servable, used to rewrite the advertised record in place while the
  responder was still reading it — an unsynchronised write against a
  concurrent read, whose worst case is a garbled or missing answer to a
  machine that happens to be browsing at that moment. Gropius now takes the
  advertisement off the network, waits for it to be gone, and publishes it
  afresh. The visible cost is that the service disappears and reappears in a
  browser such as Bonjour Browser for the moment the change takes, which is
  why it is done only when the record's contents have actually changed. A
  republication that fails is retried on the next refresh rather than leaving
  the Mac undiscoverable until it is restarted.

- **An advertisement that stops on its own is put back.** Claiming a name on
  the network is a separate step from being handed the service, and it happens
  a moment later — so an advertisement could be accepted and then fail, on a
  Mac whose Wi-Fi had just dropped or whose network changed under it. The Mac
  then stayed off every browser's list until the next time the advertised
  hints changed, or until Gropius was restarted. It now watches its own
  advertisement and puts it back on the network as soon as it can, reusing
  what it already claimed rather than starting over each time. An outage is
  reported once when it begins and once when it ends, instead of every fifteen
  seconds for as long as the network is away.

- **Deleting a model now holds the model until the deletion is finished.**
  Removing a model is not one step — its record goes first and its files
  afterwards — and in between it looked to the rest of Gropius like a model that
  had never been there. A download or a request arriving in that gap started
  writing into, or loading from, a directory that was being carried away: the
  model could come back as "ready" with most of its files gone, or a model
  server could answer requests from files nothing on this Mac lists any more. A
  download or a second delete asked for during a removal is now refused with a
  conflict until the removal has finished, and a load is refused for the same
  reason.

- **Saving settings while a model is downloading no longer changes that
  download's access token underneath it.** The token was read and written
  without any synchronisation, and a download that started under one token could
  find itself using another halfway through a repo — turning the second half of
  a gated download into a run of refusals. A download now runs, from its file
  listing to its last file, under the token that was in force when it started;
  a saved token applies to whatever starts next.

- **A download asked for while Gropius is shutting down is refused rather than
  abandoned.** Shutdown cancels the downloads it can see and then waits for
  them, and one accepted after that point was left writing files nothing was
  waiting for. The control panel is told the server is unavailable, not that
  the model is in conflict: it is the server that is going away, and asking
  about a different model would not help.

- **A model whose first registry record cannot be written no longer leaves a
  pending delete waiting for ever.** The delete waits for the download to stop
  touching the files; when the download never started, nothing ever told it so,
  and the request that asked for the deletion hung for the life of the process.
  In shared-cache mode, where another account owns the index file, a failed
  registry write is routine rather than a disk-full hypothetical.

- **A model server that stops mid-sentence no longer grows the gateway's
  memory.** A streamed answer is relayed a line at a time, and a server that
  hung without finishing its line made that line grow for as long as it kept
  writing. One line is now bounded by the same figure that bounds a whole
  non-streamed answer, which no real chunk comes anywhere near: past it, the
  answer ends, the reason is logged once, and the connection to the model
  server is closed.

- **A setting that was repaired is no longer reported as one that was
  ignored.** Loading `config.json` says what it had to change, and one message
  covered both cases: "ignoring settings the model server would not accept —
  set them again in Settings". That is untrue of every setting that is repaired
  rather than dropped, and actively misleading for an API key trimmed to the
  new ceiling — the shortened key is the one clients must send, not one to set
  again. The two are now told apart and worded for what each is, the model
  server is no longer blamed for a limit Gropius chose, and a repair shows in
  the control panel's warnings as well as in the log, because the panel shows a
  key as asterisks whether it was trimmed or not. Saving clears the notice: the
  file has just been written from the values in force.

- **Two settings saves at once no longer lose one of the changes.** Each save
  read the settings in force, applied what was posted to a copy of them and
  wrote the result back, so two saves that overlapped — two browser tabs, or
  the panel and a script — each wrote a configuration that had never seen the
  other's change, and the second silently reverted a setting nobody had
  touched. The list of models a save says need reloading was worked out against
  the same stale picture. Saves are now taken one at a time, start to finish.

- **Clicking Load again no longer takes a second place in the queue for
  memory.** Loading a model takes minutes and the button answers at once, so an
  operator who saw nothing happen clicked it again — and with eviction grace
  switched on, each click held one of the few places in that queue for the
  whole maximum wait, until nothing else could load at all. A click that finds
  the model already loading now joins that load instead of starting another,
  and is answered the same way.

- **The API key and the preload list are bounded, and a refusal says which one
  it is about.** Both could be saved at any size, so either could grow
  `config.json` until the next start could no longer read it — which locks the
  server down to loopback. A key may now be up to 512 bytes (a generated one is
  43) and the preload list up to 256 models, and a save beyond either is
  refused by name rather than as a body that is simply too large. A settings
  file already carrying more is trimmed to fit and says so as it loads, rather
  than being refused: the key is shortened, never cleared, so a server exposed
  to the network is never opened by a value in a file.

- **A second account can serve a model the first account has already served.**
  Each model server writes a log named after the model, and while those logs
  sat in the shared folder the second account could not open one the first
  account had written — so that model would not start for it at all, and every
  model in a shared cache is one the other account has served. The same fault
  silently stopped it cleaning up model servers left behind by a crash. Logs
  and that record now live with each account's own settings.

- **Gropius starts again on a Mac with a shared model cache.** Two safeguards
  had come to refuse each other: the startup check that stops another account
  planting a link under one of Gropius' folders insisted every folder sit
  inside the shared one, and the decision that no account runs another
  account's programs had since moved the private Python runtime into each
  account's own folder. The check now covers the folders that are actually
  shared — the models and the download cache, which are still held to the
  permissions the installer sets — and lets each account's own folders be its
  own. A single-account install never saw this.

## [0.4.0] - 2026-09-08

### Added

- **An endpoint on a private network is marked as one.** The Connect tab lists
  every address this server answers on, and the one your mesh VPN gave this Mac
  looked exactly like the one that crosses the café's Wi-Fi. It now carries a
  mark beside it reading "private network". The mark says which network the
  address is on and nothing else: it names no product, and it does not say the
  connection is encrypted, or that only your own devices can reach it, because
  neither is something Gropius can see. Gropius serves plain HTTP everywhere.
  A Mac with no such network sees no marks and no change.

### Changed

- **The endpoint list no longer offers addresses the server does not answer
  on.** It used to list every address on the Mac whenever the bind was not
  loopback, which is right for the default wildcard bind and wrong for every
  other one. Under a bind to one specific address, that address is what is
  listed. This Mac's `.local` name is offered only when it resolves to
  something the server answers on. A bind that binds IPv6 loopback lists the
  IPv6 loopback URL rather than `127.0.0.1`, which such a server refuses.
  **A default install is unaffected.**

- **A release is proved before it is published.** The release workflow now runs
  the tagged tree's own `install.sh` against the artefacts it has just built —
  after they are packaged, before the build-provenance attestation and before
  the release is created — and fails the run if the installer does not install
  both apps. A tag whose installer is broken therefore publishes nothing at
  all. 0.3.0 shipped an installer that stopped on its first line of work
  because the chain built and published it without ever executing it, and the
  break was reachable only by someone installing from the tag. The gate also
  checks that the executable inside each installed bundle is byte-for-byte the
  one that run built, so an installer that quietly falls back to the previous
  release cannot pass it.
- **`install.sh` reads `GROPIUS_ASSET_DIR`, and stops unless
  `GITHUB_ACTIONS=true`.** The seam lets the release gate hand the script the
  artefacts of a release that does not exist yet. The reason for the refusal is
  the checksum: while the seam is honoured, the bundle and the `SHA256SUMS.txt`
  it is verified against both come from the named directory, so the
  verification shows only that the directory is self-consistent and says
  nothing about where its contents came from. Every step of the script still
  executes — the destination choice, the unpacking, the staged swap — but the
  integrity check is the CI one, not the one a user gets.

  What that refusal is worth, stated plainly: `GITHUB_ACTIONS` is an ordinary
  environment variable, and a caller who sets one can set two. Setting both
  still installs whatever the named directory holds, end to end — quarantine
  cleared, firewall rule added, app launched. This is a loudness control, not
  an integrity control. It keeps the seam from being reached by accident, by a
  stray export, or by a tutorial that tells someone to set it, and it makes the
  substitution announce itself on stderr before `Checksum OK.` is printed. What
  proves where a build came from is the published release and
  `gh attestation verify`.

### Fixed

- **A bind address written the way IPv6 requires is no longer treated as a LAN
  bind.** A server bound to `[::1]` is reachable from this Mac and nowhere
  else, and Gropius told the operator it bound a LAN address, generated an API
  key for it, and advertised it over Bonjour where nothing could reach it.
- **`localhost` is recognised however it is spelled.** `LOCALHOST`,
  `LocalHost` and `localhost.` each bind this Mac's loopback address and
  nothing else, and each was read as a LAN bind — so an API key was generated
  and saved, the log printed it under a security warning, Bonjour advertised a
  service nothing on the network could reach, and the panel said the server
  was reachable by anyone on your network. None of that was true.
- **A hand-edited bind address that is refused no longer discards the rest of
  your settings.** A `host` Gropius cannot bind used to send the whole of
  `config.json` back to the shipping defaults — your API key, port, pinned
  models, memory budget and statistics retention with it — under a message
  saying the file could not be read. The bind is narrowed to loopback and
  everything else is kept, and the message says what actually happened.
- **A `host` that is a number rather than a name is refused, in decimal, octal
  and hexadecimal alike.** `"host": "0"` bound every interface on the Mac while
  the Connect tab offered a single address nothing could use. So did `"0x0"`
  and `"0.0.0.0x0"`: an address in hexadecimal has letters in it, and the first
  version of this check asked only whether the value contained a letter, so the
  hexadecimal spellings walked straight through it. Those are the three ways
  macOS reads a number as an address, and a value written in any of them, in
  any position, is now refused.
- **A `host` written as an IPv6 address without its brackets is refused rather
  than left to fail at start-up.** `"host": "::1"` is not a bind Gropius can
  make — the address it builds is `::1:11535`, which is not an address — so the
  server logged "cannot listen" and quit. A hand-edited typo now narrows the
  bind to loopback and says so, and the app starts. Write `"[::1]"`, which
  binds.

- **A standard account can install the server.** The installer asked for
  administrator rights with `sudo`, at the very end of its work. `sudo` can
  only ever accept the invoking user's own password, and a standard
  (non-administrator) account is not in the sudoers set at all, so no password
  that person could type would do — and they found out only after the download
  and after the app had been placed. The request now comes through the standard
  macOS authentication panel, which takes an administrator's name **and**
  password, so someone else can enter theirs. It is raised before anything is
  downloaded or written, so declining costs nothing and leaves nothing behind.
  The firewall grant is keyed to the bundle's code identity, and the bundle is
  ad-hoc signed, so the panel appears again on every update rather than once.
- **A failed rename no longer leaves the Mac with no application.** The staged
  swap deleted the installed bundle before moving the new one into place and,
  if that move failed, deleted the staged copy too — the exact outcome staging
  exists to prevent, reachable by one ordinary rename failure with no attacker
  involved. The old bundle is now renamed aside, the new one moved in, and the
  set-aside copy deleted last; a failure puts the old bundle back. The staging
  directory also takes an unguessable name instead of one built from the
  process id.
- **A failed checksum says what went wrong.** The verification's output went to
  `/dev/null`, so a corrupt download, a truncated checksums file and an HTML
  error page were reported identically. The output is now printed.

### Security

- **The installer no longer trusts `PATH` for the commands it depends on.**
  `curl | bash` runs with the invoking user's `PATH`, and an ordinary
  developer `PATH` puts user-writable directories ahead of `/usr/bin`. Every
  command the installer resolved by name was therefore substitutable by
  unprivileged code already running as that user. `shasum` is the sharp one:
  that call is the only integrity control in the whole install path, so a
  planted shim defeated the verification silently. `osascript` is the other,
  because a shim there receives the elevation and can draw its own
  authentication panel to harvest an administrator password — a risk the move
  to a system panel creates rather than inherits, since it teaches the reader
  that a panel is the legitimate way to install. `shasum`, `osascript`,
  `ditto`, `xattr`, `mktemp` and `pgrep` are now invoked by absolute path, and
  a test refuses a bare invocation of any of them.

## [0.3.1] - 2026-09-08

### Fixed

- **The one-line install runs again.** `install.sh` read `$DEST…` as the
  variable name plus the first byte of the ellipsis that follows it, so under
  `set -u` it stopped with `DEST?: unbound variable` after reporting where it
  would install and before copying anything. The line runs on every path, so
  this affected every user rather than only the non-administrator case it was
  written for. Shipped in 0.3.0 and fixed immediately afterwards; the install
  command on the website fetches the script from the default branch, so it was
  serving the fixed script from the moment it merged.

- **The website no longer offers a download that macOS refuses.** Following the
  download button produced "Apple could not verify Gropius is free of malware",
  whose only offered action is Move to Bin: a browser download is quarantined,
  and the bundles are ad-hoc signed rather than notarized. The page now leads
  with the install command, which verifies the archive against the published
  checksums and clears the quarantine, and keeps the link to the repository
  beside it. Release assets are still named with their sizes; none is linked.

- **The landing page no longer scrolls sideways.** A grid track held at the
  intrinsic width of the install one-liner — 894 pixels of unbreakable
  command — and pushed the column beside it off the page, so the release list
  was clipped on a desktop and the page scrolled sideways at every width
  measured between 375 and 1440 pixels. It also meant the rule that exists to
  scroll that command inside its own box had never once engaged.

- **The right-hand column gives way on a narrow screen.** The mark steps aside
  below 820 pixels instead of reordering above the headline, where the first
  thing on a phone was an ornament rather than the sentence saying what
  Gropius is; the fact list stacks below 560 pixels rather than wrapping its
  values beside a label column.

### Added

- **One click selects a whole install command.** Clicking a command on the
  landing page takes the entire line, ready to copy, rather than the word
  under the pointer.

## [0.3.0] - 2026-09-08

### Changed

- **A server that binds a LAN address now generates an API key rather than
  running open.** The default bind reaches every machine on your network, and
  the only thing standing between a fresh install and an open endpoint was a
  warning nobody running headless ever reads. A key is now generated, saved and
  printed before the server answers anything. Existing clients need that key:
  it is in Settings, and you can change it or clear it there. If the key cannot
  be generated or saved, the server binds loopback only rather than continuing
  open. **A loopback-only install is unaffected.**

- **Eviction grace needs an API key on a LAN-exposed server.** The queue of
  requests waiting for memory is now shared out per key, so one client filling
  it costs that client its own share and nobody else's. Without a key there is
  no way to tell callers apart, so grace cannot be switched on. **A
  loopback-only install is unaffected** and keeps the feature with no key.

- **Each account gets its own copy of the MLX runtime.** Models are still
  shared between accounts on one Mac, which is what the shared cache is for.
  The interpreter and its packages are not: whoever installed a shared runtime
  owned those files and could change them, and every other account ran the
  result. The first launch on each account provisions its own runtime.

### Fixed

- **Installing without administrator rights works.** `/Applications` is
  writable only by administrators, so a standard account could not install at
  all — which is exactly the account that most often wants the chat client on a
  shared Mac. Gropius now installs to your own Applications folder when the
  system one is not writable, and says which it used.

- **An interrupted upgrade no longer leaves you with no app.** The installer
  removed the installed copy before writing the new one, so a copy that failed
  part way — a full disk, a locked file — left nothing behind. The new copy is
  staged and swapped into place.

- **Large prompts are no longer cut off at ten minutes.** A model reading a
  long prompt was mistaken for a stalled one, and the request failed with a
  message blaming the model server. The wait now scales with the prompt: short
  prompts are unchanged, a very long one gets around half an hour, and the
  message says the work may still be running and that retrying makes it slower.
  `upstream_header_timeout_sec` in Settings overrides it.

- **A second copy of Gropius can no longer be impersonated.** Deciding whether
  the process already on the port was your own Gropius relied on a token stored
  on disk and served to any local caller. Another account on the same Mac could
  read it, wait for your server to quit, take the port, and have your next
  launch quietly route your prompts through theirs. Ownership is now proved by
  a single-use challenge that stores nothing and repeats nothing.

## [0.2.1] - 2026-09-08

### Fixed

- **The one-line install from the README runs again.** `install.sh` read
  `$APP…` as the variable name plus the first byte of the ellipsis that
  follows it, so under `set -u` the script stopped with `APP?: unbound
  variable` before it downloaded anything. Every shell tested was affected:
  the macOS stock `/bin/bash` 3.2, `/bin/sh`, and Homebrew bash 5.3.9.

## [0.2.0] - 2026-09-07

### Added

- **The application is renamed.** The server is Gropius and the chat client is
  GropiusChat. The bundle identifiers, the Bonjour service, the environment
  variable, the module path and the released asset names all follow.

- **Eviction grace**, in Settings, off until you turn it on. Gropius unloads the
  least recently used idle model to make room for a new one, and that rule
  treats a model idle for one second the same as one idle for an hour — so on a
  Mac two people share, their models take turns evicting each other in the
  pauses between turns, each paying a reload of seconds to minutes afterwards.
  Switch grace on and a model is protected for a set interval after it finishes
  a request: a request that needs its memory waits for a model to fall idle
  rather than taking one that has only just finished. It is served as soon as a
  resident model has been idle for that interval, or as soon as its own wait has
  passed it and a model is between requests — which is what stops a trickle of
  short requests to one model denying another client indefinitely. Waiting
  requests are served oldest first, and once anything is waiting, every request
  for a model that is not already in memory joins the queue behind it —
  including one there is room for, since free memory belongs to whoever has
  waited longest. Raising the memory budget, or removing a pin, wakes them:
  every request the raise fits is served on it, oldest first, without any model
  unloading or any request ending. A request that could never fit, one that
  arrives when the short queue is already full and needs a model unloaded, and
  the models loaded at start-up by Preload never wait at all; one that arrives
  at a full queue and needs nothing unloaded is served rather than refused,
  since the queue it cannot join is not waiting for what it needs. The maximum
  wait may not be shorter than the protection, which would refuse a waiting
  request before its own wait could override that protection. If nothing frees
  up within the maximum wait, the request gets the same refusal it would have
  had immediately, now saying how long it waited. The protection may not be
  longer than the idle timeout when one is set, since the idle timeout would
  otherwise unload the very model a request is waiting on. A save that breaks
  that is refused naming both figures; a settings file edited by hand is
  shortened to the timeout rather than refused; and because a raised idle
  timeout only takes effect at a restart while a protection takes effect at
  once, a protection saved beside a raised timeout runs at the timeout still in
  force until you restart. Defaults are
  120 seconds of protection and a 300 second maximum, and both apply the moment
  they are saved. My Models says how many requests are waiting for memory. See
  [Give a busy model a moment before it is evicted](docs/eviction-grace.md) and
  [Why a request waits instead of taking the memory](docs/eviction-grace-explained.md).
- **Two response headers on completions**, `X-Gropius-State` (`warm` or
  `waited`) and `X-Gropius-Queue-Time` (whole milliseconds), on the answer and
  on the 503 a request gets when this Mac has no memory for its model. They
  count the wait for room, the wait for a cold model to load and the wait for a
  slot on a busy one, and stop where generation begins. Served only on an
  install with an API key set, the same rule the models list applies to
  residency: an open server tells a network client neither what is warm nor who
  is busy. See [the response header reference](docs/response-headers.md).
- **A memory budget you set**, in Settings, beside the idle timeout and decode
  concurrency. How much of this Mac Gropius fills with loaded models was fixed
  at 60% of its memory with no field to change it, so a Mac that does nothing
  but serve models and a laptop someone also works on got the same answer — and
  a 45 GB coder and a 29 GB reviewer, charged about 89 GB together, would not
  sit in memory together on a 128 GB machine that had the room. Type a figure in
  gigabytes and it applies at once, with no restart: the next model to load is
  measured against it, and the Search tab immediately hides the models that no
  longer fit and shows the ones that now do. The panel shows what share of this
  Mac the budget is and what the models in memory are using of it. Leave the
  field blank and the default stands, worked out on the Mac that is running, so
  a settings file copied to a smaller Mac gets that Mac's default rather than
  the first one's figure. Lowering the budget unloads nothing — no model is
  taken away at the moment you press Save — and the panel says the machine is
  over its budget until those models go. What a save refuses is a change that
  makes matters worse: one that raises the budget past what this Mac has, naming
  what it has, and one that lowers it under what the pinned models need, naming
  their sum. A figure that arrives already over the machine — a settings file
  carried from a larger Mac — is applied and reported instead, so it never
  stands between you and saving an unrelated setting, and models are held to the
  memory that exists whatever it says. A budget claiming most of the machine is
  saved with a warning rather than refused: a model is charged the weights it
  loads and not the cache a long prompt adds, so a Mac committed in full on
  paper can still run out under load. One too small to hold any model on this
  Mac is reported too. See
  [Set how much memory models may use](docs/memory-budget.md) and
  [Why there is a memory budget](docs/memory-budget-explained.md).
- **Request statistics**, a switch in Settings that is off until it is turned
  on. While it is on, Gropius records one content-free row per request it
  serves — the model, when the request arrived, how it ended, whether it
  streamed, the model server's own token counts, the time to the first
  streamed chunk, the total duration, and how long it waited for a free slot
  or for the model to load — and a new **Statistics** tab shows those rows and
  each model's totals, loads and evictions, so two quantisations of the same
  model can be compared by their numbers. It never records a prompt, an
  answer, an API key or the address of the client: the part of Gropius that
  keeps the figures is never handed a request, its headers or its connection,
  and the only text it can be given is the id of a model already on this Mac.
  The live figures are held in memory, a restart empties them, and turning the
  switch off empties them at once; the records themselves are kept on this Mac
  in files that outlive the process (see the entry below). The boundary is the Mac rather than one account: the
  control panel asks for no password and answers every account on this Mac by
  design, so where several people log in, any of them can turn the switch on
  and read what it holds — and the panel says **Recording** beside the server
  status for as long as it is on. Nothing leaves the Mac, under
  [the standing decision that no telemetry ever will](.abcd/development/decisions/adrs/2609061503319212-no-public-telemetry-local-telemetry-only-as-a-strict-opt-in.md).
  A streamed answer carries no token counts unless the request asks for them,
  so while recording is on Gropius asks the model server on the client's
  behalf and removes the extra chunk before relaying the answer when the
  client did not ask — what a client receives is the stream it would have
  received. Switching this on never changes any model server's own log level,
  and two architecture tests hold that apart. See
  [Record request statistics on this Mac](docs/request-statistics.md).
- **Pinned models**, a list in Settings of the models that stay in memory.
  Gropius keeps as many models loaded as its memory budget allows and unloads
  the one used longest ago when a request needs the room, which on a shared Mac
  takes the models that matter most — an agent is idle between its turns. A
  pinned model is never chosen to be unloaded and the idle timeout does not
  touch it; a request for a different model that would need its memory is
  refused instead, in a message that says only that there is not enough memory
  and never which models are protected. Pins apply the moment they are saved,
  with no restart, and a save that adds a pin the memory budget cannot hold is
  refused with both figures. A set that arrives from another Mac and no longer
  fits is reported rather than refused, so it never stands between you and
  saving an unrelated setting. Pinning is separate from preloading and does a
  different thing: preloading loads a model at start-up and leaves it as
  evictable as any other, pinning protects a model but loads nothing. Your own
  Unload still works on a pinned model, and the pin stays. On an install with
  an API key, the models list carries a `pinned` field beside the residency
  ones. See [Pin a model so it stays in memory](docs/pinning-models.md).
- **A durable store for those records.** With recording on, each record is
  also written to a `stats` folder inside your own account's Gropius data
  folder — the one place that does not move to the shared folder when the
  model cache is shared, because a shared folder is writable by every account
  on the Mac: append-only
  JSON Lines, one object per line, rotated into dated files, every line
  stamped with the version of the format it was written under so a later
  Gropius still reads an older file. Any tool reads it — `jq`, a spreadsheet,
  a script. There are four kinds of record line: a request, a model server
  becoming
  ready, a model server leaving memory with the reason it left, and a record
  of the settings in force so a change in the figures can be told from a
  change in the settings that produced them; two further kinds belong to the
  summary described below. Settings gains two limits — how
  many months to keep and how many megabytes the records may use, the size
  limit always winning — and shows beside them the date the records reach back
  to and the room they use. **Clear records** removes them; switching
  recording off does not. The folder and its files are the account's own, and
  Gropius refuses to write records into a folder any other account on this Mac
  could write to. On a Mac with the shared model cache, one process serves
  every account, so the records belong to the account running the server and
  cover every request that server handled, under that account's opt-in. A
  request never waits on the disk: records are queued and written by one
  goroutine, and a burst the disk cannot keep up with is counted and shown
  rather than allowed to slow an answer. A crash or a power cut costs the last few
  seconds of records and leaves the line being written half-finished; no record
  is forced to the disk, because a disk in the path of every answer costs
  more than the figures are worth, and the next start closes the half-finished
  line off before appending to it. (The summary described below is forced to
  the disk, once per drop rather than once per request.) The format, the
  retention rule and the location are
  [an architecture decision](.abcd/development/decisions/adrs/2609061610107154-statistics-store-format-json-lines-size-rotated-per-account.md),
  and every field is described in
  [Reference: the request statistics store](docs/statistics-store-reference.md).
- **The Statistics tab reads those records back**, over a range you choose —
  seven, thirty or ninety days, or everything still kept — as four tables under
  the live view: tokens per day for each model with that model's share of every
  token in the range, how long each model's answers took as the median,
  ninetieth and ninety-ninth percentile of both the time to the first token and
  the rate afterwards, the same times to first token counted into buckets so a
  model that is quick most of the time and slow the rest can be told from one
  that is evenly slow, and the local day hour by hour with the models evicted to
  make room for another and the model servers started. Tables, not charts: the
  figures are exact and the panel carries no charting library. The reading and
  the arithmetic happen in Gropius, on the control plane that answers this Mac
  and nothing else, so the browser is handed sums and counts and never a
  request's own row. The boundary stays the Mac rather than one account, and
  these tables widen what that means: the record files are the serving
  account's own, but the tab reads them back to whoever has the panel open, so
  on a Mac several people share, any of them sees months of which models served
  what rather than the last thousand requests alone. Days and hours are this
  Mac's own, and only a removal that was an eviction is counted as one — an
  idle reap, an unload, a crash and a shutdown are removals. The line above the tables says what the figures cover
  and what bounded them: the range, whether it was narrowed to the widest one
  view covers, whether the reading stopped at its record bound, how many lines
  could not be read, and that nothing recorded while the switch was off appears.
  With recording off the tab says so and shows no figure, as it already does. A
  reading covers at most a year and at most a million records, at most two run
  at once — a third is refused and the panel says how long to wait — and a
  reader who closes the panel part-way through one stops being paid for. The
  oldest row of a range is marked **part of the day**, since a range picked at
  four in the afternoon begins at four rather than at a midnight, and the line
  above the tables says when the records do not reach back as far as the range
  does.
  See [Understanding the historical views](docs/statistics-explained.md).
- **A summary of what the store drops.** Before either retention limit removes
  a file of records, Gropius folds that file into a coarse summary and keeps
  it: one line per model per day, holding how many requests that model served,
  how many tokens went in and out, the day's totals for each of the four
  timings, how the requests ended, and how often the model was loaded or left
  memory. It carries no figure for any single request and nothing the detailed
  records did not, it lives beside them in the same folder under the same
  switch and the same owner-only permissions, and it takes about a thousandth
  of the room the detail did — so the long view the records were turned on for
  survives the records themselves. A day already summarised is extended rather
  than written again. The summary is the one thing Gropius forces to the disk,
  and it does so before the records it counts are removed, so a power cut in
  the middle of a drop can leave the records and their summary both and never
  neither. The months limit does not remove summaries; what bounds them is a
  twentieth of the size limit, with the oldest days going first and the most
  recent day always kept, which at the 200 MB default is three years of them
  for ten models. The **Statistics** tab shows those days under **Earlier
  days** and says which of them have no detailed records left at all, so a
  month whose records have been dropped no longer looks like a month with no
  traffic in it. **Clear records** removes them with everything else. If
  Gropius cannot summarise what it is about to drop — an unreadable file, a
  summary it cannot write — it keeps the records rather than deleting them
  uncounted, says so on the Settings page and explains why in its own log;
  and if it is over its size limit and still cannot, the oldest file goes
  without a summary and Settings counts what that cost, because a full disk is
  exactly what stops a summary being written and a store that could not free
  its own room would make a full disk permanent. See [Retention](docs/statistics-store-reference.md#retention).
- **Merge system messages**, a per-model setting in Settings that is off until
  it is switched on. Some models refuse a conversation whose instructions are
  not all at the top, which breaks any assistant that repeats its instructions
  as the conversation goes on. For a model it is switched on for, Gropius
  gathers each request's system messages into the first one, in the order they
  were sent and separated by a blank line, and passes every other message and
  field on untouched. The merged message is the conversation's own first system
  message with its text extended, so anything else that message carries stays
  with it. It is the one thing Gropius reads of a prompt: it reads the system
  messages of requests to that model and nothing else, and keeps none of what
  it reads — nothing of a request's contents reaches the log, the model
  server's command line or any file. A request merging cannot rebuild exactly
  is passed on unrewritten instead. See
  [Merge system messages for a template-strict model](docs/system-message-merging.md);
  the rule this runs under is
  [an architecture decision](.abcd/development/decisions/adrs/2609061610102325-the-gateway-may-rewrite-prompt-content-only-to-merge-system.md),
  and an architecture test holds the reading to the single file that does it.
- Every ready model on `GET /v1/models` carries its maximum context in tokens,
  under both `context_length` and `max_model_len`, so a client can size its
  prompts instead of discovering the limit by failure. The figure is the
  architectural maximum read from the model's own configuration, not the
  window a given Mac can serve, and nothing is enforced by it; a model whose
  configuration declares no range is listed as before. The control panel shows
  the same figure on each model card, and
  [docs/models-list.md](docs/models-list.md) is a new reference page for every
  field the models list serves.
- A public page at https://intentdriven.sh/Gropius, carrying the download of
  the current release, the one-line installer and a link to the repository. Its
  title, tagline and pitch render from the project's canonical identity block
  and the rest of its copy from README.md and the getting-started guide, so the
  page says what the repository says. The release chain renders and deploys it;
  `make site` renders it locally.
- The page names the current release: its version, the day it was published,
  every file it carries with that file's size, and a link to the checksums to
  verify a download against. The release run reads the release GitHub flags as
  latest and renders the page from it, so the facts follow the release without
  anyone editing the page; a release that cannot be read costs the page those
  facts and nothing else. The page still carries no version of its own, and its
  download button still resolves the latest release. It also ships a
  content-security policy that admits nothing but its own files and the web font
  service.
- Settings holds the sampling defaults the whole machine serves with —
  temperature, top-p, top-k, min-p and a completion-token budget — with an
  optional override per model, so a fleet of clients that never set a
  temperature no longer has to be reconfigured one by one. A request that
  carries its own value still wins, and no request body is touched: the
  values are given to each model server as it starts, so a change reaches a
  model the next time it loads and the panel names the loaded models that
  must load again. Sampling is documented in three pages —
  [docs/sampling-defaults.md](docs/sampling-defaults.md) for setting one,
  [docs/sampling-reference.md](docs/sampling-reference.md) for the parameters
  and their ranges, and
  [docs/sampling-explained.md](docs/sampling-explained.md) for why there is no
  seed and why reproducibility comes from a fixed temperature.
- On an install with an API key configured, every entry on `GET /v1/models`
  also reports whether that model is `loaded`, `loading` or `not_loaded`, how
  many requests are in flight for it, and when it was last used — so a client
  can send its work to a model that is already warm instead of triggering a
  load it did not know about. The values are a snapshot taken as the list is
  built and reserve nothing. Where no key is set the listing is unchanged, and
  [docs/models-list.md](docs/models-list.md) states the values, the
  keyed-install condition, and the memory budget and eviction rules they move
  under.

### Fixed

- A model named with different capitalisation than the registry records — a
  hand-edited `preload` entry, or a call to the load endpoint — no longer
  starts a second model server for the same weights alongside the first, each
  charged against the memory budget. Repo ids now fold through one rule
  everywhere they are used as a key.

### Changed

- The app icon is redrawn as the four-form mark — a yellow triangle, a grey
  square, a blue square and a red circle on a dark tile — and `build/icon.svg`
  is now its source. The shipped icon used different shapes and colours, so the
  Dock and menu-bar icon changes with this release. The landing page draws the
  same mark, so the icon on the page is the one that arrives in the Dock.
- The server's request log records the method, path, status and duration of a
  request, and never the client's network address. A handler panic is reported
  the same way, so no line the server writes identifies a caller.

### Removed

- **Breaking:** an existing install does not find its own data after the
  rename. Before first launch, rename the support directory under
  `~/Library/Application Support` to `Gropius`, and rename the install marker
  inside its `venv` directory to match, so the private Python and MLX runtime
  is not rebuilt. Without both, the app starts empty and downloads its models
  again.

- **Breaking:** support for every macOS below 26. Gropius and the GropiusChat
  client both require macOS 26; the one-line installer refuses an older Mac
  before it downloads anything, and the bundles declare the same minimum, so
  macOS refuses to launch them there.

## [0.1.2] - 2026-09-06

### Security

Shared-cache mode (`make install-shared`) treats every other local account as
untrusted. Every state file in the shared root is now read only when it is a
regular file, without following symlinks, and with a size cap, so a planted
FIFO or link can no longer hang startup or a model launch. The process-group
ledger is trusted only when this account owns it. Removing a model deletes the
directory derived from its id, never a path read from the registry, and never
through a symlinked parent. The layout directories, download destinations and
per-model log files are created without following planted symlinks. The
shared root is adopted only when an administrator created it. The Python
runtime is refused unless it is a regular file, not writable by other
accounts, and owned by the account running it or by the administrator. With an
API key set, a loopback client must address `localhost` or `127.0.0.1` or send
the key, closing a DNS-rebinding read of the model list.

### Fixed

- A model id that differs from a known one only by letter case reuses that
  model instead of creating a second entry over the same directory, so
  removing either no longer deletes the other's weights.
- A repository whose files differ only by letter case is refused up front,
  instead of two downloads racing over one file.
- A download whose weight index names a shard the repository does not contain
  is marked failed instead of advertised as ready and failing on every load.
- A registry entry with an invalid id is skipped on load rather than served as
  a model that cannot be removed.

### Changed

- The installer verifies a download against the checksums file published on
  the same release, and every release asset carries a GitHub build-provenance
  attestation; minisign is no longer required.
- A symlinked `config.json` is refused and the server starts locked to this
  Mac; a hand-made shared cache directory is ignored. Both are explained in
  the getting-started guide.
- Releases are cut from this file: the newest dated heading is tagged and
  published on merge.

## [0.1.1] - 2026-07-29

See the v0.1.1 release.

## [0.1.0] - 2026-07-29

See the v0.1.0 release.

