---
name: dev-flow
description: Development flow for any repository change - implement, gate, commit, review, push sequence; preflight, verification, review cycle, standards extraction; plans, owner feedback (owner-feedback-YYYYMMDD.md) and the backlog under .agents/plans/; the plan-first pipeline (architect, engineer, reviewer, models, decision log), pipeline:new-plan and pipeline:complete-plan; Git commits, branches, push, protected branches, tags; GitHub gh access, permissions, issues, Projects v2, pull requests; HTML status brief. Use for commit, push, branch, PR, review, plan, backlog, "что в беклоге", "разберём беклог", "triage the backlog", "бриф", "html бриф", "обнови бриф", "что у нас происходит", "план на неделю", "где я нужен", "status brief", naming a plan or backlog file (plan-name.sh, backlog-triage.sh), or picking work with no instruction.
---
Read only the rows that match the task; read every matching row; do not read other files in this folder. `${CLAUDE_SKILL_DIR}` is the directory that holds this `SKILL.md`.

## Work
| Task signal | Read |
|---|---|
| implement, sequence, gate, report, scratch, "make verify" | ${CLAUDE_SKILL_DIR}/references/workflow.md |
| preflight, other repo/host, sweep, worktree, parallel agents | ${CLAUDE_SKILL_DIR}/references/preflight.md |
| verify code changes, tests, lint | ${CLAUDE_SKILL_DIR}/references/verification.md |
| review cycle, reviewers, "review", second-opinion | ${CLAUDE_SKILL_DIR}/references/review.md |
| reusable rule from feedback or review | ${CLAUDE_SKILL_DIR}/references/standards-extraction.md |
| plan-first pipeline, architect, engineer, roles, models, "Working agreement" | ${CLAUDE_SKILL_DIR}/references/pipeline.md |
| create or complete a plan, /new-plan, /complete-plan | ${CLAUDE_SKILL_DIR}/references/plan-commands.md |
## Records
| Task signal | Read |
|---|---|
| plan: name, template, review, agree, abandon, supersede | ${CLAUDE_SKILL_DIR}/references/plans.md |
| owner-feedback file, new task while feedback is open | ${CLAUDE_SKILL_DIR}/references/owner-feedback.md |
| backlog: side-question, deferred finding, triage, list | ${CLAUDE_SKILL_DIR}/references/backlog.md |
## Git and GitHub
| Task signal | Read |
|---|---|
| commit, amend | ${CLAUDE_SKILL_DIR}/references/git-commits.md |
| branch, worktree, squash, rebase, promote | ${CLAUDE_SKILL_DIR}/references/git-branches.md |
| push, force-push, tag, protected branch, PR into it | ${CLAUDE_SKILL_DIR}/references/git-push.md |
| gh login, identity, merge, release, secret, write | ${CLAUDE_SKILL_DIR}/references/github-access.md |
| GitHub issue, Projects v2, pull request | ${CLAUDE_SKILL_DIR}/references/github-delivery.md |
## Reports
| Task signal | Read |
|---|---|
| brief, "бриф", status brief | ${CLAUDE_SKILL_DIR}/references/status-brief.md |

## Always
- Never name a plan or backlog file by hand: use plan-name.sh and backlog-triage.sh --name. A plan carries the state lines and task boxes of plans.md, section "Plan state".
- Commit before every reviewer. Never push to a protected branch without approval (git-push.md).

If the Claude configuration directory has `skills-local/dev-flow/INDEX.md`, read it too.
