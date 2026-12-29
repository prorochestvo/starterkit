---
name: agents
description: "Route work on AI agents - calls to other models and writing or tuning agent instructions. Codex only on request, a named stage or a work-type route that AGENTS.md permits (\"спроси у codex\", \"уточни у codex\", \"что думает codex/gpt\", \"ask codex\", `review`, `second-opinion`). Fresh headless Claude, claude-call (\"спроси свежего клода\", \"прогони через haiku\"). OpenRouter models, model choice, quota fallback; Gemini only by name (\"спроси у gemini\", \"уточни у gemini\", \"что думает gemini\", \"ask gemini\"). TypeSafe System One decision-model probabilities. Remote task hand-off (\"запусти удалённо\", \"remote task\", \"continue <task-id>\"). Write or compress AGENTS.md, CLAUDE.md, SKILL.md, agent specs (\"пиши фактами\", \"это не инструкция, а теория\"). Skill remarks `~wtf`, `~wft`, `~ok` (\"поправь скил по этому замечанию\", \"учти это в скиле\"). Skill incubator: a workflow repeats, trial procedures, candidate reviews. Project onboarding and permission sync. Session handoff (\"handshake\", \"хендшейк\"). Statusline install, version (\"проверь версию статусбара\")."
---
Read only the rows that match the task; read every matching row; do not read other files in this folder. `${CLAUDE_SKILL_DIR}` is the directory that holds this `SKILL.md`.

## Ask another model
| Task signal | Leaf |
|---|---|
| Codex by name, `review`, `second-opinion`, contested blocker, work-type route to Codex, "спроси у codex" | ${CLAUDE_SKILL_DIR}/references/codex.md |
| fresh headless Claude, claude-call, "спроси свежего клода", "прогони через haiku" | ${CLAUDE_SKILL_DIR}/references/claude.md |
| OpenRouter call | ${CLAUDE_SKILL_DIR}/references/openrouter.md |
| OpenRouter model choice (`-m`), other-vendor model, when to use OpenRouter, quota fallback, a failed call, Gemini by name | ${CLAUDE_SKILL_DIR}/references/openrouter-guide.md |

## Instructions and skills
| Task signal | Leaf |
|---|---|
| write or compress AGENTS.md, CLAUDE.md, SKILL.md, spec; "пиши фактами" | ${CLAUDE_SKILL_DIR}/references/writing-instructions.md |
| `~wtf`, `~wft`, `~ok`, "поправь скил", "учти это в скиле", edit a skill | ${CLAUDE_SKILL_DIR}/references/skill-tuner.md |
| workflow repeats, trial procedure, candidate review, new skill idea | ${CLAUDE_SKILL_DIR}/references/skill-incubator.md |

## Project setup and handoff (also slash commands /pipeline:onboard, /pipeline:sync-permissions, /pipeline:handshake)
| Task signal | Leaf |
|---|---|
| wire a project into the starterkit, migrate a project, onboard | `plugins/marketplaces/starterkit/plugins/pipeline/skills/onboard/references/procedure.md` in the Claude configuration directory |
| merge starterkit permissions into .claude/settings.json, permission drift | `plugins/marketplaces/starterkit/plugins/pipeline/skills/sync-permissions/references/procedure.md` in the Claude configuration directory |
| handoff for the next session, handshake, "напиши handshake", "хендшейк" | `plugins/marketplaces/starterkit/plugins/pipeline/skills/handshake/references/procedure.md` in the Claude configuration directory |
| statusline install or update, "проверь версию статусбара", statusline version | ${CLAUDE_SKILL_DIR}/../../statusline/README.md |

## Always
- Codex, Gemini and OpenRouter run only on the triggers in AGENTS.md. Never on your own initiative.
- A prompt that starts with `~wtf` or `~ok`: read the skill-tuner row before you edit any skill.
- Never create, merge, promote or remove a skill without the owner's approval.
- Never read, print or log an API key.

If the Claude configuration directory has `skills-local/agents/INDEX.md`, read it too.
