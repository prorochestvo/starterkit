Leaf of `core:dev-flow` (was skill `core:workflow`). Covers: Before acting on or reporting about an unopened repository/host, before a sweep across several, before creating a worktree or launching a subagent that changes files in parallel with other work, or when a branch worked in a worktree is merged, pushed, or abandoned

# Preflight

Before changing a repository or host not opened in this conversation — and always before a
sweep across several — inspect it: live sessions (`tmux`/`screen`, running agents, editors
with the tree open), uncommitted files (`git status`), unpushed commits
(`git log @{upstream}..`), and stashes (`git stash list`). Reporting a repository's state
counts as acting on it: `fetch` before saying what is done, in flight, or unstarted.

What you find decides how you work, not whether you work:

- Never commit, stash, reset, rebase, or switch branches over someone else's uncommitted or
  unpushed work, or in a checkout with a live session. Those operations change or hide
  work that is not yours.
- A dirty tree is not a blocker when your change does not touch those files. Keep the
  change independent: stage only your own paths (`git add <path>`, never `git add -A` or
  `git commit -a`), do not switch branches in that checkout, and when the change needs a
  different branch, use a separate worktree (`git worktree add`) instead.
- When the change does touch files someone else has in flight, defer it; report what is in
  flight and the command that re-runs the change once the tree is clean.

Give each subagent that needs its own checkout a worktree in your scratch directory
(`references/workflow.md`, Scratch files): `git worktree add -b <branch> <scratch-dir>/wt-<name> <base-ref>`.
Pass the absolute worktree path to the subagent and tell it to use absolute paths under
it in every file tool call, to run Git as `git -C <path> <command>`, and to start every
other Bash command with `cd <path> &&`. Never launch an Agent with
`isolation: "worktree"`: Claude Code puts that worktree under `<repo>/.claude/worktrees/`,
a protected path where each file write needs owner approval, and allow rules cannot
pre-approve it.

Remove each worktree you or your subagents created once its branch is merged, pushed, or
abandoned and its tree is clean: `git worktree remove <path>`. Never use `--force` or
recursive `rm`. If the harness denies a removal, report the worktree as a remaining item.
