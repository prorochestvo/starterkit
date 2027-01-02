#!/usr/bin/env bash
# plan-check.sh — checks the state fields and task boxes of the active plans.
#
#   plan-check.sh [-d PLANS_DIR]      run from the repo root; default .agents/plans
#
# Checks each active plan (PLANS_DIR/*.md; owner-feedback-*, review-* and README.md are
# skipped). Findings, one per line "file: text", exit 1:
#   a missing, repeated or invalid field: state, prio, days, waits; blocked-owner without
#   waits; a **Status:** line next to the fields; a "###" heading in "## Tasks" without a
#   valid box; no task boxes.
# A plan with no open box gets a reminder to complete it; it does not fail the run.
# A plan with none of the fields and no boxes is an old-format plan: one line
# "file: old format, not checked", and it does not fail the run.
# Exit 0 when clean, 1 with findings, 2 for a usage error.
set -uo pipefail

DIR=""
while [ $# -gt 0 ]; do
  case "$1" in
    -d|--dir)
      [ $# -ge 2 ] || { printf 'missing value for %s\n' "$1" >&2; exit 2; }
      DIR="$2"; shift 2 ;;
    -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
    *) printf 'unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done
DIR="${DIR:-.agents/plans}"
[ -d "$DIR" ] || { printf 'plan-check: no such directory: %s\n' "$DIR" >&2; exit 2; }

python3 - "$DIR" <<'PY'
import os, re, sys
root = sys.argv[1]
STATES = ("draft", "agreed", "active", "blocked-owner")
PRIOS = ("high", "medium", "low")
findings = []
for name in sorted(os.listdir(root)):
    path = os.path.join(root, name)
    if (not name.endswith(".md") or not os.path.isfile(path) or name == "README.md"
            or name.startswith(("owner-feedback-", "review-"))):
        continue
    fields, boxes, bad, repeated = {}, [], 0, []
    in_header = in_tasks = seen_h1 = status = fenced = False
    with open(path, encoding="utf-8-sig", errors="replace") as f:
        for line in f:
            line = line.rstrip("\n")
            if line.lstrip().startswith(("```", "~~~")):
                fenced = not fenced
            if fenced:
                continue
            if not seen_h1 and line.startswith("# "):
                seen_h1 = in_header = True
                continue
            if line.startswith("## "):
                in_header = False
                in_tasks = line.strip() == "## Tasks"
            if in_header and line.startswith("**Status:**"):
                status = True
            m = re.match(r"^- (state|waits|prio|days):[ \t]*(.*?)[ \t]*$", line)
            if in_header and m:
                if m.group(1) in fields:
                    repeated.append(m.group(1))
                fields[m.group(1)] = m.group(2)
            if not in_tasks or not line.startswith("### "):
                continue
            m = re.match(r"^### \[([ xX-])\] ", line)
            if m:
                boxes.append(m.group(1) != " ")
            else:
                bad += 1
    if not fields and not boxes:
        print("%s: old format, not checked" % name)
        continue
    out = []
    state = fields.get("state")
    if state is None: out.append("missing field: state")
    elif state not in STATES: out.append("invalid state: %r" % state)
    prio = fields.get("prio")
    if prio is None: out.append("missing field: prio")
    elif prio not in PRIOS: out.append("invalid prio: %r" % prio)
    days = fields.get("days")
    if days is None: out.append("missing field: days")
    elif not re.fullmatch(r"\d+(\.\d+)?", days): out.append("invalid days: %r" % days)
    waits = fields.get("waits")
    if waits is not None and not re.fullmatch(r"[^;]*[^;\s][^;]*;\s*\S.*", waits):
        out.append("invalid waits, expected '<who>; <what>': %r" % waits)
    if state == "blocked-owner" and waits is None:
        out.append("blocked-owner without waits")
    for field in repeated: out.append("repeated field: %s" % field)
    if status: out.append("**Status:** line next to the state fields")
    if bad: out.append("%d task heading(s) without a valid box" % bad)
    if not boxes: out.append("no task boxes in \"## Tasks\"")
    elif all(boxes) and not bad: print("%s: no open box, complete the plan after its review" % name)
    findings += ["%s: %s" % (name, t) for t in out]
for t in findings:
    print(t)
sys.exit(1 if findings else 0)
PY
