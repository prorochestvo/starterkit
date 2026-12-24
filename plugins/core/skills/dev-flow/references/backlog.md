Leaf of `core:dev-flow`. Covers: the list of open entries; capture of side-questions, ideas, deferred concerns and deferred review findings; priorities; the filename and its origin-plan prefix; triage; the accepted and dropped endings. Load it when something that is not the task comes up during a task, when a review finding is deferred, or when the backlog is triaged.

# The backlog — `.agents/plans/backlog/`

When a side-question, an idea or a deferred concern comes up during a task, write it to one
file immediately, then continue the task. Thus the thought does not stop the work and is
not lost. The backlog is a tracker, not an archive. Its top level holds only the open
questions. Closed entries (dropped, or done without a plan) are in `backlog/history/`, and
an accepted entry is a plan.

To answer "what is in the backlog", run `backlog-triage.sh --list`. It prints one line for
each open entry, with name and title. Open an entry only to work on it or triage it. Read
`history/` only on request.

## Before an entry is written

Do not put a critical finding into the backlog. A critical finding is a security exposure,
a data-loss risk, broken production or stage, or a failing gate that the current work
depends on. Fix it in the current work immediately.

Record in the backlog only a bug fix, a potential vulnerability, or work deferred from a
plan. Do not record an idea that is over-engineering: a simpler mechanism or a smaller
scope gives the same result.

Run `backlog-triage.sh --list` first. If an open entry covers the question, add a dated
note to it. If not, write a new entry.

## Capture

Put one question in one file. The name has the date raised, a **provisional priority**,
and the next free index in the directory, `history/` included:

```
.agents/plans/backlog/YYMMDD.P.NNNN.slug.md          e.g. 260920.H.0012.usage-cache-is-shared.md
```

`P` is `H`, `M`, or `L`:

- `H`: a correctness, security or data-loss concern that is not critical (see above);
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

You set the priority at capture. Judge it yourself and continue.

File form:

```markdown
# <short imperative title>

- raised: <YYYY-MM-DD> — <one-line context: during what work>
- decision: open

<The question: what needs discussing, evaluating, or deciding, with
whatever context a cold reader needs to judge it.>
```

## Review findings

Severity routing: `references/review.md`. A P1 or P2 finding goes to the backlog.
Put its severity on the `raised:` line. The severity gives the priority in the filename:
P1 → `H`, P2 → `M`.

## Triage

Triage the backlog when the owner asks ("разберём беклог", "triage the backlog") or when
you select work with no instruction. Write an explicit decision on the `decision:` line of
each file that you review: `accepted` or `dropped — <one-line reason> (<date>)`. Do not
resolve an entry silently. Do not ask one question for each item: put all items in one
batch. Commit entry changes to the integration branch, with no separate worktree.

When you select work with no instruction, open owner feedback comes first. Open
`kind: bug` entries come next, `H` before `M` before `L`. The other entries follow in the
same order. An entry blocked on another person goes last.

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
