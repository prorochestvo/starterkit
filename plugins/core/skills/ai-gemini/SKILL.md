---
name: ai-gemini
description: Ask Gemini through OpenRouter when the user asks for Gemini by name ("спроси у gemini", "уточни у gemini", "что думает gemini", "ask gemini"). OpenRouter spends prepaid credits. The roles of a `review` and a `second-opinion` do not use Gemini. Never call Gemini on your own initiative.
---

# Ask Gemini

`openrouter-cli` sends one prompt to Gemini through OpenRouter. This skill is only for a
Gemini request by name.

## When to call

Call Gemini only when the owner asks for Gemini by name. In all other cases, do not call
Gemini (AGENTS.md, external reviewers).

Roles select the model for these calls, and the roles do not use Gemini:

- the external reviewers of a `review`: `code-review-external`;
- a `second-opinion`: `second-opinion`;
- the external plan review of the working agreement: `plan-review-external`.

Other entry points: `ai-claude` (the `claude` lane), `ai-codex` (the `codex` lane),
`cli-openrouter` (the `openrouter` lane).

## Canonical invocation

```bash
openrouter-cli -m "$(model-id --openrouter g-pro)" --think high -n 8000 --timeout 300 "$(cat "<scratch>/gemini-prompt.md")"
```

`<scratch>` is the literal path of your scratch subdirectory (`workflow`, Scratch files).

Gemini on OpenRouter requires reasoning: without `--think` the call answers 400.

Set a Bash timeout of 310000 ms or more: a model with high reasoning effort is slow, and
the request itself waits 300 s.

## Model choice

An alias names each model. The exact ids are only in `${CLAUDE_SKILL_DIR}/models.json`.
`model-id <alias>` (a command on `PATH`) prints one id. `model-id --openrouter <alias>`
prints the OpenRouter id. To upgrade a model, change one line in that file and no other
file.

| Use for | Invocation |
|---------|------------|
| contested calls, architecture, tricky bugs (default) | `g-pro`: `-m "$(model-id --openrouter g-pro)" --think high` |
| quick checks, small questions | `g-flash`: `-m "$(model-id --openrouter g-flash)" --think low` |

## Writing the prompt

- Gemini sees only the prompt. Put the question, the decision and the applicable code,
  diff or plan in it. Remove the parts that are not necessary.
- Ask for a specific verdict or a ranked recommendation, not an essay.
- For an independent check, do not give your own conclusion first.

## Reporting back

- Quote the position of Gemini or summarize it accurately. Label it as the position of
  Gemini.
- State your own position. If you disagree, say why and give a recommendation. Never
  show the output of Gemini as your own analysis.
