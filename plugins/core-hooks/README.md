# core-hooks

Optional hooks for [`core`](../core/README.md). They are a separate plugin because two
of them send session data to paid external models. `core-hooks` declares `core` as a
dependency. `install.sh`, the project templates and an installation of `core` do not
enable `core-hooks`.

Every hook needs `bash` and `python3`; on Windows, Git Bash or WSL supplies `bash`.
Without `python3`, no hook runs and a note says so. `review-commit-msg.sh` bounds its
model calls with `perl`; without `perl`, only the hook timeout bounds them.

## Hooks

| Hook | Event | Function |
|------|-------|----------|
| `sessionstart-incubator-triggers.sh` | `SessionStart` (timeout 5 s) | Prints the approved trials of `core:agents` leaf `skill-incubator.md`, one line per trial, and nothing if there are none. Sends nothing outside the session. |
| `review-commit-msg.sh` | `PreToolUse` `Bash`, on `git commit` and `gh pr merge` (timeout 150 s), and on `gh pr create`, `gh pr edit`, `gh pr comment` and `gh pr review` (timeout 10 s) | Reviews the commit message against the commit conventions if the commit goes to a branch that `starterkit-role --branches` names (default, protected or integration). A rejected message blocks the commit, and the agent gets the reasons. If the reviewers fail, the commit continues. Commits on other branches are not reviewed. The reviewers are the role `commit-msg-review`. For a `gh pr` command, the hook checks the title and body text and calls no model. If the Claude Code setting `attribution.pr` is empty, an AI attribution line (for example "Generated with Claude Code") blocks the command. |
| `question-quorum.py` | `PreToolUse` `AskUserQuestion` (timeout 180 s) | Before you see a multiple-choice question, a panel of models answers it (the roles `quorum-voter`, `quorum-stand-in` and `quorum-escalation`). If fewer than two models are available, the hook calls no model and shows a note. If the panel agrees on every question of the call, the hook does not show the questions. It applies the agreed answers and does not ask you. If the panel disagrees or cannot answer a question, you see all questions of the call unchanged. |
| `userprompt-remark-marker.py` | `UserPromptSubmit` (timeout 5 s) | If a prompt starts with `~wtf` or `~ok`, adds an instruction to load `core:agents` leaf `skill-tuner.md`. Sends nothing outside the session. |

## Data sent to external services

- The two model hooks send the reviewed commit messages, and the multiple-choice questions
  with their options, to the models that their roles resolve to (`starterkit-role --list`).
- The `claude` lane sends to Anthropic, `codex` to OpenAI and `openrouter` to OpenRouter.
- The quorum hook applies the agreed answers and does not ask you.

`scripts/with-core.sh` runs each hook. It finds the installed `core` plugin in
`${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json` and puts its `bin/` on
the `PATH` of the hook. If `core` is not installed, it prints one line that names
`core@starterkit` and does not block the action.

The user `settings.json` is in the same configuration directory. If a hook command there
names a file with the same base name, `with-core.sh` does not run the plugin copy. Thus
the hook does not run twice.
`scripts/test-with-core.sh` tests these cases and `hooks.disabled`.
`scripts/test-sessionstart-incubator-triggers.sh` tests the session-start trigger list.
`scripts/test-review-commit-msg.sh` and `scripts/test-question-quorum.py` test the two
model hooks.

## Disable the hooks

- For yourself: `claude plugin disable core-hooks@starterkit` (or `/plugin` in a session),
  or `claude plugin uninstall core-hooks@starterkit`.
- For one project: set `"core-hooks@starterkit": false` under `enabledPlugins` in the
  project's `.claude/settings.json`.
- One hook: add its name without the extension to `hooks.disabled` in `starterkit.json`
  (see the `core` README).

The change applies to sessions started after it.
