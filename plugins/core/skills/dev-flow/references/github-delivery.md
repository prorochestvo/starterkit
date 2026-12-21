Leaf of `core:dev-flow` (was skill `core:cli-github`). Covers: Delivering work tracked as GitHub issues; Working with the defined Projects v2 board; Creating, updating, reviewing, or handing off PRs

# GitHub issue delivery

Use only when the work is tracked as GitHub issues under the configured delivery workflow. If the Claude configuration directory has `skills-local/dev-flow/INDEX.md`, read it for this workflow and before any `gh` write to a repository it gates.

- Repository: current project's `origin`.
- Owner/assignee: the configured owner account.
- Pick the highest-priority open `Todo` issue (`priority:high` > `priority:medium` > `priority:low`; tie: lowest issue number). Skip draft items and issues assigned to another person. Work one issue at a time.
- Assign it to the configured owner account and move its card to `In Progress`.
- Read the full issue, including attachments. Record the implementation plan in an issue comment or in a plan file. For a plan file, follow `references/plans.md` and add `- issue: <owner>/<repo>#<N>` below `# Task Breakdown`. Record material plan changes in the same place. Follow `references/plans.md` for review and agreement before implementation.
- If a decision is required, post the question to the issue and move the card to `Waiting` with `Waiting for` = `Owner`. Resume when the owner responds.
- GitHub artifacts are English unless the task explicitly requires another language.
- Do not invent background polling in an agent session. Use a supported scheduled check only when requested; otherwise leave the card in `Waiting`.

# GitHub Projects v2 delivery board

These settings apply only to the defined issue delivery workflow, not every GitHub repository.

- Board: the configured Projects v2 board. If the configuration names a board tool, change cards only with that tool.
- Statuses: `Todo`, `In Progress`, `Waiting`, `Done`.
- `In Progress` means a live agent session works on the card now. If the board has a `Session` field and the configuration names a board tool, that tool fills the field when the card moves to `In Progress`; do not fill it by hand.
- `Waiting` means the next action is not yours. Set the field `Waiting for` to one value:
  - `CI`: checks run on the PR;
  - `Review/merge`: the PR waits for owner review or merge;
  - `Owner`: an owner decision;
  - `Other task`: another card or PR must finish first;
  - `Slot`: no free session slot;
  - `External`: an outside service or person.
- When the blocker ends, move the card to `In Progress` if your session resumes it now, otherwise to `Todo`.
- A draft item on the board is a backlog item, next to the files in `.agents/plans/backlog/` (`references/backlog.md`); when you read the backlog, read both. When work on a draft is accepted, convert it to an issue in the target repository, then deliver it as an issue.
- Liveness comes from the environment, not from the agent: when the configuration has a stalled check, it returns an `In Progress` card with no live session to `Todo` and sets `Stalled since`.
- `Done` is a consequence of completion, not an optimistic manual status. Require local tests/linters, green PR CI, completed issue subtasks, owner merge, and issue closure by the PR that ends the task (see the pull request section).

# GitHub pull requests

For the defined GitHub issue delivery workflow:

- Push the issue branch and open a PR. Put `Closes #N` (`Closes <owner>/<repo>#<N>` for an issue in another repository) only in the body of the PR that ends the task; other PRs of the task do not carry it.
- Verify the PR base is the intended default branch; a stacked PR may merge into its parent rather than the intended default branch. Check `baseRefName` before handoff/merge.
- Follow `references/github-access.md` for merge authorization. Move the card to `Waiting` with `Waiting for` = `Review/merge` while the PR awaits owner review or merge.
- Respect `AGENTS.md` authorization for posting under the user's identity.
