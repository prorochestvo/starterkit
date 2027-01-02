Leaf of `core:dev-flow`. Covers: New plan: Create a new plan file in .agents/plans/ as YYMMDD.NNNN.slug.md - named by plan-name.sh, written from the standard task-breakdown template of `references/plans.md`, consuming a backlog entry when the plan comes from one. Use when starting any non-trivial piece of work that needs a plan before implementation. Complete plan: Move a finished plan from .agents/plans/ to .agents/plans/completed/ under its unchanged YYMMDD.NNNN.slug.md name (git mv, no rename), after verifying the project's test and lint gates pass and the plan matches what was built. Use when all acceptance criteria of an active plan are met.

# New plan

Create a new plan file in `.agents/plans/` for `$ARGUMENTS`: a title or slug, and
optionally the backlog entry that the plan comes from.

Follow `references/plans.md`, section "Creating a plan": the
name from `plan-name.sh`, the template, and the backlog handover. If `plan-name.sh` is
missing, stop and report: install core@starterkit.

Before the steps of that section:

1. If a root `plans/` directory exists, stop and run `pipeline:onboard` first.

Report the created path, the plan id, and the backlog entry that the plan used, if any.
Do not write production code.

# Complete plan

Move the active plan that `$ARGUMENTS` identifies from `.agents/plans/` to
`.agents/plans/completed/`.

Follow `references/plans.md`, section "Completing a plan". It holds every step: resolve the
plan, clean up, run the gates, verify the plan, show the decision log, move the file, update
links, report. If you cannot load it, stop and report: install core@starterkit.

Tick the plan's last box in the commit that finishes its last task.
Write what the plan leaves open (deferred work, refuted findings, decisions for the
owner) into the plan **before** you run this skill. Do not change the plan during the move.
