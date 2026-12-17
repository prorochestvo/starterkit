# core

Shared agent tools that the other starterkit plugins use:

- skill groups `dev-flow` (plan and backlog lifecycle, development workflow, git and GitHub rules),
  `engineering` (engineering contracts, Go rules, production stability, MongoDB modeling) and
  `agents` (external-model clients, instruction writing, skill maintenance);
- the `messages-style` skill (the owner's style for messages to colleagues);
- clients for external models;
- the `code-standards-auditor` agent.

`pipeline` and `core-hooks` declare `core` as a dependency. If you install one of them,
`core` is installed too. If you disable or uninstall `core`, their calls into `core` fail.

## Contents

| Kind | Items |
|------|-------|
| Skills | `dev-flow`, `engineering`, `agents` (groups: a `SKILL.md` router and leaves under `references/`), `messages-style`, `cli-cloudflare` (called by name). The old skill names are stubs that point to their leaves for one release. |
| Helpers (`bin/`, on the Bash tool's `PATH` while the plugin is enabled) | `starterkit-role`, `model-id`, `claude-call`, `codex-limits.py`, `plan-name.sh`, `backlog-triage.sh`, `openrouter-cli`, `incubator` (the skill-incubator CLI wrapper) |
| Agents | `code-standards-auditor` |

Skills are listed as `core:<name>`. Instructions in the starterkit plugins use the bare
name (`dev-flow`). It resolves to `core:<name>` if no skill with that name is
installed outside the plugin.

This directory is the only copy of these files. Make changes through a pull request against
this repository.

## Configuration: `starterkit.json`

`starterkit-role` reads `${CLAUDE_CONFIG_DIR:-~/.claude}/starterkit.json`. Without the
file, all tiers use a Claude model through the `claude` CLI. A seat that needs a different
lane resolves to `none`. Each key in the file replaces one shipped default: one tier, one
role, or one branch key. Other keys keep the default.

```json
{
  "tiers": {
    "high":   [{"model": "opus",  "lane": "claude", "kinds": ["advisor", "implementer"]}],
    "medium": [{"model": "sol",   "lane": "codex",  "kinds": ["advisor"]},
               {"model": "opus",  "lane": "claude", "kinds": ["advisor", "implementer"]}],
    "low":    [{"model": "haiku", "lane": "claude", "kinds": ["advisor", "implementer"]}]
  },
  "roles": {
    "second-opinion": {"tier": "medium", "kind": "advisor", "lane": "codex"}
  },
  "hooks": {"disabled": ["question-quorum"]},
  "branches": {"default": "main", "protected": ["main"], "integration": ["dev"]}
}
```

- `tiers` (`high`, `medium`, `low`): each tier is an ordered list of entries. `model` is a
  `model-id` alias or an exact id. For the `claude` lane, it is a Claude Code model alias.
  `lane` is `claude`, `codex` or `openrouter`. `kinds` is a subset of `advisor` and
  `implementer`. Model ids stay in `model-id`, not in this file.
- `roles`: a role is one seat or a list of seats. A seat has `tier` and `kind`. It can also
  have `lane` (one lane or a list) and `model`. A seat takes the first available entry of
  its tier that matches. Two seats of one role never take the same entry. To see the roles,
  run `starterkit-role --list`.
- `hooks.disabled`: names of `core-hooks` hooks, without the file extension.
- `branches`: `default` (one name), `protected` and `integration` (lists). A project file
  `<repository>/.claude/starterkit.json` can set `branches` only. Its keys replace the user
  keys. Without `default`, the resolver uses `origin/HEAD`. Without `protected`, the
  default branch is protected. Without `integration`, the list is empty.

An entry is available when the CLI of its lane is on `PATH` and the lane has a credential:

- `claude`: the CLI only;
- `codex`: `${CODEX_HOME:-~/.codex}/auth.json` or `CODEX_API_KEY`;
- `openrouter-cli`: `AI_OPENROUTER_KEY` or `AI_OPENROUTER_KEY_COMMAND` (see Keys).

The check does not run a key command and does not print a key.

| Command | Output (fields separated by a tab) |
|---|---|
| `starterkit-role ROLE` | One line per seat: `MODEL LANE ALIAS`, or `none REASON`. `MODEL` is the value for the CLI of the lane: the `model-id` id for `codex` and `openrouter`, the alias for `claude` |
| `starterkit-role --list` | The same lines for every role, with the role name first |
| `starterkit-role --branches [KEY] [--repo DIR]` | `KEY NAMES` lines; with `KEY`, the names one per line, or `none REASON` |
| `starterkit-role --hook-disabled NAME` | Nothing; exit 0 when the hook is disabled, else 1 |

Exit status:

- 0: every seat or the branch key resolved;
- 1: a seat or the branch key is `none`;
- 2: a usage error, an unknown role, or an invalid file.

## Data sent to external services

- The `agents` leaf `openrouter.md` and its `openrouter-cli` helper send their prompts to
  OpenRouter.
- The `agents` leaves `claude.md` and `codex.md` call the `claude` and `codex` CLIs, which send
  their prompts to Anthropic and OpenAI. `claude-call` sends its prompt to the Anthropic
  Messages API when `STARTERKIT_ANTHROPIC_KEY_COMMAND` is set, and otherwise to `claude -p`.
- Gemini requests (the Gemini section of `openrouter.md`) go through `openrouter-cli`
  (OpenRouter).
- Each of these runs only when a skill or a command calls it. The installation sends no
  data.
- `cli-cloudflare` acts on the Cloudflare account that owns its token.

## Keys

Do not store keys in the plugin: each version update replaces the plugin cache.
`openrouter-cli` and `cli-cloudflare`'s `cf-token-run` take a key from a `..._COMMAND`
variable when it is set, and otherwise from the key variable. A `..._COMMAND` value is a
shell command that prints the key, for example a password manager or keychain lookup. If
the command fails, the run stops. They look for each variable in this order:

1. the environment variable;
2. `${XDG_CONFIG_HOME:-$HOME/.config}/<tool>/.env`;
3. a `.env` file in the skill's own directory (present only when the skills are outside the
   plugin).

Each skill's `env.example` names the variables and the exact `<tool>` directory.

`claude-call` reads `STARTERKIT_ANTHROPIC_KEY_COMMAND` from the environment only, for
example from the `env` of `~/.claude/settings.json`. The value is a shell command that
prints an Anthropic API key. With it, single-turn calls of the kit use the Messages API
first, which spends API credits and not the Claude subscription quota. If the variable is
unset or empty, the call is the plain `claude -p` call. If the API call fails for any
reason, the call uses `claude -p` without `ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN`,
so it uses the subscription. `core:agents` leaf `claude.md` lists the options.
