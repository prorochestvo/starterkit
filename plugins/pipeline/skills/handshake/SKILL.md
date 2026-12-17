---
name: handshake
description: Write a self-contained handoff file for the next session on a topic.
argument-hint: [topic]
disable-model-invocation: true
---

The user is closing this session. Write a self-contained handoff document for the next session. Use `$ARGUMENTS` as the topic slug when it is not empty. If it is empty, choose the most useful single-word slug from session context. Use the dominant open concern, a deferred item, or `session` as the last choice.

## Step 1: Locate the project root

Run `git rev-parse --show-toplevel`. If it succeeds, use that path as the project root. If it fails because the directory is not a Git repository, use the current working directory.

## Step 2: Decide the filename

Apply these slug rules:

- Use lowercase, kebab-case, ASCII characters only.
- Strip leading slashes and paths from `$ARGUMENTS`. The runtime may pass `caching` for `/handshake caching`. Also handle ` /caching/ stuff `.
- For a multi-word Russian or English topic, transliterate or shorten it. Make the slug readable in a file listing.

Use this target path: `<project_root>/logs/handshake-<slug>.md`.

Create `<project_root>/logs/` if it does not exist. If the target file exists, add `-2`, `-3`, and later suffixes until you find an unused name. Do not overwrite an existing handoff.

## Step 3: Gather the context

Run these commands in parallel when possible. Do not wait for agents.

- `git status --short` to record the working tree state.
- `git log --oneline -20` to review recent commits.
- `git branch --show-current` to record the branch name.
- Read `AGENTS.md` and `CLAUDE.md` if they exist. Record the project rules that apply.
- Scan the current conversation for completed work, deferred work, explicit limits, and pending decisions.
- If the project uses `.agents/plans/`, check it for open plans. Then check `plans/` if the project uses that convention.

## Step 4: Write the handoff

Write a Markdown file in English. The reader is a future session with no prior context. Use the project's tone for headings. Include these sections in this order:

### Header

- Add a one-line intro: `Handoff from session of <today>`. Get the date with `date +%F` via the Bash tool. Do not hard-code it. If `date` is unavailable, omit the intro.
- Record the branch name.
- Record whether the working tree is clean or dirty. List changed files when it is dirty.
- Record test and lint status if session context provides it.

### Why this handoff exists

- State the specific concern for the next session.
- State what the user said about it. Quote a short excerpt when useful, in the user's language.
- State what was not done and why. Identify deferred work, out-of-scope work, or missing input.

### Known state of the topic

- Survey the relevant files and code surfaces. Give exact paths and line numbers when useful.
- Record decisions from earlier sessions. Flag decisions that need explicit user approval before anyone changes them.

### What to do first

- Give the next session a concrete first action. Usually, tell it to ask the user before dispatching agents or writing code.
- If several paths are plausible, list the questions that will choose between them.

### Hard constraints

- Record the project rules and the user's instructions that apply to this topic.
- State actions that the next session must not take silently.

### House rules (abbreviated)

- Record test and lint commands, plus the branch policy.
- Write: `Reference the project instructions for the full canon.`

### Useful invocations

- List three to five Bash commands that the next session will likely need first.

### How to start the session

- Give the user clear instructions for loading this file in a new session.
- You may include a Russian prompt as an example only: `прочти <path> и продолжаем по теме`.

## Step 5: Confirm

After you write the file:

- Print its absolute path.
- Print a summary of three or four lines.
- Print an exact, paste-ready prompt for the next session. Example: `прочти <path> и продолжаем по теме`.

## Guidance

- Be specific. Name exact files, symbols, and details. For example, write `` `internal/services/reference/agent.go` holds `emotionsCache`, backed by `threadsafe.Cache[…]` with a TTL.``
- Do not add filler or motivational text. Every sentence must help the next session continue.
- Defer detailed project rules to `AGENTS.md` and `CLAUDE.md` when they exist. Name the rules that apply to this topic.
- Do not invent state. If test status is unknown, write `not verified`. If a value is unknown, use a placeholder and flag it.
- Keep the handoff concise. A useful 60-line file is better than a 400-line essay that hides the next action.
