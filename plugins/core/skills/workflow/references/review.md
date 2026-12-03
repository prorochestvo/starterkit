# Review

A `review` is the three steps below, in this order:

1. **Parallel reviewers** — start three `pipeline:reviewer` agents in one message: one for correctness and tests, one for security and operations, and one for architecture and performance.
2. **Standards audit** — the `core:code-standards-auditor` agent checks the change against the `R#` rules.
3. **External reviewers** — the `code-review-external` role (through `ai-codex` when its lane is `codex`), only when the conditions at the end of this file hold.

If a role resolves to `none`, skip the step. Say in the report that the step did not run and why.

- Commit before each reviewer: before the parallel reviewers and before the standards audit. Each reviewer has write tools and can check out other revisions, which can remove uncommitted work.
- Where this reference and `pipeline:working-agreement` differ, this reference wins on
  exactly two clauses; everything else in the working agreement stands:
  - **Commit cadence.** The working agreement's "Commit" step and "Branching" section ask
    for one commit per plan. Here, a commit lands before every reviewer; the intermediate
    commits are fine and are squashed into the plan's single commit at completion.
  - **Standards-audit routing.** The working agreement's "Severity" section and
    "Author-standards pass" apply the audit's grooming in-cycle at every severity. Here,
    audit findings P0–P2 are fixed in the same pass, and P3 and "Worth a look" go to
    `.agents/plans/backlog/` (next bullet).
- Run the standards audit only after the blockers of the parallel reviewers are fixed and checked again, and their other findings are filed. Fix its P0–P2 findings in the same pass. File P3 and "Worth a look" in `.agents/plans/backlog/`: this overrides the tracker routing of the auditor. The audit is also the separate gate for the `R#` rules. You can run it on demand outside a review.
- Fix an uncontested P0 (a confirmed leaked secret, a failed gate) in the same pass without a question to the owner, then check again. The tie-break decides only contested blockers.
- When the blocking status of a finding is disputable, state your own position. Then read the weekly usage of both subscriptions: Codex with `codex-limits.py`, Claude in the weekly usage that your Claude Code status line or `/usage` shows. If both are below 80%, ask two tie-break advisors: the first `high` advisor on the `claude` lane and the first `high` advisor on the `codex` lane. Give them only the assembled material, never a shell in the repository.
- If both advisors say "blocking", fix the finding and check again. If both say "not blocking", file it in the backlog. If they disagree, if a usage is 80% or more, or if a lane is not available, give the question to the owner with each position. Do not use an OpenRouter model for the tie-break.
- Each non-blocking finding that the rules above do not fix in the same pass becomes a `.agents/plans/backlog/` entry with its severity. Such a finding comes from the parallel reviewers, standards-audit P3, an external reviewer, or a tie-break that says "not blocking". Do not stop the cycle for such a finding, and do not drop it.
- Make an external call only if one of these conditions holds:
  - the owner asks for a `review` by name (all three steps above, with every rule of this file);
  - the owner asks for a `second-opinion` (the `second-opinion` role only);
  - a blocker is contested (the tie-break above);
  - `pipeline:working-agreement` requires the `plan-review-external` or `blocking-decision` role.
- In a requested `review`, a blocker from the `code-review-external` reviewer is already from another model family. If it is uncontested, fix it. If it is contested, give it to the owner with each position. Do not run a second external round. A blocker of the parallel reviewers that is contested inside a requested `review` is decided in the same external pass, not by a separate tie-break.
