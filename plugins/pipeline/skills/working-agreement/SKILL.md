---
name: working-agreement
description: The canonical plan-first pipeline - plan with its own review cycle (parallel reviewers, then codex), implement, gate, staged review (parallel reviewers, standards audit, external reviewers), one-commit completion with cleanup - plus per-role model/effort assignments, collective blocking decisions, and the delta form a project's CLAUDE.md keeps instead of restating it. Load before planning, implementing, reviewing, or completing non-trivial work in a repo whose CLAUDE.md carries a "Working agreement" block - writing or reading a .agents/plans/YYMMDD.NNNN.slug.md, recording or triaging a side-question in .agents/plans/backlog/ (the plan and backlog rules themselves live in the task-management skill), invoking pipeline:new-plan or pipeline:complete-plan, launching architect / engineer / reviewer / testdoctor agents, running the project gate before review, or deciding how many parallel reviewers to run.
---

# Working agreement

This skill is the procedure for each non-trivial change and the contract of the four
pipeline agents. A project's `CLAUDE.md` does not repeat it: it has only the project
delta (gate command, focus override, branching).

This agreement and the pipeline agents name skills by their bare name
(`task-management`, `workflow`, `cli-git`, `ai-codex`, ...) and call commands
(`plan-name.sh`, `starterkit-role`, `codex-limits.py`, ...). These come from the `core`
plugin, on which `pipeline` depends: the skills as `core:<name>`, the commands on the
`PATH` of the Bash tool. If they are absent, install core@starterkit.

## The pipeline

1. **Plan** — the `architect` agent writes `.agents/plans/YYMMDD.NNNN.slug.md`
   (create it with the `pipeline:new-plan` skill). Do not edit source files before a
   plan exists. The plan must be executable without a wait for the owner: take each
   decision that it needs, and record its reason and reversal path. When the plan is
   ready and has no open implementation questions, review it in two rounds:
   - **Claude plan review** — 2-3 parallel `reviewer` agents review the plan, each
     with one focus. The findings go back to the architect. Repeat until the plan is
     approved.
   - **External plan review** — one external review by the
     `plan-review-external` role (through `ai-codex` when its lane is `codex`),
     effort high. Apply its recommendations, or record why you rejected one.
2. **Code** — the `engineer` agent executes the tasks of the plan with tests. It
   drives the `implementer` role, which writes the code (effort medium). The
   engineer then verifies the code and runs the gate. When the implementer cannot run
   (quota, auth, no binary, or the role is `none`), the engineer writes the code
   itself: this is the `implementer-fallback` role, the model of the engineer.

   Put side tasks and details that do not block the work in
   `.agents/plans/backlog/`, one file each, and continue the cycle. Resolve a real
   blocker collectively (see **Blocking decisions**); do not stop for the owner. The
   project gate must pass before review. If the gate fails at any stage, give the
   work to the `testdoctor` agent first. Chain gate and commit with `&&`, never `;`.
3. **Review** — three phases, in this order. `workflow/references/review.md` is the
   home of the review procedure and takes precedence for commit cadence and standards-audit
   routing:
   - **Parallel reviewers** — start the `reviewer` agents in parallel in ONE
     message. Each prompt names its focus and the changed files (standard: correctness
     and tests, security and operations, architecture and performance). **Fix P0
     findings immediately, without a question.** Then one reviewer alone checks the
     changed lines again.
   - **Standards audit** — when the parallel reviewers have no open finding, the
     `core:code-standards-auditor` agent checks the change against the owner's R#
     rule set as a separate sequential pass. Fix its P0-P2 findings in the same pass
     and file P3 and "Worth a look" in `.agents/plans/backlog/`: the goal
     is code that reads as if the owner wrote it. The owner keeps adding rules to
     that set. Never skip this audit and never ask whether to run it.
   - **External review** — follow `workflow/references/review.md` for the
     `code-review-external` role, contested blockers (the tie-break) and escalation.
   At each phase, put a finding that does not block the implementation in
   `.agents/plans/backlog/` with its severity. Do not stop the cycle for it or drop it.
4. **Commit** — commit before each reviewer. At completion, squash the intermediate
   commits into one commit per plan, with a linear history. Use a different shape only
   when atomicity requires a split. Then remove each temporary object that the task created (scratch files,
   work branches, tags, worktrees) and move the plan with the
   `pipeline:complete-plan` skill.

## Background execution & context hygiene

Pipeline work never uses the foreground. Start each stage (architect, engineer,
parallel reviewers, standards audit, external reviewers) as a background subagent, so
that the main thread stays free for the owner. Report each completion as it occurs.

A stage waits in its turn only for local work that it started (a gate, a build,
Codex). Wait for the process to exit, not for text in a log. Set one deadline for the
whole wait, retries included. At the deadline, stop the process and hand back. A loop
that stops only on a match is forbidden. Hand back every other wait: CI, a remote job,
a deploy, another agent, or the owner. A local command that watches remote work
(`gh run watch`, `ssh`) is such a wait. Do not poll, watch or sleep for it.

Hand back once per run. Stop each local monitor for handed-back work, including its
child processes, before you report. For other local work, wait only until its deadline.
At the deadline, stop the command and its child processes. Check that the processes have
exited. If a process remains, give its identifier to the coordinator in the report.
The last line of the report is exactly one of `STATE: DONE`,
`STATE: WAITING <handle> next=<action>`, `STATE: BLOCKED <reason>`,
`STATE: FAILED <reason>`. A handle is a thing that the coordinator can check: a pull
request, a run id, or a remote job id.

The coordinator owns each wait and the step after it. Set a deadline for each stage
and each `WAITING` (usual duration plus 50%). Start one background `sleep <seconds to the deadline>`;
a stage notification can end the wait sooner. When it exits, read the state at the handle; a stage that has not reported is a stall
(below). An exit or a notification is not the state. If a `WAITING` has no result, or you
cannot read its state, do not do `next`. Set the deadline again, and tell the owner at the
second miss. Do `next` only if the state agrees with the report (for example, the same head commit). If
not, resume the stage.

When a stage reports, check for live background commands and their child processes. Treat
any remaining background process, missing or invalid `STATE` line, or missed stage
deadline as a stall. Check the stage processes and the state of its work immediately.
Identify each process before
you stop it, and stop only waits that are obsolete. After a dropped connection, a
compaction or a session resume, list the stages and read the state of each open
handle first. Never restart or repeat work before you check its state.

Act on a coordinator message as it says; by default, continue the work. Never resend
a report. Put scratch files in your own subdirectory of the session scratchpad
(`workflow`, Scratch files), never in a repository worktree. Report a denied action
in the hand-back as left over. Never give it to the coordinator or another agent to
run.

Context hygiene: past 50% of the context window (the `autoCompactWindow` setting),
start no new stage. Finish the active tasks, and compact when all of them are done,
never mid-stage. Background subagents have their own contexts, so a main-thread
compaction does not stop them.

## Models and effort

| Agent | Effort | Role of the external part |
|---|---|---|
| architect / plan review | medium | `plan-review-external` + high |
| engineer | medium (drives the `implementer`; writes only as the fallback) | `implementer` + medium (writes the code); `implementer-fallback` |
| reviewer | medium | `code-review-external` + high |
| testdoctor | medium | — |

The Claude model of each agent is the `model:` in its frontmatter. Medium is the
default effort: it leaves headroom over the full cycle. Raise one role
in its agent frontmatter when a project needs it. Test diagnosis is judgment work, so the testdoctor rides the reviewer tier.

**The model of a role is fixed. Never downgrade it by your own decision.** If a
stage stalls or times out, retry it on the same model with a narrower brief: write the
skeleton of the output file first, read in ranges, save after each section, scope the
question. If a cheaper model still seems necessary, ask the owner explicitly: a
`model:` override in a side remark is not a decision. The engineer fallback is the one
exception, and it is not a free choice: the `implementer-fallback` writes only when
the `implementer` cannot run.

Roles on the `codex` lane (external roles and the `implementer`) use one weekly Codex
allowance. When no allowance remains, the `implementer-fallback`
writes the code. Check the allowance with `codex-limits.py`.

Reach a role on the `codex` lane through the `ai-codex` skill (a headless CLI). It
sees nothing of the session: give each call self-contained context and a concrete
question.

## Blocking decisions

A blocker is not automatically a question to the owner. State the options, ask the
`blocking-decision` role (through `ai-codex` when its lane is `codex`), and compare the
two positions:

- **Consensus** → take the decision. Record the choice, the reason and the reversal
  path in the plan, and continue.
- **No consensus** → ask the owner ONE batched question, recommendation first.

A question that is the owner's by nature (scope, preference, business context,
money) is not a blocking implementation decision: no quorum can answer it, so give it
to the owner directly. A contested review blocker is a different case: it follows
the tie-break of `workflow/references/review.md`.

## Severity

All reviewers use one scale, because it decides routing, not tone:

| | | Action |
|---|---|---|
| **P0** | unsafe or broken now: data loss, secret disclosure, a failed gate, production breakage | fix now, never ask |
| **P1** | violates a standing rule, or fails on a reachable input | backlog; if it really blocks, route through Blocking decisions |
| **P2** | a real defect with a limited effect | backlog |
| **P3** | a judgement call, a preference, a decision of the owner | backlog |

A focus sets *what* a reviewer looks for, not the severity: each reviewer can raise
each of P0-P3. Do not grade a real P0 lower to avoid the fix. The standards audit is
the exception for P0-P2: fix its P0-P2 findings in-cycle; route its P3 and "Worth a look"
findings to the backlog (`workflow/references/review.md`).

## Plans and the backlog

Each project keeps its material for agents under one root, `.agents/`: `plans/`
(active), `plans/completed/` (completed), `plans/history/` (abandoned or superseded),
`plans/backlog/` (open and dropped side-questions), `specs/` (agent-readable
contracts, conventions, runbooks), `scripts/` (scripts written for or by agents) and
`skills/` (project skills; `.claude/skills` is a committed symlink to it).

Human documentation stays in `docs/`. Agent instructions stay in `AGENTS.md` at the
root, and `CLAUDE.md` is a symlink to it. `pipeline:onboard` migrates a root `plans/`
tree.

The rules for plans and the backlog are in ONE place: the `task-management` skill
(references `plans.md` and `backlog.md`): the tree, the names (`YYMMDD.NNNN.slug.md`
for plans, `YYMMDD.P.NNNN.slug.md` for backlog entries, prefixed with the id of the
origin plan), the plan template, review before implementation, capture, triage,
assessment, completion, and the legacy shapes. Load that skill for each of those; this
skill does not repeat them. In short: one plan
per concern; verify completion against the code, not the header of the plan; capture
a side-question immediately as one backlog file (prefixed with the id of the active
plan), then go back to the task; a deferred review finding goes there with its
severity (P0/P1 → H, P2 → M, P3 → L); never resolve a backlog entry silently.

## Project delta form

This skill is the ONLY place that describes the pipeline. A project's `CLAUDE.md`
never repeats it: no step lists, no agent names, no focus definitions, no severity
tables, no .agents/plans/ layout. Such a repetition is drift from an older edition:
replace it with the form below, and keep the heading exactly `## Working agreement`.

```markdown
## Working agreement

Plan-first pipeline; the canonical procedure is the `pipeline:working-agreement` skill — load it
before starting non-trivial work. Project delta:

- **Gate:** <the project's exact gate command>
- **Review focus:** standard staged set — see `pipeline:working-agreement`.  |  OR:
  override / escalation — <focus name>: <what it hunts>
- **Branching:** standard — `dev` is the integration branch  |  OR: <the project's model>
```

The bullets contain only the real delta of the project: the exact gate command with
its caveats (extra CI-only steps, special paths), focus overrides or escalation sets
beyond the standard staged set, and the branching model with its consequences
(integration branch, `--base` flags, issues that need a manual close). A bullet can
contain a caveat sentence. It must not explain again what this skill says. When the
delta is standard on all three points, keep the block: it shows that the repository
uses the pipeline.

## Branching, the standard model

The integration branch is the first branch of the `integration` list of
`starterkit-role --branches`; the text below uses `dev` as the example name. Merge
into `dev`, collect commits on it, and cut `dev`/`alpha` tags from it without a
question to the owner. There are no other branch procedures: follow `cli-git`
(`references/branches.md`) for history and for how changes land. This section gives
no permission for release lines, protected branches or outward-facing actions: the
commit and push rules of `cli-git` apply to them.

When the coordinator fans out several small changes for `dev`, collect them on one
work branch cut from `dev` and open one pull request into `dev`, so that CI runs once.
The branch of each agent lands on that work branch as one squash commit, and changes
to the same file go to one agent. The squash into `dev` can
combine those changes: this overrides one commit per plan (step 4) and the
atomic-commit rule in `cli-git` (`references/commits.md`). Give a change its own pull
request into `dev` when it blocks other work or needs its own review.

The session lands work on `dev`: the merge into `dev`, and the rebases and
force-pushes that `cli-git` exempts from approval (`references/push.md`,
`references/branches.md`). Never list them as waiting for the owner.
