Leaf of `core:dev-flow` (was skill `core:workflow`). Covers: Running the mandatory review cycle or a requested review

# Review

A `review` is the two steps below, in this order:

1. **Code reviewers**: in one message, start one `pipeline:reviewer` agent with no focus and one `code-review-external` reviewer (through the `core:agents` leaf `codex.md` when its lane is `codex`). Give both the same brief: the diff, the changed files and the trigger rule of this file. Set the model of the `pipeline:reviewer` agent as `references/pipeline.md` says (the `code-review` role). A `none` for that role does not skip the agent. If `code-review-external` resolves to `none`, run the `pipeline:reviewer` agent alone.
2. **Standards audit**: the `core:code-standards-auditor` agent checks the change against the `R#` rules. Run it only when the diff has code or instruction files.

If an external role resolves to `none`, skip that reviewer. Say in the report that it did not run and why.

- Commit before each reviewer: before the code reviewers and before the standards audit. Each reviewer has write tools and can check out other revisions, which can remove uncommitted work. The intermediate commits are squashed into the plan's single commit at completion.
- Reviewers do not run the linter or the tests. The gate runs them before the review.
- Run the standards audit after the P0 findings of the code reviewers are fixed and checked again.
- Each finding of the code reviewers must name its trigger: a realistic input, call or state in this project that causes the failure. Rate a finding without a trigger as P3, report it, and do not fix it. A rule violation needs no trigger: a breach of a standing rule of the project `AGENTS.md`, or a finding of the standards audit.
- Route each finding by severity: fix P0 in the same pass, then check again. Put P1 and P2 in `.agents/plans/backlog/` with the severity. Put P3 and "Worth a look" in the end-of-task report only. Do not stop the cycle for a finding that is not P0.
- Contested finding (its validity or severity is disputed): decide it yourself. Fix it, put it in the backlog, or drop it with a reason. If the decision is not clear-cut, ask the owner. Record each such decision in the plan's `## Decision log`.
- Outside step 1, make an external call only if one of these conditions holds:
  - the owner asks for a `second-opinion` (the `second-opinion` role only);
  - `references/pipeline.md` requires the `plan-review-external` role.
- A blocker from the `code-review-external` reviewer is already from another model family. Decide it as a contested finding. Do not run a second external round.
