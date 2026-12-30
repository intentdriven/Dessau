# Decisions

One file per decision, dcn-<id>-<slug>.md, each opening with its date. Record
one with abcd decide "<text>" --no-rule-text (--rule-text <path> in place of
that flag for a text it changes on who approves or does an act), which adds a
new file and edits nothing else, so two branches that each record a decision
merge cleanly. List them, newest first, with abcd decide. Correct an earlier decision by recording a new one,
never by editing the old file. Architecture-shaping decisions graduate to an
ADR under ../../development/decisions/adrs/ (abcd decide --adr).
