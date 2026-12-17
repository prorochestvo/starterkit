Leaf of `core:dev-flow` (was skill `core:status-brief`). Covers: Build an HTML status brief of a project - environments, InProgress, InBlock, TODO, Done, Backlog - from a brief.json with the bundled build_brief.py, and open it in the browser. Use when the operator asks for the brief ("бриф", "html бриф", "обнови бриф", "что у нас происходит", "план на неделю", "где я нужен", "status brief"), or after a state change worth showing.

# Status brief

The brief is one HTML page, built by `${CLAUDE_SKILL_DIR}/scripts/build_brief.py` from a data file `brief.json`.
Never hand-edit the generated page: change `brief.json` and rebuild, so the layout and the
list rules hold on every build.

## Build

1. Keep the project's data directory in the session scratchpad: `brief.json` and the
   environment cards file that `envs_html` names. The script reads its style from
   `${CLAUDE_SKILL_DIR}/assets/style.html`.
2. Update `brief.json` from the current state; facts only, no narration of who said what.
   Write all texts, the column titles included, in the reader's language.
3. Before the build, check every InProgress, InBlock and TODO row against live state.
   Hand-written rows can go stale after context compaction.
   Use `gh` to verify each related PR’s state and checks.
   Read the plan file for its recorded status.
   Verify plan completion against the code as specified in `references/plans.md`.
   Verify the relevant tags and environments.
   Fix or drop each stale row in `brief.json`.
4. `python3 ${CLAUDE_SKILL_DIR}/scripts/build_brief.py <data dir> <out.html>` (on Windows: `py -3`).
5. `python3 -m webbrowser file://<out.html>`. Publish the file as an artifact only when the operator asks;
   then publish it to the project's brief artifact (same URL every time).

## Layout (fixed order, no captions under section titles)

Header (project, `yy.mm.dd HH:MM` in the local time zone of the machine that runs the script,
with its GMT offset, for example `GMT+5`, heading, a 2-3 line lede), environment cards, then
InProgress, InBlock, TODO, Done, Backlog. Every list is one table with the same five columns
(titles from `columns`):

| date | id | prio | description | days |
|---|---|---|---|---|
| `yy.mm.dd` | item id: `API #248`, `plan 0154`, `UI 0021` | H, M, L | **title**, details on the next line | days, `0.5d` = 12 hours |

- date: when the item entered its state; TODO: the planned start; Done: the merge; Backlog:
  the entry date.
- description: bold title, details on the next line, then a last line with the stage label
  (PLANNING, CODING, REVIEWING, DEPLOYING, DEPS; for InBlock INPUT, REVIEW, DEPS), the
  responsible (what `who` says, for example the operator's handle or `agent`, never "you") and, for Done, the branch
  `head → base`.
- days: the estimate for open items; for Done the time spent, PR opened to merged.
- Order: InProgress, InBlock and Backlog most critical first (H, M, L), then by date; TODO by
  start date; Done newest first.
- Every step that needs the operator is an InBlock row with the operator's handle; there is no
  separate "where you are needed" section and no week plan: the week's work is TODO.
- Done: merged PRs of the last 24 hours; when fewer than 10, the last 10. Filled by the
  script from `gh pr list`. When `gh` fails twice for a repository, the Done table shows a
  note that names it.
- Backlog: your curated top 10 of what to pick next (`backlog_top`, each with a one-line
  reason) plus every entry added in the last 24 hours, marked `NEW`. Entries are read from
  `origin/<backlog_branch>`; a curated entry no longer in the backlog drops out by itself.
- Write each cell as a fact.

## brief.json

`${CLAUDE_SKILL_DIR}/assets/brief.example.json` is a full example; `${CLAUDE_SKILL_DIR}/assets/envs.example.html` is an example of
the environment cards (one card for each environment, one row for each repository).

- `title`, `project`, `heading`, `lede`: header texts; `lede` may hold HTML.
- `repos`: label to the repository path, absolute or with `~`; `github_org` with the
  repository directory name gives the GitHub repository.
- `backlog_branch`: the branch with `.agents/plans/backlog/`. Without it, the script takes
  the first integration branch, else the default branch, from
  `starterkit-role --branches` (`bin/` of this plugin).
- `columns`: the five column titles in the reader's language; without it, short English ones.
- `envs_html`: the environment cards file in the data directory.
- `inprogress[]`, `inblock[]`, `todo[]`: each item has `date` (`yy.mm.dd`), `id`, `prio`,
  `label`, `who`, `title`, `details`, `days`; `title` and `details` may hold HTML.
- `backlog_top[]`: `repo` (a `repos` label), `ref` (the entry number), `text`, `why`,
  optional `days`.
