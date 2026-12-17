Leaf of `core:dev-flow` (was skill `core:cli-github`). Covers: Delivering work tracked as GitHub issues; Working with the defined Projects v2 board; Creating, updating, reviewing, or handing off PRs

# GitHub issue delivery

Use only when the work is tracked as GitHub issues under the configured delivery workflow. If the Claude configuration directory has `skills-local/dev-flow/INDEX.md`, read it for this workflow and before any `gh` write to a repository it gates.

- Repository: current project's `origin`.
- Owner/assignee: the configured owner account.
- Pick highest-priority open `Todo` issue (`priority:high` > `priority:medium` > `priority:low`; tie: lowest issue number). Skip drafts and issues assigned to another person. Work one issue at a time.
- Assign it to the configured owner account and move to `In Progress`.
- Read the full issue, including attachments. Post implementation plan as an issue comment; do not commit plan files. Post material plan changes as follow-up comments.
- If a decision is required, post the question to the issue and move to `Blocked`. Resume when the owner responds.
- GitHub artifacts are English unless the task explicitly requires another language.
- Do not invent background polling in an agent session. Use a supported scheduled check only when requested; otherwise leave the issue blocked.

# GitHub Projects v2 delivery board

These settings apply only to the defined issue delivery workflow, not every GitHub repository.

- User-level GitHub Projects v2 board: the configured board.
- Statuses: `Todo`, `In Progress`, `Blocked`, `Done`.
- Repository issues are actual issues attached to the board, not board-only drafts.
- `Blocked` means the next action belongs to the owner: a decision or PR review/merge.
- `Done` is a consequence of completion, not an optimistic manual status. Require local tests/linters, green PR CI, completed issue subtasks, owner merge, and issue closure through `Closes #N`.

# GitHub pull requests

For the defined GitHub issue delivery workflow:

- Push the issue branch and open a PR whose body contains `Closes #N`.
- Verify the PR base is the intended default branch; a stacked PR may merge into its parent rather than the intended default branch. Check `baseRefName` before handoff/merge.
- Follow `references/github-access.md` for merge authorization. Move the issue to `Blocked` while awaiting owner review/merge.
- Respect `AGENTS.md` authorization for posting under the user's identity.
