Leaf of `core:agents`. Covers: Make an OpenRouter call; read `openrouter-guide.md` for model choice, routing and failures.

# OpenRouter CLI

OpenRouter uses metered prepaid credits; it is not a default replacement for Claude or Codex. Call it only on a trigger that `AGENTS.md` permits; `openrouter-guide.md` (When to use) has the routing. For a role on the `openrouter` lane, pass the first field of the `openrouter` line of `starterkit-role <role>` to `-m`.

The CLI finds the key itself; never read, print, log, commit or disclose it. Never send secrets, credentials, `.env` contents, API keys, tokens, customer data or private data that the task does not need. Send code from a private repository to `free` or an unknown provider only when the owner permits it. Redact sensitive information before you send context.

```bash
openrouter-cli [-t TIER|-m MODEL] [-s SYSTEM] [-n MAX_TOKENS] [-T TEMP] [--think [low|medium|high]] [--caller NAME] 'PROMPT'
```

| Tier | Use |
|---|---|
| `free` | Default for mechanical work that is easy to check; $0. `AI_OPENROUTER_TIER` in the environment or the key `.env` sets another default. |
| `summary` | Summarize, translate, classify or extract supplied text; use for large input. |
| `draft` | Write text or code that the caller checks and edits. |
| `review` | Independently review a focused diff, design or plan; medium reasoning by default. |
| `cheap` | Use when free models are not adequate or reliability matters more. |
| `luna` | Use for higher quality when the result must be correct. |

The CLI holds the model lists. Use `free` when it can do the task; use a paid tier only when there is a reason.

With only an argument, it is the prompt. With stdin and an argument, stdin is context and the argument is the instruction:

```bash
some-command | openrouter-cli -t summary 'Summarize this supplied text.'
```

Send only the context that the task needs. Do not make duplicate calls or speculative retries. Before large batch work, run `openrouter-cli budget`. Call more than one model automatically only for a comparison. Give `--think` only when the model and the task get a clear benefit from it; never for mechanical work.

For an independent review, send a focused diff, design or plan and the applicable constraints. Ask for specific findings with file and line evidence. Verify each finding against the code before you apply a change. Use `-t review` unless the owner or the workflow names a model.

The answer goes to stdout and a cost line goes to stderr. For a long answer, redirect stdout to a file in the scratch directory and read only the part you need. Examine the answer before you use it.

Pass `--caller <script name>` when a script calls the CLI.

`openrouter-cli budget` shows spend and free request use.
`openrouter-cli models [SUBSTRING]` queries the live model catalog.

Read `openrouter-guide.md` before you choose a model for `-m` yourself (a role's model needs no choice), when a call fails, for a Gemini call, or when you are not sure OpenRouter is the right lane.
