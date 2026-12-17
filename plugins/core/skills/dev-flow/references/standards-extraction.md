Leaf of `core:dev-flow` (was skill `core:workflow`). Covers: User feedback or review yields reusable rules

# Standards extraction

A generalizable code requirement or working pattern from the owner's feedback or a review — not a
one-off for this repo — becomes a numbered `R#` rule. Rules have two homes: the
`contract-*.md` leaves of `core:engineering` (pick the leaf by task, component type, and language) and,
for rules about proving that a check or a change did what it claims,
`references/verification.md`. Draft a new rule as `R?`; number it only in the
change that merges it into a `contract-*.md` leaf or `verification.md` — the next number after
the highest in the `core:code-standards-auditor` agent's table, re-read at merge — and replace
every `R?` in that change. When the owner
corrects something, states a preference, or confirms an approach as standard, route it by
scope: the owner's global `AGENTS.md` (`skill-tuner.md` of `core:agents`, Authority, states who applies it), a
`contract-*.md` or `verification.md` rule, a public skill (a starterkit pull request,
`skill-tuner.md` step 6), a private or project skill, the project's
`AGENTS.md`, or agent memory for a machine-only fact. Never delete an existing rule
without the owner's approval.
