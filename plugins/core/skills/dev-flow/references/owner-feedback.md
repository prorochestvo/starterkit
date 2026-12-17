Leaf of `core:dev-flow` (was skill `core:task-management`). Covers: immutable `owner-feedback-YYYYMMDD.md` files that the owner writes (earlier `review-YYYYMMDD.*`), completion of all items, the new-task gate, progress records, and the archive step. Load it before you select or start new work, and when owner feedback is present.

# Owner feedback

Owner feedback is an `owner-feedback-YYYYMMDD.md` (or `.txt`) file in `.agents/plans/`
that the owner writes. A file with the earlier name shape `review-YYYYMMDD.md`/`.txt` is
also owner feedback and keeps its name. One file is one mandatory task that cannot be
divided, whatever the number of findings, questions or requested changes in it. An agent
does not generate or name it, unlike a plan.

## Authority and immutability

- Every item is mandatory. Do not reject, omit or downgrade an item, close it as
  "not applicable", defer it to the backlog, or silently replace it with a different task.
- The owner controls the source file. Do not edit its content, format, name or extension.
  Do not add checkboxes, status markers or notes.
- Ask the owner about ambiguous instructions. Discuss implementation details and suggest
  alternatives with the owner. Only an explicit owner decision can change the obligation
  to satisfy an item. Record that decision outside the source file.
- Do not apply the plan name scripts or the procedures to abandon or supersede a plan to
  an owner feedback file.

## Scheduling gate

- Before you start a **new** task, look in `.agents/plans/` for unfinished owner feedback
  files: `owner-feedback-YYYYMMDD.*` or the earlier `review-YYYYMMDD.*`.
- While such a file is open, do not start other new tasks, whatever their priority. The
  owner feedback comes first.
- If each remaining item is blocked on another plan, another repository or an owner
  decision, keep those items open and tracked. Start other new tasks in parallel and do
  not ask the owner. Select the order and the parallelism. Resume a blocked item as soon as
  its blocker clears.
- Work in progress when the file was opened can continue. This exception does not permit
  more new tasks.
- The owner can explicitly authorize a specific new task while the gate applies. The
  exception applies only to that task; the gate stays for other work.
- If more than one owner feedback file is open, all are mandatory. Do the oldest file
  first. Do not ask the owner about the order; do not drop a file.

## Execution and progress

- Read the full file and account for every item, including questions and conditional
  requests. The file is one task, not a list of tasks to select from.
- During implementation, use the applicable checks of `references/workflow.md` and the usual project
  permissions. Discuss real blockers. Do not mark an unresolved item as done.
- If you need a record of progress and owner decisions, keep it in a separate note or
  task report, not in the source file.
- A discussion, a proposed alternative or a backlog entry does not complete an item.
  Verify the result of each item against the owner's instruction or explicit resolution.

## Skill improvement handoff

- Remarks about agent behaviour or instructions are input for `skill-tuner` (`core:agents` leaf `skill-tuner.md`). Code,
  architecture and project remarks are not. Do not change a skill as a replacement for a
  code fix.
- First resolve and verify every item in the project. Then pass the behaviour and
  instruction remarks to `skill-tuner`. Do not assume a programming language.
  `skill-tuner` finds the target and the scope. Do not make a project-specific detail into
  a global rule.
- Apply only the changes that `skill-tuner` and the user's instructions permit.
- If `skill-tuner` fails, the close of the file does not wait for it.

## Completion

- When **every** item is done and the applicable verification passes, close the file: move
  it to `.agents/plans/completed/` with `git mv`. Move it unchanged: keep the exact filename and extension, and do
  not edit or generate it again.
- If the destination already exists, stop and ask. Do not overwrite or rename.
- Update the references to its old path outside the file. Report the completed items and
  the final path.
- An incomplete or blocked file stays in `.agents/plans/`. The usual plan lifecycle cannot
  abandon or supersede it.
