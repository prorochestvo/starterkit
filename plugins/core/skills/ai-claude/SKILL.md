---
name: ai-claude
description: Invoke a fresh headless Claude (`claude -p`) for utility LLM calls and fresh-context checks - distill a transcript or log, review a text against rules, look at a question without this session's assumptions. Use when the user says "спроси свежего клода", "прогони через haiku", or when a script/hook needs an embedded Claude call. Not a second opinion - same model family; Codex and Gemini run only where `ai-codex` and `ai-gemini` say.
---

# Headless Claude calls

`claude -p` runs one prompt without interaction and prints the response. This skill is
the entry point for the `claude` lane. The model family is the same as in this session:
the call is a utility call, not a second opinion. It uses the Claude quota.

## Canonical invocation

```bash
printf '%s' "CONTEXT" | claude -p --model opus 'QUESTION' 2>/dev/null
```

- `claude -p` appends piped input to the prompt. Put large context on stdin and the
  instruction in the argument.
- Model aliases: `opus` (default, for tasks that need judgment), `sonnet`, `haiku` (only
  for mechanical checks where latency is critical), `fable`.
- A call with only a prompt makes no tool calls, thus no PreToolUse hook runs. The child
  still loads `~/.claude/settings.json`.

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
  `ai-codex` and `ai-gemini` say. `cli-openrouter` is the entry point for the
  `openrouter` lane.
- For work that the session can do itself: the child has no session context, starts
  slowly and uses quota.
