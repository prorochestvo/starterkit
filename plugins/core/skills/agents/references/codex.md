Leaf of `core:agents`. Covers: Ask Codex (OpenAI's `codex` CLI, GPT models) a question or an alternative take on a plan, code fragment, or decision. Use only when the user asks for Codex by name ("спроси у codex", "уточни у codex", "что думает codex/gpt", "ask codex"), asks for a `review` or a `second-opinion`, a review blocker is contested, a `pipeline:working-agreement` stage names Codex (the external plan review, the code review, a blocking decision), a work-type route that the Codex gate of the global AGENTS.md permits names Codex, or a skill's procedure names a Codex model for one of its steps. Never call Codex on your own initiative.

# Ask Codex

`codex exec` runs the OpenAI agent CLI without interaction. This skill is the entry
point for the `codex` lane.

## When to call

Call Codex only in these cases:

- the owner asks for Codex by name;
- the owner asks for a `review` or a `second-opinion`;
- a review blocker is contested;
- a `pipeline:working-agreement` stage names Codex (the external plan review, the code review, a
  blocking decision);
- the procedure of a skill names a Codex model for one of its steps;
- a work-type route that the Codex gate of the global `AGENTS.md` permits names Codex for
  the work.

In all other cases, do not call Codex (AGENTS.md, external reviewers).

If a role applies, the model comes from `starterkit-role <role>`: pass the first field of
the `codex` line to `-m`. `core:dev-flow` leaf `review.md` names the roles.

Other entry points, all leaves of `core:agents`: `claude.md` (the `claude` lane),
`openrouter.md` (the `openrouter` lane); `openrouter-guide.md` (section "Gemini by name").

## Canonical invocation

```bash
printf '%s' "CONTEXT" | codex exec --ephemeral --skip-git-repo-check -s read-only \
  -m "$(model-id luna)" 'QUESTION' -o "<scratch>/codex-out.txt" > "<scratch>/codex-full.log" 2>&1
cat "<scratch>/codex-out.txt"
```

Set a Bash timeout of 300000 ms or more.

`<scratch>` is the literal path of your scratch subdirectory (`core:dev-flow` leaf `workflow.md`, Scratch files).

- `codex exec` appends piped input as a `<stdin>` block. Put large context on stdin and
  the question in the argument.
- `-o FILE` holds the final answer. Stdout contains much other output, thus it goes to
  the log file.
- `--ephemeral` keeps a single call out of the session history.
  `--skip-git-repo-check` permits a run outside a git repository.
- `-C /path/to/repo` lets Codex read a repository. The read-only sandbox runs read
  commands without approval. Keep `-s read-only`. Never use
  `--dangerously-bypass-approvals-and-sandbox`.
- `codex exec` waits for standard input when stdin is open. If all input is in the arguments,
  close standard input with `< /dev/null`. If you pipe context, use a command that finishes
  and closes the pipe.
- `-s workspace-write` cannot write under `.agents/`. For plan text, run `-s read-only`,
  ask for the full text as the final message, and write the file from the calling session.
- Never pipe the stdout of codex into `head` or another command that closes the pipe
  early. Codex stops on SIGPIPE and does not write the `-o` file.

## Model choice

An alias names each model. The exact ids are only in `${CLAUDE_SKILL_DIR}/models/codex.json`.
`model-id <alias>` (a command on `PATH`) prints one id, and `model-id --openrouter luna`
prints the OpenRouter router id of the same model family (`~openai/gpt-luna-latest`). To upgrade a model, change one line in that
file and no other file. Always pass `-m`: the account default in `~/.codex/config.toml`
is for manual use. To raise the effort, put `-c model_reasoning_effort="high"` before
the prompt.

| Use for | Invocation |
|---------|------------|
| quick questions, small checks (default) | `luna`: `-m "$(model-id luna)"` |
| mid-weight reviews | `terra`: `-m "$(model-id terra)"` |
| contested calls, architecture, tricky bugs | `sol`: `-m "$(model-id sol)" -c model_reasoning_effort="high"` |
| strongest option | `astra`: `-m "$(model-id astra)" -c model_reasoning_effort="high"` |

## Writing the prompt

- Codex does not see this session. Give a complete context (stdin block or `-C`
  directory).
- Ask one specific question. Ask for a verdict or a ranked recommendation.
- For an independent check, do not give your own conclusion first.

## Reporting back

- Quote the position of Codex or summarize it accurately. Label it as Codex (GPT).
- State your own position. If you disagree, say why and give a recommendation. Never
  show the output of Codex as your own analysis.
