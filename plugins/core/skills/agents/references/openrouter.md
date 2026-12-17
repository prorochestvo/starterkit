Leaf of `core:agents` (was skill `cli-openrouter`). Covers: Access OpenRouter models via one CLI for explicitly requested models, independent code and architecture reviews, model comparisons, primary-model quota fallback, and cost-conscious text analysis, and choose which OpenRouter model fits a task from the curated catalog `models.toml`. Claude Code remains the execution agent.

# OpenRouter CLI

The bundled `openrouter-cli` gives access to models from many providers through OpenRouter. This skill is the entry point for the `openrouter` lane. The `core:agents` leaves `claude.md` and `codex.md` are the entry points for the `claude` and `codex` lanes.

OpenRouter is a **metered external resource**: it uses prepaid credits. Do not use it as a default replacement for Claude, Codex or the current session.

The CLI finds the API key itself. If `AI_OPENROUTER_KEY_COMMAND` is set, the key is the output of that shell command. If the command fails, the run stops with the exit code of the command and uses no other source. If the variable is not set, the key is `AI_OPENROUTER_KEY`, in this order: the environment, `${XDG_CONFIG_HOME:-$HOME/.config}/cli-openrouter/.env`, `${CLAUDE_SKILL_DIR}/scripts/.env`. If the API rejects a key, the CLI tries the next one. The CLI reads the two variables from the same places.

`${CLAUDE_SKILL_DIR}/scripts/env.example` shows the file format. Never read the key yourself. Never print, log, commit or disclose the key.

## When to use

Use OpenRouter when:

- the owner explicitly asks for `openrouter`;
- the owner asks for a specific model through OpenRouter;
- a role resolves to the `openrouter` lane (pass the first field of the `openrouter` line of `starterkit-role <role>` to `-m`);
- a primary model or integration is not available or is out of quota;
- an OpenRouter model can do a simple mechanical task at a lower cost;
- the task is to compare or test specific OpenRouter models;
- the owner explicitly asks for an independent code or architecture review through OpenRouter.

Examples of mechanical tasks: rewrite, summarize or translate supplied text or logs, classify, extract, generate boilerplate.

Do **not** use OpenRouter only because it is available.

Routing by model:

- A model that has a `claude` or `codex` entry in the `starterkit-role` tiers (`high`, `medium`, `low`) runs on that lane, not through OpenRouter.
- Claude models always run through Claude Code (`claude -p`), never through OpenRouter.
- If the `codex` lane is not available or is out of quota, this CLI can query the OpenRouter id of a `codex`-lane model.
- Any other paid model through OpenRouter is a rare exception. It needs a stated reason, unless a role or another skill routes it here.

## Claude Code is the execution agent

Claude Code reads the repository, selects the minimum safe context, calls `openrouter-cli` and examines the result. Claude Code also edits files, runs commands and tests, and verifies. OpenRouter gives only **model responses**: it has no agent harness and applies no changes. Do not imply that a text response runs edits or tools.

The model ID selects a **model**, not a harness. For example, `-m openai/...`, `-m anthropic/...` and `-m google/...` all make direct OpenRouter API requests through the same CLI. Do not add `--agent`, provider-specific subcommands or a separate `codex-openrouter` wrapper. Do not call the Codex or Claude agent CLIs only because the selected model is from their provider.

If the `codex` lane is out of quota or its CLI is not available, do **not** call Codex only to get a model response. Claude Code may instead call `openrouter-cli -m MODEL` with a focused question and the necessary sanitized context. OpenRouter bills separately from the quota of the `codex` lane.

If a workflow needs Codex-specific agent tools, a direct OpenRouter text call is not a replacement. Obey the explicit contract of that workflow, and do not claim that the two are equivalent.

For an independent review, send a **focused diff or design**, not a full repository. Give the model the applicable constraints and ask for specific findings with file and line evidence. Verify each finding against the code before you apply a change. Do not run a panel of models automatically. Select the model as "Curated model selection" says.

## CLI

Canonical invocation:

```bash
openrouter-cli [-t TIER|-m MODEL] [-s SYSTEM] [-n MAX_TOKENS] [-T TEMP] [--think [low|medium|high]] [--caller NAME] 'PROMPT'
```

A script that calls `openrouter-cli` passes `--caller <script name>`. The CLI sends the name in
the `X-Title` header, and the OpenRouter activity page shows the spend per name. The default
is `claude-code`.

To see the current spend and the use of free requests:

```bash
openrouter-cli budget
```

To query the live model catalog, with current prices and context limits:

```bash
openrouter-cli models [SUBSTRING]
```

If model availability, IDs, context limits or prices are important, do not use them from memory. Query the live catalog.

- Model catalog: https://openrouter.ai/models
- Documentation: https://openrouter.ai/docs

## Input

With only an argument, the argument is the prompt:

```bash
openrouter-cli 'PROMPT'
```

With piped input and an argument, the argument is the instruction and stdin is the context:

```bash
some-command | openrouter-cli 'INSTRUCTION'
```

Prefer this form for large input:

```bash
git log -1 --pretty=%B | openrouter-cli -t free \
  'Rewrite as a Conventional Commits header. Output only the header.'
```

Send only the context that the task needs. Do not send a full repository, a large diff, a large log, a conversation history or an unrelated file without a check of what the task needs.

## Tiers

The CLI defines the mapping from tier to models and is the source of truth. Do not copy the model lists of the tiers into this skill: they change, and the CLI maintains them.

| Tier | Use |
|---|---|
| `free` | Default for mechanical work that is easy to check |
| `cheap` | When free models are not adequate or reliability is more important |
| `luna` | Output of higher quality, when the result must be correct |

Use this default:

```bash
-t free
```

Use a higher tier only when there is a reason.

If the request names a model or the task needs a specific model, use:

```bash
-m MODEL
```

Select that model from `models.toml` (see below). To find current model IDs:

```bash
openrouter-cli models SUBSTRING
```

## Curated model selection

`models.toml` holds the curated list of models, grouped by developer country and vendor. Each entry has destination tags and an approximate cost tier. Look there first when you must select an OpenRouter model and the request does not name one. Examples: a review, a comparison, a fallback, or a task that the `free` tier cannot do. The file is **not** the live provider catalog or a verified benchmark. A Claude model in the list does not change the routing: Claude models run through Claude Code.

`${CLAUDE_SKILL_DIR}/models/openrouter.json` holds only the aliases that other skills resolve with `model-id --openrouter` (`muse`). It is not a full OpenRouter catalog. Do not copy quality rankings or fixed prices into this skill: quality depends on the evaluation task, and cost depends on tokens and prices. The curated estimates are only in `models.toml`.

Use `openrouter-cli -m ALIAS` (the table name of the entry, for example `muse`) for an entry with a verified ID. Use `-m provider/model` for any valid live OpenRouter ID. An entry with an empty `id` is documentation only until the ID is verified and filled. Do not guess IDs. Catalog aliases need Python 3.11+ (`tomllib`); on an older `python3` only the `model-id` aliases resolve.

To choose a model:

1. Keep the entries whose `destination` names the task (`code-review`, `architecture`, `reasoning`, `large-context`, `mechanical`, `quick-check`, …) and whose `id` is filled. Skip entries with `explicit_only = true`: they run only when the owner names them.
2. Take the lowest `cost_tier` among them, and the higher `score` in a tier. Use a higher tier only when the task needs it. The header of the file lists preliminary selections for each task. `score` is a survey opinion, and it is weak where `score_n` is below 3.
3. Check the live price and context of the model with `openrouter-cli models <id>`.
4. Call the model by alias (`openrouter-cli -m <alias>`). Give the alias and the reason in the report.

An `id` that starts with `~` follows the latest model version of the vendor. Obey the routing rules above. Never run every listed model automatically. Follow the section "Gemini by name" below for every Gemini call, including catalog aliases.

## Cost discipline

- Do not make duplicate calls or speculative retries.
- Before large batch work, run `openrouter-cli budget`.
- Do not run more than one model automatically unless a comparison is part of the task.
- Do not enable reasoning for mechanical work.

The CLI disables reasoning by default. Enable it only when the selected model and the task get a clear benefit from it:

```bash
openrouter-cli --think low '...'
openrouter-cli --think medium '...'
openrouter-cli --think high '...'
```

## Sensitive data

OpenRouter is an external service. Do not send:

- secrets or credentials;
- `.env` contents;
- API keys or tokens;
- customer-sensitive data;
- private data that is not related to the task.

Do not send code from a private repository to free or unknown providers unless it is explicitly permitted. Redact sensitive information before you send context.

## Failures

The CLI does provider fallback and retries of transient errors itself. If a request still fails:

1. Read the error.
2. Check the current model with `openrouter-cli models`.
3. If it is applicable, check the budget with `openrouter-cli budget`.
4. If the API behavior has possibly changed, check the current OpenRouter documentation.
5. Retry only after you understand the failure. Do not spend credits on more retries of a failure that has no explanation.

## Output

Model output is not automatically authoritative. Examine the result before you use it, most of all from the `free` and `cheap` tiers. Mechanical output should be independently checkable.

If OpenRouter is the fallback for an important task, apply the same verification that the primary workflow expects.

## Gemini by name

Call Gemini only when the owner asks for Gemini by name ("спроси у gemini", "уточни у gemini",
"что думает gemini", "ask gemini"). In all other cases, do not call Gemini (AGENTS.md, external
reviewers). The roles do not use Gemini: `code-review-external`, `second-opinion`,
`plan-review-external`.

```bash
openrouter-cli -m "$(model-id --openrouter g-pro)" --think high -n 8000 --timeout 300 "$(cat "<scratch>/gemini-prompt.md")"
```

Gemini on OpenRouter requires reasoning: without `--think` the call answers 400. Set a Bash
timeout of 310000 ms or more. The aliases are in `${CLAUDE_SKILL_DIR}/models/gemini.json`:
`g-pro` (default, `--think high`), `g-flash` (quick checks, `--think low`).

`<scratch>` is the literal path of your scratch subdirectory (`core:dev-flow` leaf `references/workflow.md`, Scratch files).

Writing the prompt:

- Gemini sees only the prompt. Put the question, the decision and the applicable code, diff or plan in it. Remove the parts that are not necessary.
- Ask for a specific verdict or a ranked recommendation, not an essay.
- For an independent check, do not give your own conclusion first.

Quote the position of Gemini or summarize it accurately, and label it as the position of
Gemini. State your own position. If you disagree, say why and give a recommendation. Never
show the output of Gemini as your own analysis.
