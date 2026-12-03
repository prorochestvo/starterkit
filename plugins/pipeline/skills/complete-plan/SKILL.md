---
name: complete-plan
description: Move a finished plan from .agents/plans/ to .agents/plans/completed/ under its unchanged YYMMDD.NNNN.slug.md name (git mv, no rename), after verifying the project's test and lint gates pass and the plan matches what was built. Use when all acceptance criteria of an active plan are met.
argument-hint: <YYMMDD.NNNN | NNNN | slug | filename>
---

Move the active plan that `$ARGUMENTS` identifies from `.agents/plans/` to
`.agents/plans/completed/`.

The rules (gates, cleanup, the fixed plan id, legacy shapes) are in the `task-management`
skill (reference `plans.md`, section "Completing a plan"). This skill only runs them
in order. If you cannot load the `task-management` skill, stop and report:
install core@starterkit.

Steps:

0. If a root `plans/` directory exists, stop: the project is not migrated. Run
   `pipeline:onboard` first.
1. Resolve the source to exactly one file in `.agents/plans/`:
   - a plan id `YYMMDD.NNNN` → `.agents/plans/YYMMDD.NNNN.*.md`;
   - a number `NNNN` (or legacy `NNN`) → the one file that has that number
     (`*.NNNN.*.md` or the legacy `NNN-*.md`);
   - a slug → `.agents/plans/*.<slug>.md` or the legacy `.agents/plans/*-<slug>.md`;
   - a full filename → use it directly.
   If no file or more than one file matches, stop and ask the owner to choose.
2. **Cleanup.** Do the cleanup step of "Completing a plan": remove what you or your
   subagents created. Do not use `rm -r`.
3. **Verify completion gates.** Run the test and lint commands that the project's
   `AGENTS.md`/`CLAUDE.md` documents (for example `make verify`, `make test`,
   `flutter analyze && flutter test`). If they are not documented, ask the owner; do
   not guess. If one fails, stop and report. Do **not** move the file.
4. **Verify that the plan is accurate.** Compare its acceptance criteria with the
   implementation. If they differ, ask the owner to update the plan file first, then
   run this skill again.
5. Move the file **unchanged**. The id `YYMMDD.NNNN` is permanent, and a legacy
   `NNN-slug.md` also keeps its name:

   ```sh
   git mv .agents/plans/<file> .agents/plans/completed/<file>
   ```

   If the destination exists, stop and ask: two plans cannot share a number, so the
   plan was completed before or a number was reused.
6. **Update path links.** A reference by id stays valid. A link with the directory
   path (`.agents/plans/<file>` in a `.agents/plans/README.md` index, another plan, a
   decision record) must now point to `completed/`. Search the repository for the
   filename and update each such link and each text that describes the plan as
   active. If the project has a check for broken plan references, run it.
7. Report the move, the new path, the removed and the remaining items with their
   sizes, and the space freed.

Do not change the plan during the move. Write what the plan leaves open (deferred
work, findings refuted and not fixed, decisions for the owner) into the plan
**before** you run this skill, as the last task of the plan.
