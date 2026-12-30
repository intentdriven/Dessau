# AGENTS.md — how to work in this repository

<!-- BEGIN ABCD -->
<!--
  Managed by abcd (Agent-Based Configuration for Development).
  Do NOT hand-edit content inside the abcd-managed fences — `/abcd:ahoy`
  silently overwrites this block on drift (per itd-3). Per-repo rule
  customisation goes in <repo>/.abcd/rules.json instead, and machine-wide
  customisation in ~/.abcd.noindex/rules.json.
-->

## abcd rule loader

This repository uses the abcd modular rules loader. On `UserPromptSubmit`, a hook
recall-matches the prompt against keyword triggers declared in the plugin-bundled
default domains, the machine's `~/.abcd.noindex/rules.json` and `<repo>/.abcd/rules.json`,
and injects only the matched domain rules, then the memory it recalls —
instead of the full ruleset every turn.
A prompt that matches no domain injects no rules. Output stays under the host's
10,000-character cap: a domain that does not fit shrinks to its first rule or the
command alone, or waits a turn.

- Inspect rules: `abcd rules` renders the active set; `abcd rules <DOMAIN>`
  (case-insensitive) scopes to one domain.
- Per-repo overrides: edit `<repo>/.abcd/rules.json`. It is
  `{"schema_version": 1, "disabled": false, "domains": {}}` — add a domain key to
  override a default per-field (e.g. `{"ROADMAP": {"state": "dormant"}}` silences
  it while keeping its rules) or to declare a custom domain
  (`{"recall": [...], "rules": [...]}`). A domain left with no rules at all
  (`{"rules": []}`, or a custom domain declared without any) is SKIPPED with a
  diagnostic on stderr naming it — it would otherwise inject a heading-only
  block, which reads as a domain that says nothing. The rest of the file still
  loads; `{"state": "dormant"}` is the way to silence a domain deliberately.
- Machine-wide overrides: `~/.abcd.noindex/rules.json` takes the same schema and holds
  the conventions shared by every repo on the machine. The layers apply in
  order — bundled defaults, then `~/.abcd.noindex/rules.json`, then
  `<repo>/.abcd/rules.json` — each replacing a field wholesale, so the repo wins
  a field both set and a repo `dormant` state or kill switch holds against a
  user layer. The file is read only when it is a regular file this account owns
  that no one else can write, within 256 KiB; a file failing that, or failing to
  parse or validate, fails the load loudly and the hook injects nothing. Absent,
  it costs nothing and nothing is created; a `HOME` or `~/.abcd.noindex` this account
  cannot search reads as absent. A dotfiles-symlinked `~/.abcd.noindex` can never host
  a `rules.json`: the file is refused behind a symlinked `~/.abcd.noindex`, and only a
  symlinked `~/.abcd.noindex` with no `rules.json` in it is spared, reading as absent.
- Provenance: a domain an override names (rules replaced, state changed, or a
  custom domain) renders as `## NAME (user override)` or
  `## NAME (repo override)`, after the last layer that named it, wherever it
  appears: the injected block, `abcd rules`, and the hook's diagnostic;
  `abcd rules --json` carries `"source": "user"` or `"source": "repo"` for it
  and `"source": "bundled"` for an untouched default.
- Kill switch: set `"disabled": true` at the top of `.abcd/rules.json`; at the
  top of `~/.abcd.noindex/rules.json` it silences every repo on the machine, and no repo
  file re-enables it.
- Foreign-uid roots: the loader and the shell guard read `.abcd/` from the
  repository root resolved for the session, never from a directory above the
  working tree. Where git cannot answer for that tree — a checkout owned by
  another uid, a container bind mount — the root is recovered from the `.git`
  marker instead, and a root the caller does not own is REFUSED: the session
  takes its own working directory as the root, nothing above it is read, and one
  line on stderr names what was refused. The refusal bounds the walk, not the
  working directory: a `.abcd/` there is still read, so a session started AT the
  refused root reads that root's configuration, over `~/.abcd.noindex/rules.json` for
  the rules. Re-admit such a checkout deliberately, from
  an account you control:
  `mkdir -p ~/.abcd.noindex && printf '%s\n' '<checkout>' >> ~/.abcd.noindex/trusted-roots`
  (one absolute path per line; `#` starts a comment). Only your home declares
  it — a file inside the checkout can never vouch for the checkout.
- Explicit activation: start a prompt with `*<DOMAIN>` (e.g. `*COMMITTING`,
  `*PII`) to inject that domain unconditionally — overrides a `dormant` state,
  but never the kill switch.

### Default domains

`COMMITTING`, `DOCUMENTATION`, `ROADMAP`, `ISSUES`, `INTENTS`, `LIFEBOAT`, `PII`,
`OPINIONS`, `LOAD`, `SHELL`, `GRILL`, `SCRATCH`, `LEAVING`, `ANSWERING`. Each carries recall keywords and rules, bundled in the
binary; a repo overrides them per-field via `.abcd/rules.json`.
`OPINIONS` points at the canonical conventions under
`.abcd/development/principles/` rather than copying them. `LOAD` carries the
trust rule for load experiments: one owned process group killed together through
a re-checked handle and never by pattern, clean proven by what is running, and
explicit consent with a cap below the core count on a live development machine;
and the load gate a preflight waits at: as many whole runs at once as the
person's own `load.preflights` in `~/.abcd.noindex/config.json` allows (one by
default, four at most, never a repository's), a test of a few named
packages on its own limit, giving an overdue whole run five minutes at most, race stages kept apart among
checkouts with the race gate (one at a time per account, or `load.race_runs`,
and across accounts all but a narrow window), and no test stage started under memory
pressure at or above the person's own floor.
`SHELL` is generated from the hazard registry `abcd guard` enforces, and recalls on
the commands it names (`rm`, `git push`, `pkill`, …) and on shell work. Ahead of time
it sends a line about the guard and the rules that only warn; what the guard refuses,
an unprovable delete included, reaches the agent at the refusal, and `abcd rules
SHELL` lists every rule. With the guard off, it sends what fits.
`GRILL` carries the asking rules every abcd interview follows (one thing at a
time, the thing being decided quoted in full before the question, options that
widen rather than recommend); it is generated from the same limits the question
check in `abcd guard hook` enforces, and recalls on words of asking and
choosing, so it lands in most sessions. A repository that does not want it
silences it with `{"GRILL": {"state": "dormant"}}` in `.abcd/rules.json`.
`SCRATCH` says where a session's working files go: what is rerun or read later
goes in the main checkout's `.abcd/.work.local/scratch/` (or `logs/`) or under
`~/.abcd.noindex/`, never in a linked worktree's local tier, which `git
worktree remove` deletes; a commit message stays in its worktree's tier. A test
copy, or other file an agent reads back, goes in a directory it makes under
`~/.abcd.noindex/`, keyed on the root-commit SHA (`mktemp -d`, or a mkdir that
fails if the name exists), never a shared conventional name, removed by its exact
path, and never in the host's shared scratchpad, not even for one turn. Its
second rule sends an agent to abcd's commands before it writes a helper script.

### Reset triggers

`SessionStart` and `PreCompact` clear the per-session dedup ledger, so a matched
domain re-injects on the next prompt (the event-driven refresh that recovers
after compaction). Within a session a domain still in force whose rules were sent is not
re-injected unchanged, short of the backstop; one that leaves the active set (deleted, renamed, made
dormant, or a `*<DOMAIN>` activation the next prompt does not repeat) is
injected again when it returns.

For internals see `.abcd/development/brief/05-internals/03-configuration.md`.

<!-- END ABCD -->

Download MLX models on your Mac and serve them to the rest of your network — an OpenAI-compatible endpoint, in a menu-bar app.

## What this repository is

Dessau is a Go menu-bar app for Apple Silicon Macs (module
`github.com/intentdriven/Dessau`, Go 1.25). It downloads MLX models from
HuggingFace and serves them over an OpenAI-compatible API to the local network.
Entry point: `cmd/dessau`. Packages live under `internal/` (`app`, `capability`,
`config`, `discovery`, `gateway`, `hub`, `registry`, `runtime`, `ui`, plus the
`archtest`/`mlxtest` test packages). `client/` holds a small Swift chat client
built separately via `client/build.sh`. `docs/` is user-facing documentation;
`build/` holds packaging assets.

## Build, test, lint (verified)

```sh
make test                                  # go test -race ./...  — the full suite
go test -race -run TestDownloadResumesFromPartialFile ./internal/hub/   # a single test
make build                                 # dev binary at bin/dessau
make app                                   # signed .app bundle in dist/
gofmt -l .                                 # must print nothing
go vet ./...
```

CI (`.github/workflows/ci.yml`) gates on: `gofmt -l .` (must be empty),
`go build ./...`, `go vet ./...`, `go test ./...`,
`go test -race ./internal/...`, gitleaks (full history), and zizmor.
`make run` starts the server headless in the foreground for development.
On Linux (ci.yml's `linux` job) `go vet ./...` and `go test ./...` run, with
`*_linux.go` counterparts for the macOS-only parts and macOS-only tests
skipping with a reason — set `TMPDIR` to a 0700 directory with no
world-writable ancestor first, as the job does, or the stats store refuses
`/tmp`; behaviour is verified only on macOS, and `make app`, signing and the
Swift client build only there.

## Boundaries

- Trust boundaries — changes here need an adversarial security review before
  they land: `internal/gateway` (network input), `internal/hub` (remote
  downloads), `internal/runtime` (subprocess management), `internal/config`
  (file parsing), `internal/capability` (executes `sysctl` to read this Mac's
  memory, which the pool's default budget and the app's ceiling are worked out
  from).
- Read `.abcd/development/decisions/DECISIONS.md` before touching model
  routing or the runtime: it records empirically verified constraints (the
  request's `model` field is a load instruction the gateway must rewrite;
  `HF_HUB_CACHE` must exist; `HF_HUB_OFFLINE=1` on child processes).
- Dessau serves from one macOS account and keeps everything in that account's
  own data root; other accounts, on this Mac or elsewhere, reach it over the
  network and never need the model files — do not add a machine-wide root.

## Definition of done

- `make test` green, `gofmt -l .` empty, `go vet ./...` clean.
- Every new behaviour has a test that was watched to fail before the change
  and pass after; bug fixes start with a failing reproduction.
- User-facing changes are reflected in `README.md` / `docs/`.

<!-- working-conventions 2026-07-29 -->
## Working conventions

- **Working state lives in three tiers.** `.abcd/development/` is the durable,
  committed record (decisions in `decisions/`, promoted to MADR ADRs as
  `decisions/adrs/NNNN-title.md` when architecture-shaping; dated plans and
  research notes as `YYYY-MM-DD-topic.md`). `.abcd/work/` is committed shared
  working state: `CONTEXT.md` (orientation for a fresh session), `decisions/`
  (one file per decision), `issues/` (the issue ledger — folder membership is
  the status signal). `.abcd/.work.local/` is gitignored,
  per-machine ephemera: `NEXT.md` handover, `scratch/`, `logs/` — runtime
  artefacts (logs, traces, scratch output) go here, never in tracked
  directories.
- **Decisions:** one file each in `.abcd/work/decisions/`, recorded with
  `abcd decide "<text>"` at the time the decision is made and never edited
  after; a correction is a new decision. `.abcd/work/DECISIONS.md` is frozen
  earlier history: read it, add nothing to it. Promote architecture-shaping
  decisions to an ADR. An ADR is
  never edited once ratified: a change of mind is a new ADR that supersedes it,
  linked in both directions, and the old one changes only its status fields.
- **Pre-1.0 means no migration code.** Breaking changes to `config.json`, the
  registry or the statistics files are acceptable while the version is below
  1.0.0; testers re-create state. Do not add compatibility shims or migration
  paths for them; say `impact: breaking` in the record and the changelog.
- **Tooling findings do not live in this ledger.** A finding about abcd itself
  (a missing lint, a false positive, a verb the binary lacks) goes to the
  gitignored `.abcd/.work.local/for_abcd/` notes, never to `.abcd/work/issues/`.
- **Docs:** `docs/` is user-facing only — one Diátaxis type per page (tutorial,
  how-to, reference, or explanation), present tense only (what IS; history
  lives in git). User-facing prose in British English; identifiers, code
  comments, strings, and commit messages in US English. No stray markdown at
  the repo root beyond README, AGENTS, CHANGELOG, CONTRIBUTING, SECURITY,
  LICENSE, ACKNOWLEDGEMENTS. Agent instructions live in this file alone: no
  other tool's conventions file is added beside it.
- **Names.** The committed name guard rejects superseded product names in
  user-facing content. Use the current name, or a generic term.
- **Privacy:** no absolute local paths, real hostnames, usernames, emails,
  tokens, IPs, or private repository names in anything committed —
  repo-relative paths only.
- **Examples and user stories** use the personas Alice, Bob, and Carol — never
  other names. Refer to the maintainer as they/them in every artefact.
- **Git:** never commit or push without being asked. Substantive work goes on
  a branch with a PR; small atomic commits with conventional prefixes
  (`feat`/`fix`/`chore`/`refactor`/`docs`/`test`), body explains why. Never
  force-push, never `--no-verify`. New dependencies need explicit sign-off
  before they are added.
- **A queued PR is never pushed to again.** `main` sits behind a merge queue;
  once auto-merge is armed, the queue merges the head it enqueued and a later
  push can be dropped without a word (PR 61, 2026-09-18). Further work goes
  in a new PR, and before a merged branch is deleted its head is checked to
  be an ancestor of `main`.
- **The commit gates live in `.githooks/`** (`git config core.hooksPath
  .githooks`): `pre-commit` refuses a commit whose author or committer
  diverges from the identity you recorded on your own machine under
  `~/.abcd.noindex/` (`abcd ahoy install` records it; the repository names
  nobody) — a record that is present but unreadable blocks, and with no record
  the hook says the identity was not checked — and then runs the private name
  guard.
- **Releases and tags are kept on different terms.** Only the current release
  stays published; an older one is deleted once it is superseded, and its TAG
  is kept. The tag is what makes a previous version investigable — it can be
  checked out, diffed and rebuilt — while a published release exists to be
  installed, and only the current one needs to be. Deleting a release destroys
  its built assets permanently, so it is deliberate and never takes the tag
  with it (`--cleanup-tag=false`). Never delete the current release:
  `install.sh` resolves `releases/latest`, so the documented install command
  stops working the moment none is published.
- **A merged branch is deleted, locally and on the forge.** What survives a
  branch is its commits on `main`; the branch itself is a handle that has done
  its job. Check content rather than the merged flag before deleting: a
  squash-merged branch is not an ancestor of `main` even though its work is in
  it, and a record that moved folder — an issue from `open/` to `resolved/` —
  reads as a file the branch has and `main` lacks. Never delete a branch a
  worktree holds.
- **Three surfaces, and they are not interchangeable.** Go is the power tool
  and carries the whole of the functionality; the terminal is a legitimate
  place for the person running a server to reach it. The web control panel is
  the accessible layer, carrying the most important settings, and it must be
  kept in sync with what Go can do — a Go capability with no panel equivalent
  is a gap, not a feature tier. `config.json` is a third surface, hand-editable
  by design: a save must never be refused over a setting the operator did not
  touch, which is a wedge this repository has built three times. Swift is the
  client and only the client; someone using the chat application never sees the
  server side. The sync obligation is armed the way every other cross-surface
  promise here is — a test, not a habit.
- **A build-provenance attestation is not a signature.** User-facing prose
  never calls a release "signed" on the strength of checksums or attestation:
  the bundles are ad-hoc signed, not notarised, and neither control is visible
  to Gatekeeper. Say what is true — verified against published checksums — or
  say nothing.

<!-- /working-conventions -->
