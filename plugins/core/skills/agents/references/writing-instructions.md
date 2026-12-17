Leaf of `core:agents` (was skill `writing-instructions`). Covers: Write and optimize instructions for AI agents — AGENTS.md/CLAUDE.md, a skill's SKILL.md and references, agent definitions, and agent specs under .agents/specs/. Use when creating or editing any of them, when a remark concerns how instructions are written ("пиши фактами", "это не инструкция, а теория"), when skill-tuner edits a skill, or when instruction files grow, duplicate content, or need review, compression, or restructuring (target 20 KiB per file). Not for deciding whether to create a skill (skill-incubator), processing a ~wtf/~ok remark (skill-tuner), or human docs and READMEs (common-contracts documentation).

# Writing instructions

An agent reads an instruction file on every task that the file covers, for months. Each line costs tokens on each read, and the agent takes it as true. Write so that the agent acts correctly without a question, and so that no line becomes false with time.

There are two modes: **Write** (create or change instructions) and **Optimize** (audit and compress existing instruction files). Both follow the rules below.

## Writing rules

- **Facts, not possibilities.** State what is true now: commands that work, values that
  hold, rules that apply. No "might", "check whether", "if X is restored", alternatives, or
  pending work — those belong in plans. Settle an open question with the owner before
  writing it down. The documentation contract in `core:engineering`
  (leaf `contract-documentation.md`) holds the same rule for docs and specs.
- **Claims match enforcement.** An instruction may promise only what something enforces
  or what the agent is told to do (the rule R35 in `core:engineering` sets for comments, applied to
  instructions); no "always" or "never"
  that nothing backs.
- **Imperative and concrete.** "Run `make verify`", not "verification should be
  considered". Name the file, command, or value; examples only where the rule alone would
  be misread.
- **Point to code; don't copy it.** For identifiers, env vars, routes, or files declared in
  code, name the declaring file instead of listing them; write down only the convention and
  the exceptions the code does not show. Do not add a check, test, or lint that compares
  instruction text with code: if an instruction must change whenever the code changes, it
  is a copy.
- **One rule, one place.** Before adding or moving a rule, search the skills,
  the contracts of `core:engineering`, and the relevant `AGENTS.md`; sharpen the covering line instead of
  adding a second, and elsewhere link to it — never copy it. When a rule lands in a
  skill, replace its other copies with a link; when editing an `AGENTS.md`, check each
  added or kept line against the skills and replace the ones a skill already states with
  a link. Where this change may not edit the file holding the copy (Who may change what),
  propose the replacement instead.
- **Why only when it prevents a wrong call.** Give the reason when an agent without it
  would "simplify" the rule away; otherwise leave it out. Decision history goes to plans,
  ADRs, or commit bodies.
- **Examples, not lists of edge cases.** Replace a long list of edge cases with a few
  canonical examples and the general rule.
- **One entry point per role.** Skills that do one job do not overlap. A skill names a
  role (`starterkit-role`), not a model.
- **Language.** Write in English. Use the controlled language that the global `AGENTS.md`
  sets (for example ASD-STE100). If none is set, use plain professional
  English. Data tokens (identifiers, config keys, scraped labels, the owner's trigger
  phrases in a description) stay byte-for-byte.
- **No secrets** — tokens, passwords, private keys, `.env` values — ever.

## Per file type

- **`AGENTS.md`** — follows R21 (`core:engineering` leaf `contract-documentation.md`) and
  `pipeline:onboard`. For the global `~/.claude/AGENTS.md`, the `core:agents` leaf `skill-tuner.md` (Authority)
  states who applies a change.
- **`SKILL.md`** — frontmatter `name` equals the directory name; `description` says what
  the skill does and when to use it, with the trigger phrases the owner actually uses (in
  the owner's language), and what it is not for when a neighbouring skill is easy to confuse. The
  body is the procedure; detail goes to `references/`, one level deep, each pointer saying
  when to read it. Scripts only for steps that must be deterministic. A skill in a
  public plugin is public: it carries no personal fact (host, account, private project,
  private path); a personal part becomes a separate private skill.
- **Specs (`.agents/specs/`)** — contracts and runbooks: exact commands, values, and
  paths.
- **Agent definitions** — role, inputs, outputs, and limits; no project facts that belong
  in the project's `AGENTS.md`. The definition caps the final report at about 1,500 tokens.

## Who may change what

The permissions in the global `AGENTS.md` govern every edit; this skill adds no permission.

## Optimize

Optimize for **useful instructions per token**, not for minimum length. The target is **20 KiB (20,480 bytes) per file**, measured with `wc -c`. It is a project target, not a platform limit. If essential content is larger, report the excess rather than deleting critical instructions.

### Scope

- Read each requested file (root and nested `AGENTS.md`/`CLAUDE.md`, `SKILL.md`, specs) completely, with the documents that it refers to. Inspect the code or the referenced documentation before you call content redundant or derivable.
- Keep project-specific overrides and the separate audiences of `CLAUDE.md` and `AGENTS.md`. Never assume that an agent that loads one also loads the other.

### Keep, move, remove

Keep the project map, architecture, ownership boundaries, entry points, hard rules, security invariants, exceptions that are not obvious, operational constraints, short conventions, essential build, test, and deploy commands, and pointers with their trigger. Move or remove:

- reusable cross-project workflows and conventions → **propose** a skill (for example the contracts of `core:engineering`); never silently make a project rule global;
- detailed architecture, API or protocol contracts, runbooks → version-controlled specs or docs, with a link;
- TODOs, temporary work, deferred refactors → issues or plans; incident chronology and past decisions → ADR or history, if still useful;
- lists of items that code declares → a pointer to the declaring file ("Point to code"); remove each check that ties instruction text to code, or propose the removal if the check is in project code;
- duplicate instructions and long examples → one authoritative statement plus a link.

Do not use agent auto-memory as a replacement for durable, version-controlled project rules.

### Procedure

1. **Discover:** find the instruction files, their scopes, their sizes in bytes, and the materials that they refer to.
2. **Classify:** label each section `KEEP`, `REMOVE`, `REWRITE`, or `MOVE`. For a list, consider a common convention plus exceptions; do not delete lists automatically.
3. **Check recoverability:** cut only what an agent can reliably get again from code or an accessible linked source. If it cannot, keep the content or prepare an authoritative destination.
4. **Report:** the current and projected size of each file, the changes with the highest impact, the exact text or diff of each removal or rewrite, the destination of each move, and the uncertainties. Flag security-sensitive changes.
5. **Apply:** by default, wait for approval of the proposed set. If the owner explicitly requests direct optimization, apply safe changes without more confirmation, and ask about ambiguous or high-risk removals. An approved batch does not need confirmation for each block.
6. **Review changes:** compare the complete diff with the originals. Check each removal, rewrite, and move for lost requirements, changed meaning, broken precedence, missing exceptions, scope expansion, and unintended edits. Confirm that extracted skills and specs keep the full contract and that the intended agent can find them. Fix the findings and review the diff again.
7. **Verify:** read the edited files again. Check links, identifiers, commands, rule precedence, and that the intended agents can reach the referenced instructions.

### Non-negotiable safeguards

- Never delete security, authentication, or authorization invariants, data ownership boundaries, fail-closed rules, or content that the owner explicitly asked to keep, only to meet the target.
- Keep exact commands, identifiers, data tokens, exceptions, and meaning. Do not silently weaken a requirement.
- Never claim that a moved rule is available until its destination exists and is reachable. If a file move is not approved, propose the move and keep the source intact.
- If both formats exist together, do not replace one with only a reference to the other unless that agent can access it.
- Do not change application code as part of this optimization.

### Output

Respond in the owner's language; persistent files follow the writing rules above (English). Summarize the files inspected, original → final byte sizes, savings, removed, rewritten, and moved content, new reference paths, review results and fixes, unresolved decisions, and files still above 20 KiB.
