Leaf of `core:agents`: steps 4 and 5 of the skill-tuner procedure (`skill-tuner.md`). Read it at step 4.

# Skill tuner: draft and review

4. **Draft the smallest edit** that would have prevented the remark: one rule, example, or
   step — in the skill's own style, following the `core:agents` leaf `writing-instructions.md`. The
   orchestrator states the change it wants (target file, what to sharpen or add, the
   constraints to keep); the drafter returns only the replacement text for the requested block,
   nothing else — one `codex exec` call per block when there are several. Before calling
   the drafter, choose an old block that occurs exactly once in the target file, widening the
   block as needed until it does; ask for replacement text for that whole block. Run:
   `codex exec --ephemeral --skip-git-repo-check --ignore-user-config -s read-only
   -m <drafting model> -o <out> "<prompt>" </dev/null`, with the target file, the old
   block, and the `writing-instructions.md` rules in the prompt; order the drafter to return the
   block byte-identical except for the named lines, with no re-wrapping, re-tagging, or
   reformatting. Codex `-o` drops the final newline of every output; restore it before
   splicing as a transport fix, not an edit of the drafter's text. Splice that text into a
   copy of the file byte for byte — no re-wrapping, no normalisation — and keep the final
   newline. Build the diff yourself with `git diff --no-index <current file>
   <spliced file>` — the drafter writes broken hunk headers, so it never writes the diff. Check
   the diff changes only what was asked; if not, re-ask the drafter once with the gap named —
   never edit its text yourself; still off → no edit, show the intended change in chat,
   status `drafted`. Codex down → `openrouter-cli -t luna "$(cat <prompt-file>)"`; both
   down → no edit, status `queued`. Nothing is written to the skill yet.
5. **Verify, then review the diff** — still unapplied:
   - confined to the target skill's instruction files;
   - no secrets, hosts, or IPs;
   - no contradiction with the global `AGENTS.md` or other rules in the skill;
   - small (a few lines; a larger rewrite is drafted, not applied).

   Then the **review chain**, one reviewer after another, each in a fresh context and, in
   the first round, blind to the others' verdicts. Write the material to a file with the Write tool and pass
   it on stdin, never as an argument: the cleaned remark (English), the triage, the diff,
   the full target skill, the `writing-instructions.md` rules, and the skill permissions
   of the global `AGENTS.md`, with the instruction that there is no gate and the
   answer is one verdict line (`approve`/`revise`/`reject`) plus replacement text for
   each finding.
   Run each seat with the command of its lane; tell the first one to search the
   skills for overlapping rules:
   - `claude`: `claude -p --model <model> --effort medium --setting-sources "" --tools
      "Read,Grep,Glob" --add-dir "${CLAUDE_SKILL_DIR}/.." < <file>`;
   - `codex`: `codex exec --ephemeral --skip-git-repo-check --ignore-user-config -s
      read-only -m <model> -c model_reasoning_effort="medium" -o <out> - < <file>`.

   A reviewer that cannot be reached stops the chain: no edit, nothing sent, status
   `queued`; at the start of the next run, before the new remark, re-run from step 2 each
   `queued` row in every retained monthly store; the insert of the Remark store (`skill-tuner.md`) writes each row back to
   the store its id names. Verdicts:
   - `approve` — the edit addresses the remark, is the smallest that would, and contradicts
     nothing in the skill, other skills, or the global `AGENTS.md`; pass to the next
     reviewer. Wording preferences that are not defects go on `note:` lines: they never
     block, are never applied, and appear in the report;
   - `revise` — only for a defect: the edit does not address the remark, is not the
     smallest that would, or contradicts a rule the reviewer quotes; with replacement text
     for each defect;
   - `reject` — the remark is a one-off (`none`), the target is wrong, or the edit would
     overfit; stop, nothing to undo, status `rejected`.

   After a `revise`, the drafter applies the replacement text as in step 4. Only the reviewer
   that asked re-checks the new diff (its defects fixed, nothing else changed); then the
   chain continues with the next reviewer. An earlier reviewer sees the edit again only
   when the redraft changed lines it approved. From the second round on, every reviewer
   also gets the earlier findings; a `revise` that undoes what another reviewer required is
   a conflict: do not apply, show both positions in chat, status `drafted`.

   At most 2 redraft rounds per remark; step 4's one re-ask of the drafter for a missed change
   does not count. A `revise` after round 2 → do not apply: show the diff and every
   reviewer's position in chat, status `drafted`.

   All three `approve` → write the spliced file that the chain reviewed over the target and
   go to step 6.
   Draft-only targets (`skill-tuner.md`, Authority) and larger rewrites are shown in chat instead, status `drafted`; skip
   step 6.
