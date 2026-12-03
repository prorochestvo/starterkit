# Documentation

### `AGENTS.md` is a map, not a manual (R21)

Keep a project's `AGENTS.md` short: the project map, commands, important
local overrides, and known hazards. `CLAUDE.md` is a committed relative
symlink to it, not a second file. Put detailed reusable procedures and
standards in on-demand skills and contracts. Do not copy them into each
project.

### Comments may claim only enforced properties (R35)

Security and guard comments, error text, and test messages must describe
exactly what the code enforces. Include the caller and deployment
assumptions. Do not use "any", "all", "never" or "only" without
justification. Make the claim narrower or the code stronger. Do not keep
a false claim of protection.

## Docs, specs, README, and code comments

- Docs and specs (README, `docs/`, `.agents/specs/`) state only current facts. They do not contain possible problems, alternatives, "if X is restored", "check before relying on it", or pending work. Plans contain those. Get the owner's decision on an open question before you write the spec. A spec is read again for months, and a speculative note stays there after it stops being true.
- Write a doc under `docs/` for a person who reads it one time. State the core of the problem, question, or decision, and its results. Make it as short as clarity permits, so that the reader gets to the end. Do not describe the code (the code and specs do that). Do not include history (plans and commit bodies do that). A doc is not a spec: `task-management` (`references/plans.md`) sets where agent-facing material goes.
- A README says what the project is and gives the non-obvious details of its use: what breaks if a step is skipped, and what an env var really controls. It has no decision rationale (plans, ADRs and commit bodies contain that), nothing that the repo tree shows, and no empty "Overview" text.
- Write code comments in English, and give only the non-obvious *why*. Do not repeat what the code clearly says. Exception: doc comments that a linter requires (godoc or dartdoc on exported identifiers) keep the form of the language convention. They state the purpose or usage, in one short line when the name and signature say the rest. They do not state the implementation, history, or which callers use the identifier. Preconditions and enforced guarantees are usage, not implementation. R35 controls security and guard comments. Identifiers keep their literal casing in all text.
- Before you commit a new or rewritten spec, README, or doc under `docs/`, do one review pass. The `drafting` role rephrases the document. The seats of the `doc-review` role review the result in sequence, each in a fresh context. Follow the `skill-tuner` review chain in steps 4 and 5, with the document in place of the skill diff. Use `skill-tuner` for the commands, verdicts, and round limit. This rule does not apply to code comments.
