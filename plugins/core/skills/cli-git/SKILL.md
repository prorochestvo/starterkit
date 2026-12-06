---
name: cli-git
description: Rules for Git commits, branches, push, and history operations.
---

# Git CLI

Use this skill for Git operations. Read only the references needed by the operation; multiple references may apply.

For approval rules in this skill, treat `main` and `stage` as protected in every repository.

| Reference | Load when |
|---|---|
| `references/commits.md` | Creating, amending, or reviewing commits |
| `references/branches.md` | Creating, naming, switching, or deleting branches, landing a branch as a squash commit, rebasing branches after one, removing worktrees, promoting an integration branch into the default branch, or checking commit permissions |
| `references/push.md` | Pushing or rewriting remote history; creating, moving, deleting, or pushing a tag; committing to a protected branch; opening, merging, or closing a pull request into a protected branch |

Global approvals in `AGENTS.md` remain binding even if a reference is not loaded. Follow repository-enforced conventions where applicable.
