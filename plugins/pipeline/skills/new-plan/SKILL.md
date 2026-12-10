---
name: new-plan
description: Create a new plan file in .agents/plans/ as YYMMDD.NNNN.slug.md - named by plan-name.sh, written from the standard task-breakdown template of the task-management skill, consuming a backlog entry when the plan comes from one. Use when starting any non-trivial piece of work that needs a plan before implementation.
argument-hint: <title or kebab-case slug> [backlog entry filename]
---

Create a new plan file in `.agents/plans/` for `$ARGUMENTS`: a title or slug, and
optionally the backlog entry that the plan comes from.

Follow the `task-management` skill, reference `plans.md`, section "Creating a plan": the
name from `plan-name.sh`, the template, and the backlog handover. If `plan-name.sh` is
missing, stop and report: install core@starterkit.

Before the steps of that section:

1. If a root `plans/` directory exists, stop and run `pipeline:onboard` first.
2. If the title is empty or does not describe the intent, stop and ask for a title.

Report the created path, the plan id, and the backlog entry that the plan used, if any.
Do not write production code.
