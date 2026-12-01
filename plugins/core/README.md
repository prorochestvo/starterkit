# core

Shared agent tooling that the other starterkit plugins build on: skills for the plan and
backlog lifecycle, the development workflow, git and GitHub rules, engineering contracts,
instruction writing, and skill maintenance; clients for external models; the
second-opinion review flow; and the `code-standards-auditor` agent.

`pipeline` and `core-hooks` need `core` and declare it as a dependency, so installing
either installs `core` as well. Disabling or uninstalling `core` afterwards breaks their
calls into it.

## Contents

| Kind | Items |
|------|-------|
| Skills | `task-management`, `workflow`, `writing-instructions`, `cli-git`, `cli-github`, `common-contracts`, `skill-tuner`, `skill-incubator`, `ai-claude`, `ai-codex`, `ai-gemini`, `cli-openrouter`, `cli-cloudflare` |
| Helpers (`bin/`, on the Bash tool's `PATH` while the plugin is enabled) | `starterkit-role`, `model-id`, `second-opinion.sh`, `codex-limits.py`, `plan-name.sh`, `backlog-triage.sh`, `openrouter-cli`, `incubator` (the skill-incubator CLI wrapper) |
| Agents | `code-standards-auditor` |

Skills are listed as `core:<name>`. Instructions in this and the other starterkit plugins
name them by the bare name (`task-management`), which resolves to `core:<name>` when no
skill of that name is installed outside the plugin.

This directory is the only copy of these files. Changes go through a pull request
against this repository.

## Configuration: `starterkit.json`

`starterkit-role` reads `${CLAUDE_CONFIG_DIR:-~/.claude}/starterkit.json`. Without the
file, every role uses a Claude model through the `claude` CLI, and roles that need another
model family resolve to `none`. Each key in the file replaces one shipped default: one tier,
one role, or one branch key. Other keys keep the default.

```json
{
  "tiers": {
    "high":   [{"model": "opus",  "lane": "claude", "kinds": ["advisor", "implementer"]}],
    "medium": [{"model": "sol",   "lane": "codex",  "kinds": ["advisor"]},
               {"model": "opus",  "lane": "claude", "kinds": ["advisor", "implementer"]}],
    "low":    [{"model": "haiku", "lane": "claude", "kinds": ["advisor", "implementer"]}]
  },
  "roles": {
    "second-opinion": {"tier": "medium", "kind": "advisor", "lane": "codex"},
    "tie-break": [{"tier": "high", "kind": "advisor", "lane": "openrouter"},
                  {"tier": "high", "kind": "advisor", "lane": "openrouter"}]
  },
  "hooks": {"disabled": ["question-quorum"]},
  "branches": {"default": "main", "protected": ["main"], "integration": ["dev"]}
}
```

- `tiers`: `high`, `medium`, `low`. Each is an ordered list of entries. `model` is a
  `model-id` alias or an exact id; for the `claude` lane it is a Claude Code model alias.
  `lane` is `claude`, `codex` or `openrouter`. `kinds` is a subset of `advisor` and
  `implementer`. Model ids stay in `model-id`, not in this file.
- `roles`: a role is one seat or a list of seats. A seat has `tier` and `kind`, and can
  also have `lane` (one lane or a list) and `model`. A seat takes the first available entry
  of its tier that matches. Two seats of one role never take the same entry. Run
  `starterkit-role --list` to see the shipped roles.
- `hooks.disabled`: names of `core-hooks` hooks, without the file extension.
- `branches`: `default` (one name), `protected` and `integration` (lists). A project file
  `<repository>/.claude/starterkit.json` can set `branches` only, and its keys replace the
  user keys. Without `default`, the resolver uses `origin/HEAD`. Without `protected`, it is
  the default branch. Without `integration`, it is empty.

An entry is available when the CLI of its lane is on `PATH` and the lane has a credential:
`claude`; `codex` with `${CODEX_HOME:-~/.codex}/auth.json` or `CODEX_API_KEY`;
`openrouter-cli` with `AI_OPENROUTER_KEY` or `AI_OPENROUTER_KEY_COMMAND` (see Keys). The
check does not run a key command and does not print a key.

| Command | Output (fields separated by a tab) |
|---|---|
| `starterkit-role ROLE` | One line per seat: `MODEL LANE ALIAS`, or `none REASON`. `MODEL` is the value for the CLI of the lane: the `model-id` id for `codex` and `openrouter`, the alias for `claude` |
| `starterkit-role --list` | The same lines for every role, with the role name first |
| `starterkit-role --branches [KEY] [--repo DIR]` | `KEY NAMES` lines; with `KEY`, the names one per line, or `none REASON` |
| `starterkit-role --hook-disabled NAME` | Nothing; exit 0 when the hook is disabled, else 1 |

Exit status: 0 when every seat or the branch key resolved; 1 when a seat or the branch key
is `none`; 2 for a usage error, an unknown role, or an invalid file.

## Data sent to external services

- `second-opinion.sh` sends the material it reviews (a diff, or the full files with
  `--full` or `--target files:...`) to OpenRouter models, whose tier aliases include
  OpenAI's GPT models and Google's Gemini. Nothing is sent unless the script is run.
- The `cli-openrouter` skill and its `openrouter-cli` helper send their prompts to
  OpenRouter.
- The `ai-claude` and `ai-codex` skills call the `claude` and `codex` command-line
  clients, which send their prompts to Anthropic and OpenAI; `ai-gemini` sends its
  prompts to Google's Gemini through `openrouter-cli` (OpenRouter).
- Each of these runs only when a skill or a command invokes it; installing the plugin sends
  nothing.
- `cli-cloudflare` acts on the Cloudflare account its token belongs to.

## Keys

Keys are never stored inside the plugin: the plugin cache is replaced on every version
update. `openrouter-cli` and `cli-cloudflare`'s `cf-token-run` take a key from a
`..._COMMAND` variable when it is set (a shell command that prints the key, for example a
keychain lookup; if it fails, the run stops), otherwise from the key variable itself. Both
are looked up in this order:

1. the environment variable;
2. `${XDG_CONFIG_HOME:-$HOME/.config}/<tool>/.env`;
3. a `.env` file in the skill's own directory (present only in a configuration that keeps
   the skills outside the plugin).

Each skill's `env.example` names the variables and the exact `<tool>` directory.
