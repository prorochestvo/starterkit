---
name: complete-plan
description: Move a finished plan from .agents/plans/ to .agents/plans/completed/ under its unchanged YYMMDD.NNNN.slug.md name (git mv, no rename), after verifying the project's test and lint gates pass and the plan matches what was built. Use when all acceptance criteria of an active plan are met.
argument-hint: <YYMMDD.NNNN | NNNN | slug | filename>
---

Move the active plan that `$ARGUMENTS` identifies from `.agents/plans/` to
`.agents/plans/completed/`.

Follow the `task-management` skill, reference `plans.md`, section "Completing a plan":
cleanup, gates, the unchanged plan id, legacy shapes. If you cannot load it, stop and
report: install core@starterkit.

Steps:

0. If a root `plans/` directory exists, stop and run `pipeline:onboard` first.
1. Resolve `$ARGUMENTS` (plan id, number, slug, or filename) to exactly one file in
   `.agents/plans/`. If no file or more than one file matches, ask the owner to choose.
2. Do the cleanup and the gates of "Completing a plan". If a gate fails, stop and report;
   do not move the file. If the project documents no gate, proceed and report it.
3. Compare the acceptance criteria of the plan with the implementation. If they differ,
   ask the owner to update the plan, then run this skill again.
4. Show the plan's `## Decision log` to the owner. Move the file only after the owner
   has seen it.
5. `git mv .agents/plans/<file> .agents/plans/completed/<file>` unchanged. If the
   destination exists, stop and ask.
6. Update each link with the old directory path to `completed/`.
7. Report the move, the removed and the remaining items, and the space freed.

Write what the plan leaves open (deferred work, refuted findings, decisions for the
owner) into the plan **before** you run this skill. Do not change the plan during the move.
