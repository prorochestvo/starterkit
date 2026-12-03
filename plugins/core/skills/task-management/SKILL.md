---
name: task-management
description: The single source of the rules for project plans, owner feedback, and the project backlog under .agents/plans/ across every project. Load when discovering or executing an owner-feedback-YYYYMMDD.md file (earlier: review-YYYYMMDD.*); starting any new task while owner feedback is open; capturing a side-question, idea, or deferred concern that surfaced mid-task; deferring a review finding out of a cycle; naming a plan or backlog file (plan-name.sh, backlog-triage.sh --name); creating, reviewing, agreeing, completing, abandoning, or superseding a plan; turning an accepted backlog entry into a plan; listing the backlog ("что в беклоге", backlog-triage.sh --list); triaging the backlog ("разберём беклог", "triage the backlog", picking work with no instruction); or grooming it ("груминг беклога", "groom the backlog"). pipeline:working-agreement, pipeline:new-plan, and pipeline:complete-plan defer to this skill.
---

# Task management

This skill is the one source of the rules for three task records under `.agents/plans/`:
plans, owner feedback and the backlog. `pipeline:working-agreement`, `pipeline:new-plan`
and `pipeline:complete-plan` of the `pipeline` plugin refer to it and do not repeat the
rules.

- [references/plans.md](references/plans.md): the `.agents/plans/` tree, plan names and
  the fixed plan id, the plan template, review and agreement before implementation,
  completion, abandonment, and the legacy filename shapes. Load it when you create, agree,
  complete, abandon, cite or name a plan.
- [references/owner-feedback.md](references/owner-feedback.md): immutable
  `owner-feedback-YYYYMMDD.md` files that the owner writes (earlier `review-YYYYMMDD.*`),
  completion of all items, the new-task gate, progress records, and the archive step. Load
  it before you select or start new work, and when owner feedback is present.
- [references/backlog.md](references/backlog.md): the list of open entries; the gate that
  decides if an entry is written; capture of side-questions, ideas, deferred concerns and
  deferred review findings; priorities; the filename and its origin-plan prefix; triage
  and grooming; the assessment before an entry becomes work; the accepted and dropped
  endings. Load it when something that is not the task comes up during a task, when a
  review finding is deferred, or when the backlog is triaged or groomed.

This skill manages task records and their lifecycle. The `workflow` skill controls
engineering execution, which includes preflight, review and verification.
`pipeline:working-agreement` defines the pipeline: who plans, who implements and who
reviews.

Do not make a plan or backlog filename by hand. The owner supplies the filename of an
owner feedback file; do not rename it. The scripts in `${CLAUDE_SKILL_DIR}/scripts/` make
the names: `plan-name.sh` for plans, `backlog-triage.sh --name` for backlog entries. The
`core` plugin's `bin/` directory puts them on `PATH` under their own names.
