---
name: complete-plan
description: Move a finished plan from .agents/plans/ to .agents/plans/completed/ under its unchanged name, after the gates pass and the plan matches what was built.
argument-hint: <YYMMDD.NNNN | NNNN | slug | filename>
disable-model-invocation: true
---
Complete the plan that `$ARGUMENTS` names. Load skill `core:dev-flow`, then read the `Complete plan` section of its `references/plan-commands.md` and `references/plans.md`, section "Completing a plan". If `core:dev-flow` is missing, stop and report: install core@starterkit.
