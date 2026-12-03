---
name: new-plan
description: Create a new plan file in .agents/plans/ as YYMMDD.NNNN.slug.md - named by plan-name.sh, written from the standard task-breakdown template of the task-management skill, consuming a backlog entry when the plan comes from one. Use when starting any non-trivial piece of work that needs a plan before implementation.
argument-hint: <title or kebab-case slug> [backlog entry filename]
---

Create a new plan file in `.agents/plans/` for `$ARGUMENTS`: a title or slug, and
optionally the backlog entry that the plan comes from.

The rules (tree, names, template, backlog handover) are in the `task-management`
skill (its reference `plans.md`). This skill only runs them in order. If
`command -v plan-name.sh` finds nothing, stop and report: install core@starterkit.

Steps:

0. If a root `plans/` directory exists, stop: the project is not migrated, and a plan
   in `.agents/plans/` would restart the numbers. Run `pipeline:onboard` first.
   `plan-name.sh` also refuses to run in that state.
1. Check the title: it must describe the intent (`add rate limiting`, not `task`). If
   it is empty or meaningless, stop and ask for a title.
2. Get the file name from the script, never by hand:

   ```sh
   plan-name.sh -t '<title>'        # from the repo root
   ```

   It prints `YYMMDD.NNNN.slug.md`: the date of today and the next free plan number in
   `.agents/plans/`, `completed/`, `history/` and all legacy shapes. That id is
   permanent for the plan.
3. Write `.agents/plans/<that name>` with the template from the `task-management`
   skill's reference `plans.md` (section "Creating a plan").
4. If the plan comes from a `.agents/plans/backlog/` entry: move the content of the
   entry into the plan. Fill the header line
   `backlog: <entry filename without .md> (raised <date>)`, and `origin plan: <id>`
   when the entry filename has a plan-id prefix. **Delete the backlog file**: accepted
   work is tracked as a plan, never in both places. Stage the deletion with the new
   plan, so that one commit has the handover.
5. Report the created path, the plan id, and the backlog entry that the plan used, if
   any.

Do not write production code. This skill only creates the plan file.
