# Branches

Branch names (default, protected, integration) come from `starterkit-role --branches`. A branch in both lists keeps the rules of a protected branch.

- A commit on an unprotected branch needs no separate approval.
- On a protected branch, create a work branch first. Commits, pushes, and pull requests into a protected branch follow `references/push.md`.
- Keep the history of the default and integration branches linear. A work branch can hold any commits, including merges from its base, but it lands as one squash commit: `gh pr merge --squash`, or a branch-closing squash after you rebase it onto that branch. Do not land it as a merge commit or as its own commits.
- Promote an integration branch into the default branch as one squash commit each time, unless the owner asks otherwise. Do not fast-forward the default branch to it or create a merge commit.
- For a promotion, run `git commit-tree <integration-sha>^{tree} -p origin/<default> -F <message-file>`. Its tree is the verified integration head, and its only parent is the current default branch. The pull request diff then shows only the new changes and has no conflicts. Check that `git diff <integration-sha> <new-sha>` prints nothing.
- Push that commit on a new short-lived branch. Open a pull request into the default branch, so that the required checks run on that commit. Land it with `gh pr merge --squash` (one commit; message rules in `references/commits.md`).
- This rule gives no right to push to, open a pull request into, or merge into the default branch: `references/push.md` applies.
- Delete that short-lived branch under the deletion rule below.
- Outside the GitHub issue delivery workflow, if several completed pieces of work can land on a protected branch together, land them together. Its required checks then run once. Collect the pieces on an integration branch and promote it as above. Without one, collect them on a short-lived branch cut from the protected branch, and land it with `gh pr merge --squash`. Each work branch lands on the short-lived branch as one squash commit. The last squash into the protected branch can combine logical changes (this overrides the atomic-commit rule in `references/commits.md`).
- After a squash lands on a branch, run `git fetch`. Rebase onto `origin/<updated-branch>` each of your own open branches based on that branch. After a promotion, also rebase the integration branch. Do not rebase another person's work branches.
- For a branch cut before the squash, use `git rebase origin/<updated-branch> <branch>`. For a branch that contains squashed commits, use `git rebase --onto origin/<updated-branch> <old-base> <branch>`. `<old-base>` is the newest commit that the squash already contains: the commit a stacked branch was cut from, or `<integration-sha>` for the integration branch after a promotion.
- Before you rebase pushed commits, or push the rebased branch with `--force-with-lease=<branch>:<pushed-tip>`, get explicit approval under `references/push.md`. An unprotected integration branch, and your own work branch whose pull request targets such a branch, need no approval.
- In the GitHub issue delivery workflow, create the branch from the repository's default branch as `feat/<issue>-<slug>` or `fix/<issue>-<slug>`. Do not commit directly to the default branch.
- Obey the repository's branch policies and documented conventions.
- When a branch's work has landed or is abandoned, delete the branch locally and on the remote. Remove its worktree (`workflow/references/preflight.md`) and delete your own stashes, work-in-progress and backup branches. For work without a plan, also do the cleanup step of `task-management` `references/plans.md`, "Completing a plan", and report its result.
- Before you delete, check that the work is not lost; then delete without asking the owner:
  - Landed through a pull request: it reports `MERGED` (the next rule).
  - Landed through a branch-closing squash: the branch was rebased onto the integration branch just before the squash, so `git diff <branch> <squash-commit>` prints nothing.
  - Abandoned: the plan or backlog records the work as dropped.
- Delete a branch when its pull request is merged: `gh pr view <branch> --json state,headRefOid,author` reports `MERGED`. If `git ls-remote --heads origin refs/heads/<branch>` reports `headRefOid` as the branch tip, run `git push origin --delete <branch>`. If the local tip is equal to `headRefOid`, run `git branch -D <branch>`. A squash-merged branch is not an ancestor of the base, so `git branch -d` refuses it. Do not delete a merged branch that has an open pull request or is checked out in a worktree, or a local branch with commits after `headRefOid`.
- Do not delete these branches:
  - the default, protected and integration branches, and any branch that the repository's working agreement names as an integration branch, also as the head of a merged promotion pull request (for example, `dev` into `main`);
  - a branch that another person authored, or whose pull request another person authored.
