# The backlog — `.agents/plans/backlog/`

When a side-question, an idea or a deferred concern comes up during a task, write it to one
file immediately, then continue the task. Thus the thought does not stop the work and is
not lost. The backlog is a tracker, not an archive. Its top level holds only the open
questions. Closed entries (dropped, or done without a plan) are in `backlog/history/`, and
an accepted entry is a plan.

To answer "what is in the backlog", run `backlog-triage.sh --list`. It prints one line for
each open entry, with name and title. Open an entry only to work on it or triage it. Read
`history/` only on request.

## The gate, before an entry is written

Do not put a critical finding into the backlog. A critical finding is a security exposure,
a data-loss risk, broken production or stage, or a failing gate that the current work
depends on. Fix it in the current work immediately.

Write an entry only if the gate says that it is necessary. Write the draft to a temporary
file and run the gate in the background, so that the task continues:

```sh
backlog-triage.sh --gate -f <draft file>
```

The seats of the `backlog-gate` role vote in parallel: is the entry necessary, and does an
open entry already cover it? If the voters disagree or a vote is missing, the
`backlog-gate-decider` role sees the votes and decides. `starterkit-role` gives the model
of each role. The output has `create`, `duplicate_of`, `reason`, `decided_by`, `votes` and
`skipped`. `votes` has one key for each voter alias, plus the decider's alias. `skipped`
lists each seat with no available model, with the reason.

- `create: true`: name the entry (below) and write it.
- `create: false`: do not write it. In the end-of-task report, give the reason and the open
  entry that it duplicates, if any.
- `decided_by: none`: no model answered, or no gate model is available. Write the entry.
  An outage must not lose a question.

## Capture

Put one question in one file. The name has the date raised, a **provisional priority**,
and the next free index in the directory, `history/` included:

```
.agents/plans/backlog/YYMMDD.P.NNNN.slug.md          e.g. 260920.H.0012.usage-cache-is-shared.md
```

`P` is `H`, `M`, or `L`:

- `H`: a correctness, security or data-loss concern that is not critical (see the gate);
- `M`: a real defect or gap that is not urgent;
- `L`: cleanup, consistency, or an optional improvement.

If an entry records a defect, add a `- kind: bug` line below its `decision:` line. A defect
is something that behaves incorrectly now (a failing test, wrong output, a crash, a broken
gate), not a missing feature or a cleanup. Set its priority by impact, as for other
entries.

`NNNN` is the highest index present plus one. An index is not used again: the gap that an
accepted (deleted) entry leaves stays empty. The count includes this shape and the older
`YYMMDD.NNNN` shape, so an existing backlog keeps its sequence.

**Origin plan prefix.** If an entry came out of a plan, put the plan's id before its name.
Such an entry was raised during work on that plan, or is a review finding deferred from
that plan's cycle:

```
<plan id>-YYMMDD.P.NNNN.slug.md     e.g. 261012.0010-261012.H.0017.cache-is-shared.md
                                     legacy active plan: 007-261012.L.0017.q.md
```

An entry with no origin plan has no prefix.

Get the name from the script, not by hand. Run it from the repository root. It selects the
backlog directory; `-d` overrides it. `-P` takes the origin plan's id or filename:

```sh
backlog-triage.sh --name -t '<title>' -p H|M|L [-P <plan id or plan file>]
```

**You set the priority at capture; a model does not.** The gate decides only whether the
entry is written. Judge the priority yourself and continue. It is checked before the entry
becomes work.

File form:

```markdown
# <short imperative title>

- raised: <YYYY-MM-DD> — <one-line context: during what work>
- decision: open

<The question: what needs discussing, evaluating, or deciding, with
whatever context a cold reader needs to judge it.>
```

## Review findings

A review finding that does not block the implementation also goes to the backlog, at any
review phase. Thus the cycle does not stop for it and no finding is lost. Put its severity
on the `raised:` line. The severity gives the priority in the filename: P0/P1 → `H`,
P2 → `M`, P3 → `L`.

## Triage

Triage the backlog when the owner asks ("разберём беклог", "triage the backlog") or when
you select work with no instruction. Write an explicit decision on the `decision:` line of
each file that you review: `accepted` or `dropped — <one-line reason> (<date>)`. Do not
resolve an entry silently. Do not ask one question for each item: put all items in one
batch. Grooming (below) is a different pass.

When you select work with no instruction, open owner feedback comes first. Open
`kind: bug` entries come next, `H` before `M` before `L`. The other entries follow in the
same order. An entry blocked on another person goes last.

## Grooming

"Груминг беклога" ("groom the backlog") finds open entries that are stale or no longer
valid, and closes them, so that nobody uses time on them later. An entry is a by-product of
other work. Do not trust it: keep it only while it names a concrete, current failure, risk
or owner request. **Decide each entry yourself. Do not ask the owner. Do not accept an
entry. Report at the end.** An entry that should become work stays open, and the report
names it.

**Order.** A groomed entry has a `- groomed: YYYY-MM-DD HH:MMZ` line (UTC, to the minute)
below its `raised:` line. `backlog-triage.sh --stale [N]` lists the open entries; the entry
groomed longest ago is first. An entry never groomed counts from the date in its name.
"Груминг <project>" takes all open entries in that order, and "груминг N файлам"
("groom N entries") takes the first N.

**Usage.** Before the pass and before each entry, check the weekly usage of each vendor
that the gate calls. At 70% or more for a vendor, do not start, or stop as for an outage.
Exception: if the owner explicitly permitted grooming above 70% and named the ceiling, stop
at that ceiling.

1. Work on a new branch `chore/backlog-grooming`, in its own worktree (the `workflow`
   preflight rule). Start it from the tip of the base branch: the first branch of the
   `integration` list of `starterkit-role --branches` that exists. If none exists, the base
   branch is the default branch. Use the entry list that `--stale [N]` gives when the pass
   starts. Before step 7, merge the base branch into the branch.
2. Run the pass in the background: one agent, one entry at a time. Run each gate as its own
   foreground command with a 600-second timeout. Apply its answer before the next entry.
3. For each entry:
   - Settled: the code, a merged commit, or a later plan or decision resolved it. Check
     this against the code and `git log`, then close the entry as `done` or `dropped`.
   - Outdated: it cites files, code, plans or facts that have changed. If the concern still
     applies, rewrite the entry to the current state: keep the name, `raised:` and
     `decision: open`, and add a dated note that says what you rewrote. If not, drop it.
   - Otherwise, gate it:

     ```sh
     backlog-triage.sh --gate -f .agents/plans/backlog/<entry>.md
     ```

     `create: false`: drop it with the gate's reason. `create: true`: keep it only if it
     names a concrete, current failure, risk or owner request. If not, drop it as a
     by-product with no current need. With a `duplicate_of`: drop it and name that entry,
     only if that is a different entry open at the top level. Move a useful detail into the
     open entry as a dated note.

   If you are not sure, drop the entry: a drop with a reason stays in `history/` and can be
   reopened. Set the `groomed:` line on each entry that the pass keeps or rewrites.
4. A weak gate keeps the entry open with no new `groomed:` line, so that it comes first in
   the next pass. Name it in the report. A gate is weak if a voter's value in `votes` is
   null, or if the decider's value is null after a split (the voters disagreed or a vote is
   missing). It is also weak if a vote's `reason` starts with `self-duplicate vote ignored`,
   or if `duplicate_of` names an entry that is not open at the top level. A seat in
   `skipped` is not by itself a weak gate. If two weak gates in sequence come from a
   reviewer outage (usage limits, a failing call), stop, commit, and finish with step 7.
   Name the entry where the pass stopped.
5. **Do not gate an entry from `history/` again.** The reviewers read the repository, find
   the recorded decision and its commit, and repeat it. Reopen a closed entry only on new
   evidence or on the owner's instruction.
6. Commit after each 10–20 entries. Stage only `.agents/plans/backlog`. Commit messages
   obey the `cli-git` commits rule.
7. At the end, squash-merge the branch into the base branch under the project's branch
   rules. Push, then delete the branch and the worktree. Report the kept / rewritten /
   done / dropped counts, one line for each closed or rewritten entry with its reason, the
   weak gates, and the usage at the end.

## Assessment, before an entry becomes work

**A model assesses an entry before it is accepted**, not at capture. At this time the
answer changes something, and the file has the context that an independent judgement
needs:

```sh
backlog-triage.sh --assess -f .agents/plans/backlog/<entry>.md
```

The `backlog-assess` role (default tier `low`) answers first. The
`backlog-assess-escalation` role (default tier `medium`) also runs if the first reports
`H`, does not answer or has no model, or if `--escalate` is given. The output has `worth`,
`priority`, `reason`, `rename_to` (when the priority changed), `assessed_by` and `skipped`.
Apply it:

- `worth: false`: **drop the entry with the returned reason** (see the endings); do not
  delete it. A rejected entry does not become work, so its priority has no more effect.
- `worth: true`: use the returned priority. The entry is accepted and deleted in the commit
  that creates the plan, so `rename_to` needs no `git mv`. The plan header cites the entry
  by its name at acceptance and records the returned priority. Rename only an entry that
  stays open; keep the index and the origin prefix.
- `assessed_by: none`: no model answered, or none is available. **Continue** at the
  existing priority and say so. An outage must not block a question without limit.

The `backlog-assess` role answers first because "is this real, and how urgent" is a
classification with an answer that can be checked. A disagreement on urgency resolves **upward**: to
under-rate a real defect costs more than to examine an `M` that is an `L`.

*To reverse this:* remove the `--assess` call and accept entries at the priority set at
capture. To remove the gate, skip `--gate` and write each draft.

## The two endings

Each decision has its own ending:

- **accepted**: the entry **leaves `.agents/plans/backlog/` when the work starts**, not
  when it ends. Move its content into the plan that now owns it (`plan-name.sh` gives the
  name, see [plans.md](plans.md)). The plan records
  `backlog: <entry filename without .md> (raised <date>)` below its header, and
  `origin plan: <id>` if the entry had a plan-id prefix. Delete the backlog file in the
  commit that adds the plan. The entry then follows the usual plan lifecycle and ends in
  `.agents/plans/completed/`. An accepted entry is not tracked in two places.
- **dropped**: `decision: dropped — <reason> (<date>)`. The file keeps its name and moves
  with `git mv` to `.agents/plans/backlog/history/`, out of the open list. A drop with a
  reason can be disputed later; a deletion cannot.
- **done**: work outside a plan settled the question. Write
  `decision: done — <commit, PR, or plan that settled it> (<date>)`, then do the same
  `git mv` to `history/`.

To reopen a closed entry, `git mv` it back and set `decision: open`.

A deleted entry can be recovered from the git history through the plan's `backlog:` line.
