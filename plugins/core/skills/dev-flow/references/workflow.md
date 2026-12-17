Leaf of `core:dev-flow` (was skill `core:workflow`). Covers: Development workflow for repository and host changes - the implement/gate/commit/review/push sequence, the gate and its fallback, preflight before touching a repository or host, read-only status reports and multi-repo sweeps, the review cycle, and extraction of reusable standards.

# Development workflow

Apply this skill when implementing or reviewing development changes, when reporting the state of a repository or host, and before a sweep across several of them. Follow the global `AGENTS.md` permissions and the existing `pipeline:*` specialists. Load only relevant references, without weakening mandatory steps.

Work only in the repository where the owner opened this session and on the hosts that this repository's documentation or the task names. Do not read plans or backlog from, change, report on, or launch agents into another repository or host unless the owner asks for it in this session's chat or a loaded skill's procedure sends the change there (for example `skill-tuner.md` step 6, `core:agents`). A plan or backlog entry in this repository that lists another repository is not such a request. Leave an item for another repository open where it is recorded (`references/owner-feedback.md`, Scheduling gate); do not act on it or ask the owner about it here. If the scope permits work in another repository or on a host, follow `references/preflight.md` before you start that work.

| Reference | Load when |
|---|---|
| `references/preflight.md` | Before acting on or reporting about an unopened repository/host, before a sweep across several, before creating a worktree or launching a subagent that changes files in parallel with other work, or when a branch worked in a worktree is merged, pushed, or abandoned |
| `references/verification.md` | Implementing or verifying code changes |
| `references/review.md` | Running the mandatory review cycle or a requested review |
| `references/standards-extraction.md` | User feedback or review yields reusable rules |

## The sequence

Once a task is understood and any stated blocker is resolved, run it end to end without progress check-ins and without asking to start the next agreed item:

1. implement;
2. run the gate;
3. commit;
4. the parallel reviewers: fix P0 findings and route the rest by severity
   (`references/review.md`); re-run the gate; commit;
5. the standards audit, when the diff has code or instruction files
   (`core:code-standards-auditor`, `references/review.md`); fix P0, route the rest;
   re-run the gate; commit;
6. push (branch rules in `references/git-push.md`);
7. report once, at the end.

Commit before every reviewer, never after: reviewers hold write tools and may check out other revisions. Do not invoke external reviewers unless `references/review.md` permits it. `references/git-*.md` govern Git mechanics; `references/github-*.md` govern GitHub operations; the `contract-*.md` leaves of `core:engineering` govern implementation requirements. Rule extraction is event-driven, not an obligatory step after every review.

Solve problems that have happened, not ones that might. Do not propose, build, or keep a fallback, contingency path, or safeguard for a failure that has not occurred (for example, a standby CI path on hosted runners in case the self-hosted runners fail), unless the user asks for it, an agreed plan includes it, or a loaded skill or contract requires it; handle the failure when it happens.

Start independent tasks at once as parallel background agents, each writer in its own worktree (`references/preflight.md`). Do not ask first. Run them in sequence only when the owner says so. Set the model to `sonnet` when you start a subagent, unless a role or the owner sets another model (`references/pipeline.md`, Models and effort).

## The gate

The gate is `make verify` (linters, static analysis, tests). A repository without that target does not stop the work:

- run its documented checks instead - README or CI config: tests, lint, static analysis;
- none documented: proceed and say so in the report;
- either way, propose the missing `make verify` target in the final report;
- never improvise a gate: do not invent a check the repository does not document and present it as the gate.

The same applies to `make test` and `make deploy`: a missing target is reported with a proposal, not replaced by an ad-hoc command.

## Scratch files

Write temporary files (commit messages, prompts, model or reviewer output) only in your own subdirectory of the session scratchpad. Create it once at the start of the task with `mktemp -d "$SCRATCHPAD/<project>-<task>-XXXXXXXX"` and write the path it prints literally in every later command: a shell variable does not survive into the next Bash call. Never write a file at the scratchpad root: parallel agents of one session share it and overwrite each other's files.

Do not create a per-task build or package cache (for example `GOCACHE`, `GOMODCACHE`, or a Gradle or npm cache): use the tool's default cache. Remove an isolated cache only with its path in the same command (`GOCACHE=<path> go clean -cache`, `GOMODCACHE=<path> go clean -modcache`). Never run these commands on the default caches.

## Reporting

One report at the end of the sequence: what changed, the gate's result (or that no gate exists and what was run instead), the review outcome, the commits and the push, backlog entries filed, and any proposal (gate target, follow-ups). Steps only the owner can run are handed over as one runnable command (`core:engineering` leaf `contract-operator-actions.md`), never as a prose blocker list.

Before you report completion or answer what is done or left, verify this session's results. Check that each decision from this session took effect. Where applicable, check the actual installed or deployed state. For repository checks, fetch first as directed by `references/preflight.md`. Verify the commits, pushes, and merges that the task requires under `references/git-branches.md` and `references/git-push.md`. Finish and verify this session's authorized, in-scope work in the same turn. Include other sessions in the report only if the owner asks. Follow the Autonomy section of the global `AGENTS.md` for questions, approvals, and handoffs.
