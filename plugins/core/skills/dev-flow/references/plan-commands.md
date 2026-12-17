Leaf of `core:dev-flow` (was skill `pipeline:new-plan` and `pipeline:complete-plan`). Covers: New plan: Create a new plan file in .agents/plans/ as YYMMDD.NNNN.slug.md - named by plan-name.sh, written from the standard task-breakdown template of `references/plans.md`, consuming a backlog entry when the plan comes from one. Use when starting any non-trivial piece of work that needs a plan before implementation. Complete plan: Move a finished plan from .agents/plans/ to .agents/plans/completed/ under its unchanged YYMMDD.NNNN.slug.md name (git mv, no rename), after verifying the project's test and lint gates pass and the plan matches what was built. Use when all acceptance criteria of an active plan are met.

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

Follow `references/plans.md`, section "Completing a plan":
cleanup, gates, the unchanged plan id, legacy shapes. If you cannot load it, stop and
report: install core@starterkit.

Steps:

0. If a root `plans/` directory exists, stop and run `pipeline:onboard` first.
1. Resolve `$ARGUMENTS` (plan id, number, slug, or filename) to exactly one file in
   `.agents/plans/`. If no file or more than one file matches, ask the owner to choose.
2. Do the cleanup and the gates of "Completing a plan". If a gate fails, stop and report;
   do not move the file.
3. Verify that the plan is true, as `plans.md` says.
4. Show the plan's `## Decision log` to the owner. Move the file only after the owner
   has seen it.
5. `git mv .agents/plans/<file> .agents/plans/completed/<file>` unchanged. If the
   destination exists, stop and ask.
6. Update each link with the old directory path to `completed/`.
7. Report as in `plans.md`.

Write what the plan leaves open (deferred work, refuted findings, decisions for the
owner) into the plan **before** you run this skill. Do not change the plan during the move.
