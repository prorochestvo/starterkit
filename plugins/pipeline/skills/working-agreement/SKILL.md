---
name: working-agreement
description: The canonical plan-first pipeline - plan with its own review cycle (parallel reviewers, then codex), implement, gate, staged review (parallel reviewers, standards audit, external reviewers), one-commit completion with cleanup - plus per-role model/effort assignments, and the decision log. Load before planning, implementing, reviewing, or completing non-trivial work in a repo whose CLAUDE.md carries a "Working agreement" block - writing or reading a .agents/plans/YYMMDD.NNNN.slug.md, recording or triaging a side-question in .agents/plans/backlog/ (the plan and backlog rules themselves live in the task-management skill), invoking pipeline:new-plan or pipeline:complete-plan, launching architect / engineer / reviewer / testdoctor agents, running the project gate before review, or deciding how many parallel reviewers to run.
---

# Working agreement

This skill is the procedure for each non-trivial change and the contract of the four
pipeline agents. A project's `CLAUDE.md` has only the project delta (`pipeline:onboard`
gives its form).

The skills and commands named here come from the `core` plugin (`core:<name>`, commands
on the `PATH`). If they are absent, install core@starterkit.

## The pipeline

1. **Plan** — a plan is necessary for 2+ tasks, a data migration, a public contract
   change, or on request (`task-management`, `plans.md`). The `architect` agent writes
   `.agents/plans/YYMMDD.NNNN.slug.md` (create it with the `pipeline:new-plan` skill).
   Do not edit source files for work that needs a plan before the plan is agreed.
   "Agreed" means the plan passed plan review, or the owner agreed in any form (quote it
   in the plan) until a mandate exists. The plan must be executable without a wait for
   the owner: take each decision that it needs, and record its reason and reversal path.
   When the plan is ready and has no open implementation questions, review it in two
   rounds:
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
   blocker with the rule in **Decisions**; do not stop for the owner. The project gate
   must pass before review. The stage that sees a gate failure fixes it; give the work
   to the `testdoctor` agent only when the cause is unclear. If the project has no gate,
   proceed and report it. Record a deviation from the plan in the plan. Chain gate and
   commit with `&&`, never `;`.
3. **Review** — three phases, in this order. `workflow/references/review.md` is the
   home of the review procedure and takes precedence for commit cadence and standards-audit
   routing:
   - **Parallel reviewers** — start the `reviewer` agents in parallel in ONE
     message. Each prompt names its focus and the changed files (standard: correctness
     and tests, security and operations, architecture and performance). **Fix P0
     findings immediately, without a question.** Then one reviewer alone checks the
     changed lines again. A reviewer does not re-run the linter or the tests: the gate
     did.
   - **Standards audit** — when the diff has code or instruction files and the parallel
     reviewers have no open finding, the `core:code-standards-auditor` agent checks the
     change against the owner's R# rule set as a separate sequential pass. Do not ask
     whether to run it. Route its findings by **Severity**.
   - **External review** — follow `workflow/references/review.md` for the
     `code-review-external` role and escalation.
   At each phase, route a finding by **Severity**. Do not stop the cycle for it.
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

Context hygiene: past 50% of the context window, start no new stage. Compact when the
active tasks are done, never mid-stage. Background subagents keep their own contexts.

## Models and effort

| Agent | Effort | Role of the external part |
|---|---|---|
| architect / plan review | medium | `plan-review-external` + high |
| engineer | medium (drives the `implementer`; writes only as the fallback) | `implementer` + medium (writes the code); `implementer-fallback` |
| reviewer | medium | `code-review-external` + high |
| testdoctor | medium | — |

The Claude model of each agent is the `model:` in its frontmatter: `opus` for the
architect and the reviewers, `sonnet` for the engineer and the testdoctor. Medium is
the default effort. Raise one role in its agent frontmatter when a project needs it.
The `implementer-fallback` writes only when the `implementer` cannot run.

Roles on the `codex` lane (external roles and the `implementer`) use one weekly Codex
allowance. When no allowance remains, the `implementer-fallback`
writes the code. Check the allowance with `codex-limits.py`.

Reach a role on the `codex` lane through the `ai-codex` skill (a headless CLI). It
sees nothing of the session: give each call self-contained context and a concrete
question.

## Decisions

Do not stop for the owner on a blocker. Take the decision, and record the choice, the
reason and the reversal path in the plan. A question that is the owner's by nature
(scope, preference, business context, money) goes to the owner directly.

When a finding's validity or severity is contested, the agent decides: fix, backlog, or
drop with a reason. If the decision is not clear-cut, ask the owner. Record each such
decision in the `## Decision log` section at the end of the plan.

## Severity

All reviewers use one scale, because it decides routing, not tone:

| | | Action |
|---|---|---|
| **P0** | unsafe or broken now: data loss, secret disclosure, a failed gate, production breakage | fix in the cycle, never ask |
| **P1** | violates a standing rule, or fails on a reachable input | backlog |
| **P2** | a real defect with a limited effect | backlog |
| **P3** | a judgement call, a preference, a decision of the owner | end-of-task report only |

A focus sets *what* a reviewer looks for, not the severity: each reviewer can raise
each of P0-P3. Do not grade a real P0 lower to avoid the fix. The standards audit
follows the same table.

## Plans and the backlog

The rules for plans and the backlog are in the `task-management` skill (references
`plans.md` and `backlog.md`). Load it for each of them; this skill does not repeat them.
Backlog severity: P0/P1 → H, P2 → M. The `.agents/` layout is in `pipeline:onboard`.

## Branching, the standard model

The integration branch is the first branch of the `integration` list of
`starterkit-role --branches`; the text below uses `dev` as the example name. Merge
into `dev` without a question to the owner. Follow `cli-git` for history, for how
changes land, and for release lines and protected branches.

When the coordinator fans out several small changes for `dev`, collect them on one
work branch cut from `dev` and open one pull request into `dev`, so that CI runs once.
The branch of each agent lands on that work branch as one squash commit, and changes
to the same file go to one agent. The squash into `dev` can combine those changes: this
overrides one commit per plan (step 4). Give a change its own pull request into `dev`
when it blocks other work or needs its own review.
