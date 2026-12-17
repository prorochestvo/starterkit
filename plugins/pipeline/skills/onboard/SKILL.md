---
name: onboard
description: Verify and finish wiring a project into the starterkit - fresh install after install.sh or migration of an existing project. Checks marketplace wiring, permissions, legacy agents/commands, AGENTS.md shape, plans layout, agent memory, and gitignore; fixes the mechanical parts, reports what needs a human call.
disable-model-invocation: true
---
Read `${CLAUDE_SKILL_DIR}/references/procedure.md` and follow it.
Input: $ARGUMENTS (a project path; empty means the current project).
