# Starterkit

A [Claude Code](https://claude.ai/code) plugin marketplace that gives every new
project the same engineering machinery without copy-pasting it: a plan-first agent
pipeline, per-stack conventions, and distilled book knowledge — all delivered as
plugins that update centrally.

## How it works

This repo **is** a plugin marketplace (`.claude-plugin/marketplace.json`). Projects
declare it in `.claude/settings.json` and enable the plugins they need; improving an
agent or a skill here propagates to every project via `/plugin marketplace update
starterkit` instead of re-copying files.

| Plugin | Contents |
|--------|----------|
| `core` | Shared agent tooling the other plugins build on, in three skill groups: `core:dev-flow` (plans, backlog, workflow, git and GitHub rules), `core:engineering` (contracts, Go rules, production stability, MongoDB modeling), and `core:agents` (external-model clients, instruction writing, skill maintenance), plus `core:messages-style` (the owner's style for messages to colleagues) and the `code-standards-auditor` agent. `openrouter-cli` sends prompts to external models through OpenRouter; see [its README](./plugins/core/README.md) for what is sent where and where keys are looked up |
| `core-hooks` | **Opt-in**, never enabled by `install.sh` or the templates. A commit-message review on integration branches and an advisory quorum that answers multiple-choice questions before they reach you, both sending that text to OpenAI, Anthropic and OpenRouter; answers the quorum agrees on are applied without asking. See [its README](./plugins/core-hooks/README.md), including how to disable it |
| `pipeline` | Four stack-agnostic agents — `architect` (planning), `engineer` (implementation), `reviewer` (three parallel reviewers, one focus each), `testdoctor` (red-test triage) — plus the plan-lifecycle, handshake, permission-sync, and onboarding skills |
| `stack-go` | Go performance doctrine from *Efficient Go*. The Go conventions, mistakes, concurrency and lint rules moved to `core:engineering` (`go-*.md` leaves); the old skill names are stubs for one release |
| `stack-flutter` | Flutter/Dart conventions: forbidden constructs, state-management discipline, test structure, error contract |
| `stack-scala` | Scala/ZIO conventions: expression style, call and constructor form, declarations, duplication and hygiene |
| `knowledge` | Cross-stack doctrine: DDD (strategic/tactical), SQL antipatterns, PostgreSQL performance, testing, data systems, software design, and forecasting. MongoDB modeling and production stability moved to `core:engineering`. |

`pipeline` and `core-hooks` declare `core` as a dependency, so installing either installs `core` too.

Agents carry only their role doctrine; stack conventions and book knowledge live in
skills that load on demand (path-scoped or description-matched), so they cost no
context until they are relevant.

## Install

The steps work on Linux and macOS. On Windows, run them in WSL.

**Install with an agent.** Start `claude` in any directory and say: "Clone
https://github.com/prorochestvo/starterkit to ~/starterkit and install it by its README".
The agent does steps 2 to 4 and 7. Agent, when you do this install:

- Run the commands of steps 2, 3 and 4. Do step 5 only for a project the user names.
- Do not write `starterkit.json` (step 6) unless the user asks. Show the profiles in
  `docs/usage.md` and ask which one.
- Then stop and tell the user to restart Claude Code: the plugins load only in a new
  session. After the restart, run step 7.
- In a project, the user must accept the trust dialog. You cannot do it.

### 1. Requirements

- [Claude Code](https://code.claude.com/docs), signed in.
- `git`, `bash` and `python3` on `PATH`.
- Optional: the `codex` CLI (OpenAI), an OpenRouter key, the `gh` CLI. Without them, every
  step uses Claude. A step that needs a missing tool is skipped with a note.

### 2. Get the starterkit

```bash
git clone https://github.com/prorochestvo/starterkit.git ~/starterkit
cd ~/starterkit
```

### 3. Install the user defaults

```bash
./install-user.sh
```

The script writes to `${CLAUDE_CONFIG_DIR:-~/.claude}`:

- `CLAUDE.md`: the language standard. English text uses ASD-STE100, Russian text uses
  Simplified Technical Russian (УТР).
- `settings.json`:
  - `CLAUDE_CODE_SUBAGENT_MODEL=sonnet` and `CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1`: every
    subagent, the pipeline agents included, runs on `sonnet`. The main session keeps its model.
  - `"autoCompactWindow": 200000`: the session compacts at 200k tokens, so each turn
    sends less context.

The script adds only missing keys and sections. A key that has a value keeps it, and the
script prints the difference. To remove a default, delete its key from `settings.json`.

### 4. Install the plugins

```bash
claude plugin marketplace add prorochestvo/starterkit
for p in core pipeline knowledge; do claude plugin install "$p@starterkit"; done
```

Add the stack plugin of your project: `stack-go`, `stack-flutter` or `stack-scala`, for
example `claude plugin install stack-go@starterkit`.

`core-hooks` is opt-in. It sends commit messages and multiple-choice questions to the
configured models (see step 6):

```bash
claude plugin install core-hooks@starterkit
```

### 5. Set up a project

For a Go, Flutter or Swift project:

```bash
./install.sh <go|flutter|swift> /path/to/your-project
```

The script creates these files and links:

- `AGENTS.md`, with `CLAUDE.md` as a link to it: a template for the project facts (what it
  is, layers, commands, dependencies) and the working agreement. Replace each `<...>`
  placeholder.
- `.claude/settings.json`: the permission allowlist of the stack and the marketplace
  wiring.
- `.agents/`: plans (`plans/`, `plans/completed/`, `plans/history/`, `plans/backlog/`),
  `specs/`, `scripts/`, `skills/`.

The script does not overwrite existing files. To overwrite them, add `--force`.

For a project in another language, or a project that already has its own setup, skip
`install.sh`.

Then start Claude Code in the project and accept the trust dialog. Until you accept it,
Claude Code ignores the project permissions. Run the onboarding check:

```bash
cd /path/to/your-project
claude
```

In the session, type `/pipeline:onboard`. It checks the wiring, the permissions, the
`AGENTS.md` placeholders and the plans layout, fixes the mechanical items and lists the
rest.

### 6. Configure models, branches and hooks (optional)

Without a configuration file, every role uses a Claude model through the `claude` CLI, and
the default branch of the repository is the protected branch. To change this, create
`~/.claude/starterkit.json`, for example:

```json
{
  "roles": {
    "implementer": {"tier": "medium", "kind": "implementer", "lane": "claude", "model": "sonnet"}
  },
  "hooks": {"disabled": ["question-quorum"]},
  "branches": {"default": "main", "protected": ["main"], "integration": ["dev"]}
}
```

[`plugins/core/README.md`](./plugins/core/README.md) describes each key, the tiers and
the lanes (`claude`, `codex`, `openrouter`).

To spend Anthropic API credits instead of the Claude subscription on single-turn calls, set
`STARTERKIT_ANTHROPIC_KEY_COMMAND` in the `env` of `~/.claude/settings.json`. The value is
a command that prints an API key. The shell runs it, so do not put the key itself in the
value. Without it, these calls use `claude -p`.

The `core-hooks` hooks. To turn one off, put its name in `hooks.disabled`:

| Hook | What it does |
|---|---|
| `review-commit-msg` | Before `git commit` or `gh pr merge` on a protected or integration branch, a model reviews the message. A bad message stops the command |
| `question-quorum` | Before a multiple-choice question reaches you, advisor models answer it. An agreed answer is applied without asking |
| `userprompt-remark-marker` | Marks a prompt that starts with `~wtf` or `~ok` for `core:agents` leaf `skill-tuner.md` |
| `sessionstart-incubator-triggers` | At session start, lists the trial procedures of `core:agents` leaf `skill-incubator.md` |

### 7. Check the setup

```bash
"$(ls -d ~/.claude/plugins/cache/starterkit/core/*/ | sort -V | tail -1)bin/starterkit-role" --list
```

Each line shows a role and its model, or `none` with the reason. Without `codex` and an
OpenRouter key, the external seats show `none` and the command exits 1: this is the
Claude-only setup, and those steps are skipped with a note. In a Claude Code session,
the command `starterkit-role --list` is on the `PATH` of the Bash tool.

### Update

```bash
claude plugin marketplace update starterkit
for p in core pipeline knowledge; do claude plugin update "$p@starterkit"; done
cd ~/starterkit && git pull && ./install-user.sh
```

Update the stack plugins and `core-hooks` the same way, then restart Claude Code. In each
project, run `/pipeline:sync-permissions`: an update can change the permission lists, and
a project keeps its old copy until you sync it.

## Use

[`docs/usage.md`](docs/usage.md) tells you which skill, agent or helper to use for a task
and gives model profiles to copy: Claude only (economy or quality), and Claude with Codex.
Read it when you set up the kit. To keep it at hand, add a plain path to it in
`~/.claude/CLAUDE.md`; do not import it with `@`, which loads it into every session.

## The pipeline

```
plan (architect) → implement (engineer) → review (reviewer ×3 in parallel, one focus each:
correctness & tests · security & ops · performance & architecture)
→ fix loop (engineer / testdoctor) → solo re-review of changed lines → complete-plan
```

The project's test/lint commands (from its `CLAUDE.md`) must be green before review
and before a plan moves to `completed/`. Reviewers grade P0–P3; every P0/P1 is fixed
or explicitly accepted before completion.

## License

[MIT](./LICENSE)
