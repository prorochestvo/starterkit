# Usage guide

This guide tells you which skill, agent or helper to use for a task, and how to assign
models to the work. Install the starterkit first (README "Install").

## How to use this file

Do not import this file with `@`: an import loads the whole file into every session.
Use it in one of two ways:

- **Link it.** Add one line with a plain path to `~/.claude/CLAUDE.md` (all projects) or to
  a project `AGENTS.md`. The line costs only itself; the agent reads the file when a task
  needs it. A `git pull` of the clone updates it.

  ```markdown
  - Usage guide: `~/starterkit/docs/usage.md`. Read it to select a tool or a model profile.
  ```

- **Copy it.** Copy the parts you need, for example one model profile, into your own
  settings and `CLAUDE.md`, and change them.

## Which tool for which task

Say the task in plain words. The skill loads when the task matches its description. The
"Ask" column gives a typical request.

| Task | Ask | What runs |
|---|---|---|
| Set up a new or existing project | `/pipeline:onboard` | `pipeline:onboard` checks the wiring, permissions, `AGENTS.md` and the plans layout |
| Start a non-trivial change | "make a plan for X" | `pipeline:new-plan` writes `.agents/plans/YYMMDD.NNNN.slug.md`; the `architect` agent plans; reviewers check the plan |
| Do the plan | "implement the plan" | `pipeline:working-agreement`: the `engineer` agent implements, the gate runs (`make verify`), then the review |
| Fix failing tests | paste the failure | the `testdoctor` agent finds the cause and fixes it |
| Review a change | "review" | three `reviewer` agents in parallel, then the `code-standards-auditor` agent |
| Get an independent opinion | "ask codex", "second opinion" | `core:agents` leaf `codex.md` (needs the `codex` CLI) |
| Finish a plan | "complete the plan" | `pipeline:complete-plan` checks the gates and moves the plan to `plans/completed/` |
| Prepare a handoff | `/pipeline:handshake [topic]` | `pipeline:handshake` writes a self-contained handoff file to `logs/` |
| Keep a side question for later | "put it in the backlog" | `core:dev-flow` leaf `backlog.md` writes `.agents/plans/backlog/` |
| See the backlog | "what is in the backlog" | `core:dev-flow` with `backlog-triage.sh --list` |
| Commit, branch, push | "commit", "push" | `core:dev-flow` leaves `git-*.md`; leaf `workflow.md` gives the sequence |
| Pull requests, issues | "open a PR" | `core:dev-flow` leaves `github-*.md` |
| Correct how a skill works | start the message with `~wtf` (wrong) or `~ok` (right) | `core:agents` leaf `skill-tuner.md` changes the skill |
| Make a repeated procedure a skill | "this repeats" | `core:agents` leaf `skill-incubator.md` records it and proposes a skill |
| Draft a message, comment or report | "draft a reply", "fix my text", "write a report" | `core:messages-style` keeps messages, comments and reports short |
| Write agent instructions | "edit AGENTS.md", "write a skill" | `core:agents` leaf `writing-instructions.md` |
| Engineering rules (config, health checks, releases, docs) | applies by itself | `core:engineering` contract leaves |
| Update permissions after a kit update | `/pipeline:sync-permissions` | merges the kit allow and deny lists into `.claude/settings.json` |
| Domain knowledge (SQL, PostgreSQL, DDD, testing, software design, data systems, forecasting) | name the skill, for example "use `knowledge:ddd-tactical`", or type `/knowledge:ddd-tactical` (these skills do not load by themselves) | the `knowledge` plugin skills |
| MongoDB modeling, production stability (timeouts, retries, shutdown) | applies by itself | `core:engineering` leaves `mongodb-modeling.md`, `production-stability.md` |
| Language rules (Go, Flutter, Scala) | applies by itself | the `stack-*` plugin skills |

Helpers on the Bash `PATH` (from `core`):

| Helper | Use |
|---|---|
| `starterkit-role --list` | shows which model and lane each role uses |
| `model-id ALIAS` | prints the exact model id of an alias |
| `plan-name.sh` | gives the next plan file name |
| `backlog-triage.sh` | names and lists backlog entries |
| `codex-limits.py` | shows the remaining Codex allowance |
| `claude-call` | one headless Claude call, for scripts and hooks |

## How the kit selects models

Three settings control the models. Each one controls a different part of the work.

| Part | Set in | Default |
|---|---|---|
| Main session: talks to you, coordinates the agents | `/model` or `"model"` in `settings.json` | your account default |
| Subagents: `architect`, `engineer`, `reviewer`, `testdoctor`, `code-standards-auditor` | the agent's `model:` frontmatter; `CLAUDE_CODE_SUBAGENT_MODEL` in `settings.json` `env` | `architect`, `reviewer`, `testdoctor`: opus; `engineer`: sonnet; auditor: the main model |
| Roles: headless calls to a CLI (the implementer that writes code, external reviewers, hook calls) | `~/.claude/starterkit.json` | see `starterkit-role --list` |

Rules:

- An agent's `model:` frontmatter is stronger than `CLAUDE_CODE_SUBAGENT_MODEL`.
  `CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1` makes the environment value stronger than the
  frontmatter. Then every subagent uses that model.
- A role that needs a lane you do not have (`codex`, `openrouter`) resolves to `none`.
  The pipeline skips that step and records it. Nothing fails.
- The `engineer` agent sends the code to the `implementer` role only when the role's
  lane is `codex`. On any other lane, when the role is `none`, or when a Codex run fails
  (quota or rate limit, auth, no binary), the engineer writes the code itself (`implementer-fallback`).

## Model profiles

Select one profile. Copy its blocks into `~/.claude/settings.json` (`env`) and
`~/.claude/starterkit.json`. Each key replaces only the default with the same name.

### Profile A: Claude subscription only, economy

This is what `install-user.sh` sets. Use it with a Pro or Max subscription and no API
key.

`settings.json`:

```json
{
  "env": {
    "CLAUDE_CODE_SUBAGENT_MODEL": "sonnet",
    "CLAUDE_CODE_SUBAGENT_MODEL_FORCE": "1"
  },
  "autoCompactWindow": 200000
}
```

`starterkit.json`: not needed.

| Work | Model |
|---|---|
| Main session: decisions, coordination, the questions to you | your account default; select opus with `/model` for the best coordination |
| All subagents: plan, write the code, review, test diagnosis, standards audit | sonnet |
| External roles (`second-opinion`, `code-review-external`) | none: skipped |

Trade-off: the reviewers run on sonnet instead of opus. The subscription limit lasts
longer, and the review finds fewer subtle defects. To get opus reviewers back, remove
`CLAUDE_CODE_SUBAGENT_MODEL_FORCE`. The `reviewer` frontmatter then applies again.

### Profile B: Claude subscription only, quality

Remove the `env` keys of Profile A. The agents use their frontmatter models: opus for
planning, review and test diagnosis, sonnet for the engineer. The review is stronger, and
the subscription limit runs out sooner than with Profile A.

### Profile C: Claude and Codex

Add this when the `codex` CLI is installed and signed in. The code and the external
reviews go to Codex, so they do not use the Claude limit.

`starterkit.json`:

```json
{
  "tiers": {
    "high":   [{"model": "opus",  "lane": "claude", "kinds": ["advisor", "implementer"]},
               {"model": "astra", "lane": "codex",  "kinds": ["advisor", "implementer"]}],
    "medium": [{"model": "sol",   "lane": "codex",  "kinds": ["advisor"]},
               {"model": "opus",  "lane": "claude", "kinds": ["advisor", "implementer"]},
               {"model": "sonnet","lane": "claude", "kinds": ["implementer"]}],
    "low":    [{"model": "luna",  "lane": "codex",  "kinds": ["implementer"]},
               {"model": "haiku", "lane": "claude", "kinds": ["advisor", "implementer"]}]
  },
  "roles": {
    "second-opinion": {"tier": "medium", "kind": "advisor", "lane": "codex"},
    "implementer-fallback": {"tier": "medium", "kind": "implementer", "lane": "claude", "model": "sonnet"}
  }
}
```

Keep the `env` block of Profile A for sonnet subagents.

| Work | Model |
|---|---|
| Main session | your account default (set it with `/model`) |
| All subagents | sonnet |
| `implementer` role (writes the code) | luna (Codex) |
| Code written when a Codex run fails (quota or rate limit, auth, no binary) | sonnet |
| External code review, second opinion | sol (Codex) |

`codex-limits.py` shows the remaining Codex allowance; dispatch does not use it. When a
Codex run fails with a quota, rate-limit or auth error, or the `codex` binary is missing,
the engineer writes the code with the `implementer-fallback` model.

### Add-on: an Anthropic API key

The `core-hooks` hooks and `claude-call` make headless Claude calls. By default they use
`claude -p` and your subscription limit. To send them to API credits instead, put a
command that prints the key in `env`. The example reads the macOS keychain:

```json
{
  "env": {
    "STARTERKIT_ANTHROPIC_KEY_COMMAND": "security find-generic-password -s anthropic-api-key -w"
  }
}
```

The shell runs the value. Do not put the key itself in it. Use a command that reads the
key from a keychain or a secret manager.

## Check the result

Run `starterkit-role --list` (README "Check the setup" gives the full path). Each line
shows a role, its model and its lane. A `none` line is a step that the pipeline skips and
names in its report.
