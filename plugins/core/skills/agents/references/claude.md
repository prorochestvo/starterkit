Leaf of `core:agents` (was skill `ai-claude`). Covers: Invoke a fresh headless Claude (`claude-call`, or `claude -p` when the call needs tools) for utility LLM calls and fresh-context checks - distill a transcript or log, review a text against rules, look at a question without this session's assumptions. Use when the user says "спроси свежего клода", "прогони через haiku", or when a script/hook needs an embedded Claude call. Not a second opinion - same model family; Codex and Gemini run only where `core:agents` leaves `codex.md` and `openrouter.md` say.

# Headless Claude calls

A headless call runs one prompt without interaction and prints the response. This skill is
the entry point for the `claude` lane. The model family is the same as in this session:
the call is a utility call, not a second opinion.

## Single-turn calls: `claude-call`

Use `claude-call` (a `core` helper on `PATH`) when the prompt holds all the
material and the call needs no tools:

```bash
printf '%s\n\n%s' 'QUESTION' "CONTEXT" | claude-call -m opus -e medium 2>/dev/null
```

- The prompt is stdin only. `-m` takes `fable`, `opus` (default), `sonnet` or
  `haiku`; `model-id` gives their API ids. `-e` takes `low`, `medium`, `high`
  or `max`; without `-e`, the model default applies. `-s FILE` sets a system
  prompt.
- Route: when `STARTERKIT_ANTHROPIC_KEY_COMMAND` is set, the key is what that
  shell command prints and the call goes to the Anthropic Messages API. Some
  subscription plans include monthly API credits that pay for these calls; a
  `claude -p` call does not use them. When the variable is unset or empty, or
  the API call fails for any reason, the call goes to `claude -p`. After an
  API failure, `claude -p` runs without `ANTHROPIC_API_KEY` and
  `ANTHROPIC_AUTH_TOKEN`, so it uses the Claude subscription.
- `--api-timeout SECS` (default 900) limits the API route. A caller with a
  deadline sets about half of it, so `claude -p` has time to answer.
- stderr gets one line for each route used. API token usage is appended to
  `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/runtime-state/claude-call/usage.tsv`.
- To use the API credits, set the variable in the `env` of
  `~/.claude/settings.json`, for example
  `"STARTERKIT_ANTHROPIC_KEY_COMMAND": "security find-generic-password -s anthropic-api-key -w"`.

## Calls that need tools: `claude -p`

When the child must read files (`--tools "Read,Grep,Glob" --add-dir DIR`), use
`claude -p`. It always uses the Claude subscription quota.

```bash
printf '%s' "CONTEXT" | claude -p --model opus 'QUESTION' 2>/dev/null
```

- `claude -p` appends piped input to the prompt. Put large context on stdin and the
  instruction in the argument.
- Model aliases: `opus` (default, for tasks that need judgment), `sonnet`, `haiku` (only
  for mechanical checks where latency is critical), `fable`.
- A call with only a prompt makes no tool calls, thus no PreToolUse hook runs. The child
  still loads `~/.claude/settings.json`.
- To load no user settings or hooks in the child, add `--setting-sources ""`.

## Writing the prompt

- The child does not see this session. Include all that it needs.
- Ask for a specific verdict or a fixed structure, not an essay.
- For an independent check, do not give your own conclusion.

## Calling from hooks and scripts

1. A recursion guard is mandatory. Set a sentinel environment variable and check it at
   the top of the hook. Without the guard, a child that starts the same hook causes an
   endless loop. Set the two existing sentinels, `COMMIT_MSG_REVIEW_ACTIVE` and
   `PRECOMPACT_SYNTH_ACTIVE`, and your own sentinel for a new hook.
2. `PATH`: a hook environment can lack the directories where the CLI is installed.
   Prepend them. On macOS, for example, prepend `/opt/homebrew/bin:/usr/local/bin`.
3. Fail open: run the call with a timeout. A non-zero exit, an empty output or an output
   with a wrong shape means "no answer". A call that fails for lack of quota must not
   break the caller.
4. Check the shape of the output (`APPROVE`/`REJECT`, a known heading). Do not trust free
   text.

## When not to use this

- As a second opinion: the vendor is the same. External reviewers run only where
  `core:agents` leaves `codex.md` and `openrouter.md` (section "Gemini by name") say.
  `core:agents` leaf `openrouter.md` is the entry point for the `openrouter` lane.
- For work that the session can do itself: the child has no session context, starts
  slowly and uses quota.
