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
- Do not apply backlog `--gate` or `--assess`, the plan name scripts, or the procedures to
  abandon or supersede a plan to an owner feedback file.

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
- If more than one owner feedback file is open, all are mandatory. Ask the owner to
  resolve conflicting instructions or the execution order; do not drop a file.

## Execution and progress

- Read the full file and account for every item, including questions and conditional
  requests. The file is one task, not a list of tasks to select from.
- During implementation, use the applicable `workflow` checks and the usual project
  permissions. Discuss real blockers. Do not mark an unresolved item as done.
- If you need a record of progress and owner decisions, keep it in a separate note or
  task report, not in the source file.
- A discussion, a proposed alternative or a backlog entry does not complete an item.
  Verify the result of each item against the owner's instruction or explicit resolution.

## Skill improvement handoff

- Each owner feedback file is also an explicit batch of owner feedback about code,
  architecture, agent behavior, instructions or skills. This handoff needs no `~WTF`,
  `~OK`, area tag or special header.
- **First resolve and verify every item in the project. Then** process all items through
  the `skill-tuner` procedure, before you close the file. Do not change a skill as a
  replacement for a code fix.
- Each different remark is input for triage, not an automatic rule. Do not assume a
  programming language: a file can be about Go, PHP, Scala, Dart, several languages, or no
  code. `skill-tuner` finds the correct target: an existing language or stack skill or
  contract, a shared engineering skill, an agent workflow, a project instruction, or a
  one-off correction (`none`/`external`). Prefer the narrowest scope that applies. Do not
  make a project-specific detail into a global rule.
- Apply only the changes that `skill-tuner` and the user's instructions permit. Obey its
  review chain, draft-only targets, approval requirements and log rules. The mandatory
  completion of the file does not override those restrictions, and does not make each
  remark produce a skill edit.
- Track the tuning result of each remark outside the immutable file. A `none`, `external`,
  `rejected`, `drafted` or `queued` outcome counts as processed only when it is recorded
  as `skill-tuner` requires. It does not permit you to skip the item itself. If the tuner
  cannot complete its procedure, keep the file open unless the owner explicitly resolves
  the blocker.

## Completion

- Move the original file to `.agents/plans/completed/` with `git mv` only after **every**
  item is resolved, the applicable verification passes, and every remark is processed
  through `skill-tuner`. Move it unchanged: keep the exact filename and extension, and do
  not edit or generate it again.
- If the destination already exists, stop and ask. Do not overwrite or rename.
- Update the references to its old path outside the file. Report the completed items and
  the final path.
- An incomplete or blocked file stays in `.agents/plans/`. The usual plan lifecycle cannot
  abandon or supersede it.
