# Every claim has one home

## The rule

> Every claim has one home: each fact, rule, behaviour and list in the record
> is written in one place, and every other place that needs it names that
> place instead of restating it; a one-line pointer, a generated copy with a
> matching check, and history kept in git and the ADRs are not second homes —
> see .abcd/development/principles/every-claim-has-one-home.md.

## Why

This repository has paid for second homes, and the records name the figures.

`iss-2609190029273153` found the control panel's memory-budget warning copied
word for word from the server's Go source, and the eviction-grace hint restating
a rule and both its defaults. A test covered the hint, but it restated the rule
too, so all the copies could drift together and stay green.
`iss-2609190045306656` found the same two defaults written out a third time, as
placeholder text in the panel's markup. Both were settled the same way: the
panel states only figures the server sent, and the sentence is one constant both
surfaces share.

`iss-2609190254515481` found the request read bound written as thirty seconds in
two source files, with prose calling it one number and nothing holding the two
equal.

Records drawn on: `iss-2609190029273153`, `iss-2609190045306656`,
`iss-2609190254515481`.

## How to apply here

- A default or a limit is a Go constant, and the panel reads it from the
  snapshot rather than restating it.
- The project's name, tagline and pitch are written in
  `.abcd/development/IDENTITY.md`. The surfaces that show them are listed in
  `.abcd/positioning.json`, and `abcd lint identity` compares them.
- Instructions for agents are written in `AGENTS.md` and in no other tool's
  conventions file.
- A decision is one file in `.abcd/work/decisions/`. The frozen
  `.abcd/work/DECISIONS.md` is history, not a second place to write one.
- Before a second copy is written, name the first one instead. Where a copy
  cannot be avoided, a test that reads both comes with it.
