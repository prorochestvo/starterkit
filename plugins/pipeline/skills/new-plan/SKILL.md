---
name: new-plan
description: Create a new plan file in .agents/plans/ as YYMMDD.NNNN.slug.md, named by plan-name.sh, from the standard template; consumes a backlog entry when the plan comes from one.
argument-hint: <title or kebab-case slug> [backlog entry filename]
disable-model-invocation: true
---
Create a new plan for `$ARGUMENTS`. Load skill `core:dev-flow`, then read the `New plan` section of its `references/plan-commands.md` and `references/plans.md`, section "Creating a plan". If `core:dev-flow` is missing, stop and report: install core@starterkit.
