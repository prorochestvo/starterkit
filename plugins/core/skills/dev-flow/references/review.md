Leaf of `core:dev-flow` (was skill `core:workflow`). Covers: Running the mandatory review cycle or a requested review

# Review

A `review` is the three steps below, in this order:

1. **Parallel reviewers**: start three `pipeline:reviewer` agents in one message: one for correctness and tests, one for security and operations, and one for architecture and performance. Set the model of each reviewer as `references/pipeline.md` says (the `code-review` role). A `none` for that role does not skip this step.
2. **Standards audit**: the `core:code-standards-auditor` agent checks the change against the `R#` rules. Run it only when the diff has code or instruction files.
3. **External reviewers**: the `code-review-external` role (through the `core:agents` leaf `codex.md` when its lane is `codex`), only when the conditions at the end of this file hold.

If a role resolves to `none`, skip the step. Say in the report that the step did not run and why.

- Commit before each reviewer: before the parallel reviewers and before the standards audit. Each reviewer has write tools and can check out other revisions, which can remove uncommitted work. The intermediate commits are squashed into the plan's single commit at completion.
- Reviewers do not run the linter or the tests. The gate runs them before the review.
- Run the standards audit after the P0 findings of the parallel reviewers are fixed and checked again.
- Route each finding by severity: fix P0 in the same pass, then check again. Put P1 and P2 in `.agents/plans/backlog/` with the severity. Put P3 and "Worth a look" in the end-of-task report only. Do not stop the cycle for a finding that is not P0.
- Contested finding (its validity or severity is disputed): decide it yourself. Fix it, put it in the backlog, or drop it with a reason. If the decision is not clear-cut, ask the owner. Record each such decision in the plan's `## Decision log`.
- Make an external call only if one of these conditions holds:
  - the owner asks for a `review` by name (all three steps above, with every rule of this file);
  - the owner asks for a `second-opinion` (the `second-opinion` role only);
  - `references/pipeline.md` requires the `plan-review-external` role.
- In a requested `review`, a blocker from the `code-review-external` reviewer is already from another model family. Decide it as a contested finding. Do not run a second external round.
