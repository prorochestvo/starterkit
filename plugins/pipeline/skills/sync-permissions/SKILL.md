---
name: sync-permissions
description: Merge the starterkit's canonical permission allow/deny lists into this project's .claude/settings.json. Use after updating the starterkit, when wiring an existing project into the marketplace, or to audit local permission drift.
disable-model-invocation: true
---
Read `${CLAUDE_SKILL_DIR}/references/procedure.md` and follow it.
Input: $ARGUMENTS (empty, or a project path; empty means the current project).
