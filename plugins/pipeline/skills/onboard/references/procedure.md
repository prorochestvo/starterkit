Procedure of the `pipeline:onboard` slash command; also read through the `core:agents` router. Covers: Verify and finish wiring a project into the starterkit - fresh install after install.sh or migration of an existing project. Checks marketplace wiring, permissions, legacy agents/commands, AGENTS.md shape, plans layout, agent memory, and gitignore; fixes the mechanical parts, reports what needs a human call.

Run the onboarding checklist below on this project. **Fix the mechanical items
directly. Put the judgment items in an open-items list** for the owner. End with a
status table (✅ / 🔧 fixed / ⚠️ needs decision) and the open-items list.

The legacy components differ per repository (some have `.claude/commands/`, some do
not; memory directories can be incomplete). Before each removal or rename, check that
the path exists. Never assume the full set or stop the run for one missing path.

## 0. Branch & sync (do this first)

- Run `git fetch`. Record the remote default branch AND the branch with the active
  work: they can differ (for example, a `v1` branch has the work). The Claude setup can be on only one branch: **migrate
  the branch that has the setup and the active work.**
- Run `git pull --ff-only` on the target branch before you change a file. Report dirty
  files and unpushed commits; do not work around them.
- If the active work is on a different branch from the migrated one, plan the merge
  into that branch. In a CLAUDE.md conflict, keep the project facts of the work
  branch.
- Report remote problems: a renamed repository (update the origin URL) and
  PR-protection on the target branch (a push can need an owner bypass: ask whether to
  push directly or to open a PR).

## 1. Marketplace wiring (mechanical)

- `.claude/settings.json` exists and is committed (check that the project's
  `.gitignore` permits it) and contains `extraKnownMarketplaces.starterkit` and
  `enabledPlugins` for `pipeline@starterkit`, `knowledge@starterkit` and the stack
  plugin of the repository (`go.mod` → `stack-go`, `pubspec.yaml` → `stack-flutter`,
  `build.sbt` → `stack-scala`).
- If the file is absent, tell the owner to run `install.sh <stack> .` from the
  starterkit repository (do not build it by hand). `install.sh` has no Scala stack.
  For a Scala repository, put the missing file in the open-items list. If keys are
  missing, add them.

## 2. Permissions (mechanical + report)

- Apply the `pipeline:sync-permissions` procedure
  (`${CLAUDE_SKILL_DIR}/../sync-permissions/references/procedure.md`): merge the canonical fragments by
  addition only, and report the added entries and the local extras.
- Mark dangerous wide entries in allow lists as ⚠️: `Bash(git *)`, `Bash(ssh *)`,
  `Bash(rm *)`, and `WebFetch`/`Read` for wide paths. Recommend the narrow canonical
  entries. Do not remove an entry without the owner's decision.
- Mark allow entries for commands that cost money (paid APIs, deploy triggers) as ⚠️.
- If `.claude/settings.local.json` exists, report the entries that the canon now
  covers (safe to remove) and the dead entries (paths to renamed or removed projects,
  one-session approvals). Remove entries only with the owner's approval.

## 3. Legacy agents and commands (judgment)

- **Keep the useful content before you delete.** Read each legacy agent and section,
  and sort its content three ways. A *project fact* goes into a CLAUDE.md section:
  ALL roles see it there, not only one agent. A *general rule* for every project:
  propose it for the starterkit canon (stack conventions or a knowledge skill).
  Delete the rest. Example: a rule for the location of test-only code went into
  `core:engineering` leaf `go-conventions.md`.
- If `.claude/agents/*.md` files duplicate pipeline roles
  (architect/engineer/reviewer/testdoctor under any name, such as `gocode-*`,
  `site-*`, `flutter-*`): ⚠️ recommend deletion after you keep the useful content.
  The plugin supplies the roles.
- For specialist agents of the project: ⚠️ recommend this: project facts go into a
  CLAUDE.md section, and the method and the principles go into an existing knowledge
  skill (or a new skill that you propose for the starterkit). Keep an agent only if it
  is a really different *role*, not knowledge plus facts.
- If `.claude/commands/new-plan.md` or `complete-plan.md` exists, recommend deletion:
  the pipeline skills replace them.
- **Project-local skills are not legacy: keep them.** They are in `.agents/skills/`.
  `.claude/skills` is a committed relative symlink to `../.agents/skills`, so Claude
  Code finds them. If `.claude/skills/` is a real directory and `.agents/skills/`
  contains only `.gitkeep`, remove each `.gitkeep` file by name (`git rm <path>`, or
  `rm <path>` when untracked), then remove the empty directories with `rmdir`, deepest
  first, so that `git mv` does not nest. If `.agents/skills/` contains other files,
  stop: the owner decides how to merge them. Then run
  `mkdir -p .agents && git mv .claude/skills .agents/skills && ln -s ../.agents/skills .claude/skills`
  and change the `.claude/skills/` path references to `.agents/skills/`. Make sure that
  the `.gitignore` policy permits `.agents/skills/` and the link. Git sees the link as
  a file, so under `.claude/*` it needs `!.claude/skills` without the trailing slash:
  `!.claude/skills/` includes only a directory and drops the link without a message.
  To confirm, `git ls-files -s .claude/skills` must show mode `120000`.

## 4. AGENTS.md shape (judgment)

- `AGENTS.md` is the regular file, and `CLAUDE.md` is a relative symlink to it
  (`CLAUDE.md -> AGENTS.md`), so that Codex and Claude Code read one source.
  Mechanical fix: only `CLAUDE.md` exists → `git mv CLAUDE.md AGENTS.md && ln -s AGENTS.md CLAUDE.md`;
  only `AGENTS.md` exists → add the link; `AGENTS.md` is a link to `CLAUDE.md` →
  `git rm -q AGENTS.md && git mv CLAUDE.md AGENTS.md && ln -s AGENTS.md CLAUDE.md`;
  both are regular files and identical → replace `CLAUDE.md` with the link; both are
  different → stop and show the diff: the owner decides how to merge them. Commit this
  fix alone, apart from all content edits.
- No `<...>` placeholder remains. In a fresh install, help the owner fill each one
  from the real repository: versions, layers, routes, env vars, deps.
- No section repeats stack-plugin conventions (test structure, declaration order,
  error-contract boilerplate, code organization, godoc rules). If one does, recommend
  one pointer line in its place. Keep only the overrides and additions of the project.
- **State each override of the canon explicitly; never keep a silent override.** The
  pointer line says "where this file contradicts the skill, this file wins", and each
  override names what it overrides (for example, stdlib-only testing, no testify).
  A later session can revert a silent override to the canon.
- The file has the **Working agreement** section in the delta form below. It must not
  repeat the pipeline: no step lists, agent names, focus definitions, severity tables or
  `.agents/plans/` layout. Replace such text with the form. Keep the heading exactly
  `## Working agreement`.

  ```markdown
  ## Working agreement

  Plan-first pipeline; the canonical procedure is the `pipeline:working-agreement` skill — load it
  before starting non-trivial work. Project delta:

  - **Gate:** <the project's exact gate command>
  - **Review focus:** standard staged set — see `pipeline:working-agreement`.  |  OR:
    override / escalation — <focus name>: <what it hunts>
  - **Branching:** standard — `dev` is the integration branch  |  OR: <the project's model>
  ```

  The bullets hold only the real delta: the gate command with its caveats, focus
  overrides, and the branching model with its consequences. When the delta is standard,
  keep the block: it shows that the repository uses the pipeline. For an older pipeline
  (three focused parallel code reviewers, a code review without the `code-review-external` reviewer, Blocker/Major scales): ⚠️ recommend the standard block. Keep
  deliberate project overrides (for example a domain-specific reviewer focus) as named
  overrides.
- The build, test and lint gates are documented and **pass**: run them. A failed gate
  is a ⚠️ finding, not a blocker.

## 5. `.agents/` layout (mechanical)

- If a legacy root `plans/` exists, migrate it in two commits:
  1. **Move.** If `.agents/plans/` contains only `.gitkeep` files, remove each
     `.gitkeep` by name (`git rm <path>`, or `rm <path>` when untracked), then remove
     the empty directories with `rmdir`, deepest first: an empty directory makes
     `git mv` nest the tree. If `.agents/plans/` contains other files, stop and report
     both trees: the owner decides how to merge two numbered trees. Move a root
     `plans/documentations/` to `.agents/specs/` first, then run
     `mkdir -p .agents && git mv plans .agents/plans`. Commit the moves alone, so that
     `git log --follow` keeps the history of each file.
  2. **Re-point.** Change the `plans/` path references in `CLAUDE.md`/`AGENTS.md`,
     `.claude/` and `.agents/` to `.agents/plans/`. Commit it separately.
- `.agents/plans/`, `.agents/plans/completed/`, `.agents/plans/history/`,
  `.agents/plans/backlog/`, `.agents/specs/`, `.agents/scripts/`, `.agents/skills/` exist
  (create an absent one with `.gitkeep`). `.claude/skills` is the link to
  `../.agents/skills` (absent → `ln -s ../.agents/skills .claude/skills`).
- Stale active plans (`.agents/plans/*.md`, either `YYMMDD.NNNN.slug.md` or legacy
  `NNN-slug.md`, for work that shipped or died): ⚠️ list them. Completed →
  `pipeline:complete-plan`; abandoned → `.agents/plans/history/`.

## 6. Agent memory (mechanical + judgment)

- Rename `.claude/agent-memory/<old-agent-name>/` directories of renamed agents to the
  pipeline names (`architect`, `engineer`, `reviewer`, `testdoctor`), so that the
  memory is kept. An agent of the fixer or doctor type becomes `testdoctor`.
- Read the memory files. Keep `feedback_*` files with live rules (verify their claims
  against the code, not from memory). For `project_*` files about completed or
  abandoned work: ⚠️ recommend deletion. Update each `MEMORY.md` index after a change.
- **Decide and record the memory tracking policy.** Gitignored memory is machine-local
  (the default). Committed memory (the `.gitignore` exception `!.claude/agent-memory/`)
  goes to all machines: use it when the memory has real content and several machines
  work on the repository.

## 7. Hygiene (mechanical)

- `.gitignore` contains `.claude/settings.local.json`, `.DS_Store`, and the stack's
  build, scratch and log directories (`build/`, `tmp/`, `logs/` for Go).
- Delete `.DS_Store` files. Report artifacts that remain from renamed or removed
  projects.

## 8. Other machines (report)

For each other machine that works on this project (laptop, Raspberry Pi, servers),
the open-items list must name these steps, because machine-local state is not in the
repository:

- Run `git pull` on the migrated branch.
- Rename the untracked `.claude/agent-memory/<old-name>/` directories there also. Each
  machine has its own copies when memory is gitignored.
- Register or update the marketplace (`claude plugin marketplace add/update`) and
  update old plugin caches. If the owner asks, remove the covered and the dead entries from the
  `settings.local.json` of that machine.

## 9. Final verification

- Make sure that the session sees the pipeline agents and the stack and knowledge
  skills. A new shell can need one interactive `claude` start, in which the owner
  accepts the trust dialog and the marketplace install prompt. Until then, headless
  runs skip permissions.
- Print the status table and the open-items list of ⚠️ decisions.
