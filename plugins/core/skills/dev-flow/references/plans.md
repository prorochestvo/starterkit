Leaf of `core:dev-flow`. Covers: the `.agents/plans/` tree, plan names and the fixed plan id, the plan template, review and agreement before implementation, completion, abandonment, and the legacy filename shapes. Load it when you create, agree, complete, abandon, cite or name a plan.

# Plans

A plan is the agreed step-by-step approach to one concern. It states the goal, divides the
work into tasks with acceptance criteria, and defines verification. A change needs a plan
when it has 2 or more tasks, migrates data, changes a public contract, or when the owner
asks for one. Do not edit source files for such a change before its plan is agreed.

## The `.agents/` tree

Each project keeps its material for agents below one root, `.agents/`:

| Path | Holds |
|---|---|
| `.agents/plans/` | active plans, `YYMMDD.NNNN.slug.md` |
| `.agents/plans/completed/` | shipped plans, moved here under the same name |
| `.agents/plans/history/` | abandoned or superseded plans, moved here under the same name |
| `.agents/plans/backlog/` | open and dropped side-questions (see [backlog.md](backlog.md)) |
| `.agents/specs/` | specs for agents: contracts, conventions, runbooks that an agent follows |
| `.agents/scripts/` | scripts written for or by agents: owner-action handoffs, one-off migrations, probes |
| `.agents/skills/` | project skills; `.claude/skills` is a committed symlink to it |

Documentation for people stays in `docs/`. Agent instructions stay in `AGENTS.md` at the
root; `CLAUDE.md` is a symlink to it. `pipeline:onboard` migrates a project that has a root
`plans/` tree. While a root `plans/` exists, do not write to `.agents/plans/`: two trees
with independent numbers would collide. `plan-name.sh` refuses to run in that state.

Write one plan for each concern. The boxes of a plan are its recorded progress. A plan
without the `state` field (old format) has no reliable status. Verify completion against
the code before you report a plan as done.

## Naming and the plan id

A plan gets its id at creation and keeps it permanently:

```
.agents/plans/YYMMDD.NNNN.slug.md        e.g. 261012.0010.add-rate-limiting.md
```

- `YYMMDD`: the day the plan is created.
- `NNNN`: the plan number, the highest number in use plus one. The count includes
  `.agents/plans/`, `completed/` and `history/`, and each shape on disk (the current
  `YYMMDD.NNNN.slug`, the legacy active `NNN-slug`, the legacy completed
  `YYMMDD.NNNN.slug`). A gap is not filled and a number is not used again.
- `slug`: kebab-case; it describes the intent (`add-rate-limiting`, not `task`).

All citations use the id `YYMMDD.NNNN`: other plans, a `.agents/plans/README.md` index,
decision records, commit bodies, and backlog entries raised from the plan. When a plan is
completed or abandoned, its file moves into `completed/` or `history/` **with no rename**,
and each citation of the id stays valid.

Get the name from the script, not by hand. Run it from the repository root; `-d` overrides
the plans directory:

```sh
plan-name.sh -t '<title>'
```

## Creating a plan

1. Get the filename from `plan-name.sh`, as above. If the title is empty or does not
   describe the intent, ask for a title.
2. Write the file with this template:

```markdown
# Task Breakdown

- state: draft
- prio: medium
- days: <estimate of the remaining work, in days>
<!-- only when this plan comes from a backlog entry: -->
- backlog: <entry filename without .md> (raised <YYYY-MM-DD>)
<!-- and, when that entry was itself raised from a plan: -->
- origin plan: <YYMMDD.NNNN>

## Overview

<one-paragraph description of the task and its motivation>

## Assumptions

- <assumption>

## Tasks

### [ ] Task 1: <Title>
- Description: <what needs to be done>
- Acceptance Criteria:
  - <criterion>
- Pitfalls & edge cases: <list>
- Complexity: Easy | Medium | Hard

## Execution Order

1. Task 1

## Risks

- <risk>

## Trade-offs

- <trade-off>

## Decision log

<!-- one line per agent decision on a contested finding: finding, decision, reason -->
```

   The lines below the title are the plan state (see "Plan state"). Add
   `- waits: <who>; <what>` there when the state is `blocked-owner`.
3. If the plan comes from a `.agents/plans/backlog/` entry, move the entry's content into
   the plan. Fill the `backlog:` header line, and `origin plan:` if the entry's filename has
   a plan-id prefix. **Delete the backlog file**: accepted work is tracked as a plan, not in
   both places. Stage the deletion with the new plan, so that one commit holds the
   handover. The plan header cites the entry by its name at acceptance.
4. Run `plan-check.sh` and fix each finding for this plan.
5. Report the created path, the plan id, and the backlog entry that the plan took in, if
   any.

Do not write production code when you create the plan file.

## Plan state

The list lines directly under the H1 title hold the state. Tick boxes and change fields in
the commit that causes the change, and run `plan-check.sh` before that commit.

| Line | Value |
|---|---|
| `- state:` | `draft` (not agreed), `agreed`, `active` (work runs), `blocked-owner` |
| `- waits:` | `<who>; <what>` on one line, for example `owner; approve the scope`. Required for `blocked-owner`. For a wait on anything else, keep the state and add this line |
| `- prio:` | `high`, `medium`, `low` |
| `- days:` | estimate of the remaining work in days, a number only: `0.5` |

- Each task heading carries a box: `### [ ] Task 1: Title` or `### [x] Task 1: Title`.
  A partly done or unverified task stays `[ ]`. A dropped task is `[-]` with the reason in
  the task.
- Tasks are the `###` headings in `## Tasks`; each has a box. Each step that the plan
  needs is a task: owner steps, rollout and live checks too.
- Progress is "N of M" boxes, never a percent. Dropped tasks do not count.
- A plan with these fields has no `**Status:**` line. Put dated facts in the decision log.
  When you convert an old plan, rename that line to `**History:**`.
- A plan with no `[ ]` box is completed in the same work cycle.
- Old plans without these fields stay valid. Do not convert them in bulk.
- `plan-check.sh` checks the active plans. It exits 1 on a missing, repeated or invalid field,
  `blocked-owner` without `waits`, a `**Status:**` line, a task heading without a valid
  box, or no task boxes. It reminds you of a plan with no open box. It reports a plan with no field and no box as "old format" and does not fail on it.

## Content

The plan must be executable with no wait for the owner. Make each decision that the plan
needs, and record it with its reason and reversal path. A decision that belongs to the
owner (scope, preference, business context, money) is not made in the plan: ask the owner
directly.

## Review and agreement

A plan is reviewed and agreed before implementation. A plan is agreed when it passed its
review. Until the project has a standing mandate, owner agreement in any form also counts,
including a chat statement that covers the plan's scope. Quote it in the plan. When the plan is ready and has no
open implementation questions, run its review cycle. The pipeline defines the reviewers,
rounds and models: `references/pipeline.md`, or `references/workflow.md` where that
pipeline does not apply. Put the findings into the plan until it is approved. Record a
rejected recommendation in the plan with the reason. Set `state: agreed` when the plan is
agreed, except in an old-format plan.

## During execution

Set `state: active` when the work starts, except in an old-format plan. Follow "Plan state" for boxes and fields.

Side tasks and details that do not block the work go to the backlog: one file each, with
this plan's id as prefix (see [backlog.md](backlog.md)). Then continue the work. Record
each decision made during the plan in the plan, with its reason and reversal path.

Route a review finding as `references/review.md` says. Record each contested
finding decision in the plan's `## Decision log`.

Before you complete the plan, write into it everything that it leaves open: deferred work,
findings refuted and not fixed, and decisions that the owner must make. This is the last
step of execution.

## Completing a plan

Complete a plan when all its acceptance criteria are met and no `[ ]` box is left
(see "Plan state"). In the pipeline this is the end of the cycle, after the commit and the
cleanup of each temporary object (scratch files, work branches, tags, worktrees). `/pipeline:complete-plan` runs this procedure:

1. If a root `plans/` directory exists, stop: the project is not migrated. Run
   `pipeline:onboard` first.
2. Resolve the given value to exactly one file in `.agents/plans/`. The value is a plan id
   (`YYMMDD.NNNN`), a number (`NNNN`, or the legacy `NNN`), a slug, or a full filename. If
   no file or more than one file matches, stop and ask which plan is meant.
3. **Clean up the task's files.** List the task's worktrees (`git worktree list`), work
   directories and isolated caches, each with its size (`du -sh <path>`). Remove the items
   that you or your subagents created:
   - a clean worktree whose work has landed: `git worktree remove <path>`
     (`references/preflight.md`);
   - an isolated tool cache: the tool's clean command, with the cache path in the same
     command (for example `GOCACHE=<path> go clean -cache`);
   - other temporary files: `rm`, one file at a time, then `rmdir` on each directory when
     it is empty.

   Do not use `rm -r`. List the items that remain, with their sizes, for the owner.
4. **Verify completion gates.** Run the project's test and lint commands as its
   `AGENTS.md`/`CLAUDE.md` documents them (the project gate, for example `make verify`,
   `make test`, `flutter analyze && flutter test`). If the project documents no gate, proceed and
   report it. If a command fails, stop and report. Do **not** move the file.
5. **Show the decision log.** Show the plan's `## Decision log` to the owner. Complete the
   plan only after the owner has seen it.
6. **Verify that the plan is true.** Compare the plan's acceptance criteria with the
   implementation. If the implementation differs, record the deviation in the plan, then continue.
7. Remove the `state`, `waits`, `prio` and `days` lines: the directory is the state now.
   Stage the plan: `git add .agents/plans/<file>`. `git mv` does not stage
   working-tree edits. Then move the file with no other change, to keep its history:
   `git mv .agents/plans/<file> .agents/plans/completed/<file>`. If the destination already
   exists, stop and ask. Two plans cannot have the same number, so a collision means that
   the plan was already completed or a number was used again.
8. **Update path links.** A link with the directory path (`.agents/plans/<file>` in a
   README index, another plan, a decision record) must point at `completed/`. Search the
   repository for the filename and update each link, and each text that describes the plan
   as active (an index row, another plan's `waits` line). If the project has a check
   for dangling plan references, run it.
9. Report the move, the new path, the removed and remaining items with their sizes, and
   the space freed.

Except the state lines, do not change the plan's content during the move.

## Abandoning or superseding a plan

A plan that will not be executed, or that another plan replaces, moves to
`.agents/plans/history/` in the same way: `git mv` under its unchanged name. First remove the
state lines and add a line that records why it was abandoned and, if it is superseded, the id of the
plan that replaces it. Update path links as in step 8.

## Legacy shapes — never rename history

Repositories have files from earlier name rules. Leave them as they are: a rename of
history to match a new rule breaks the links that point at it.

- **Active `NNN-slug.md`** (3-digit number, no date). It is a valid active plan. When it
  is completed or abandoned, move it to `completed/` or `history/` **under its unchanged
  name**; do not convert it to the `YYMMDD.NNNN` shape. A backlog entry raised from it has
  its `NNN` as prefix.
- **Completed `YYMMDD.NNNN.slug.md` whose date is the completion day.** It was written
  under the rule that applied before the id became fixed at creation. `NNNN` is the plan's
  number and counts toward the next one.
- **Completed files from before 2026-08-30.** `NNNN` there is a per-day ordinal with no
  relation to a plan number, and some files have the same `YYMMDD.NNNN` prefix. They have
  no citable id.

*To reverse the fixed id:* the reason would be a project that gives one number to two
plans, or uses numbers again across `.agents/plans/history/`. Such a project still needs
the collision guard in step 7.
