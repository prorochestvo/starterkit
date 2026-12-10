#!/usr/bin/env bash
# backlog-triage.sh - names, lists and orders backlog entries.
#
#   --name   -t TITLE -p H|M|L [-P PLAN] [-d DIR]   immediate, no model call
#            PLAN: the origin plan of the entry - its id (YYMMDD.NNNN, legacy NNN)
#            or its filename; the name then starts with '<id>-'
#   --list   [-d DIR]                       open entries, one line each (name and title)
#   --stale  [N] [-d DIR]                   open entries, groomed longest ago first (N: first N)
set -uo pipefail

MODE=""; TITLE=""; PRIORITY=""; DIR=""; PLAN=""; COUNT=0
while [ $# -gt 0 ]; do
  case "$1" in
    -t|--title|-p|--priority|-d|--dir|-P|--plan)
      [ $# -ge 2 ] || { printf 'missing value for %s\n' "$1" >&2; exit 2; } ;;
  esac
  case "$1" in
    --name|--list)   MODE="${1#--}"; shift ;;
    --stale)         MODE=stale; shift
                     case "${1:-}" in ""|*[!0-9]*) ;; *) COUNT="$1"; shift ;; esac ;;
    -t|--title)      TITLE="${2:-}"; shift 2 ;;
    -p|--priority)   PRIORITY="$(printf '%s' "${2:-}" | tr '[:lower:]' '[:upper:]' | cut -c1)"; shift 2 ;;
    -d|--dir)        DIR="${2:-}"; shift 2 ;;
    -P|--plan)       PLAN="${2:-}"; shift 2 ;;
    -h|--help)       sed -n '2,8p' "$0"; exit 0 ;;
    *) printf 'unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

# ---------------------------------------------------------------- --name
if [ "$MODE" = name ]; then
  [ -n "$TITLE" ] || { echo 'backlog-triage --name: -t TITLE is required' >&2; exit 2; }
  case "$PRIORITY" in H|M|L) ;; *) echo 'backlog-triage --name: -p must be H, M or L' >&2; exit 2 ;; esac
  # A repository not migrated to .agents/ keeps its root plans/ tree until onboard
  # moves it. With both trees, two backlogs would have independent numbers.
  if [ -d plans ] && [ -d .agents/plans ]; then
    echo 'backlog-triage --name: both plans/ and .agents/plans/ exist; finish the move with pipeline:onboard' >&2
    exit 2
  fi
  default_dir=.agents/plans/backlog
  if [ -z "$DIR" ] && [ ! -d .agents/plans ] && [ ! -d plans ]; then
    echo 'backlog-triage --name: no .agents/plans/ here; run from the repo root or pass -d' >&2
    exit 2
  fi
  [ -d plans ] && default_dir=plans/backlog
  python3 - "$TITLE" "$PRIORITY" "${DIR:-$default_dir}" "$PLAN" <<'PY'
import datetime, os, re, sys
title, priority, dirpath, plan = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
# The id of the origin plan: YYMMDD.NNNN, or the NNN of a legacy active plan.
prefix = ""
if plan:
    m = re.match(r"^(?:.*/)?(\d{6}\.\d{4}|\d{3})(?:[.-]|$)", plan)
    if not m:
        sys.exit("backlog-triage --name: -P must be a plan id (YYMMDD.NNNN or NNN) or a plan filename")
    prefix = m.group(1) + "-"
slug = re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")[:60].strip("-") or "entry"
# The next index is the highest index present plus one, so the gap that an accepted
# (deleted) entry leaves is not filled. history/ and all other subdirectories count.
# The old YYMMDD.NNNN shape and the new YYMMDD.P.NNNN shape count, so an existing
# backlog keeps its sequence.
used = set()
for _, _, names in os.walk(dirpath):
    for n in names:
        m = re.match(r"^(?:(?:\d{6}\.\d{4}|\d{3})-)?\d{6}\.(?:[HML]\.)?(\d{4})\.", n)
        if m:
            used.add(int(m.group(1)))
idx = max(used, default=0) + 1
print("%s%s.%s.%04d.%s.md" % (prefix, datetime.datetime.now(datetime.timezone.utc).strftime("%y%m%d"), priority, idx, slug))
PY
  exit $?
fi

backlog_dir() {
  if [ -n "$DIR" ]; then echo "$DIR"; elif [ -d plans ]; then echo plans/backlog; else echo .agents/plans/backlog; fi
}

# open_list: one line for each open entry, top level only; history/ is not read.
open_list() {
  local d f; d="$(backlog_dir)"
  [ -d "$d" ] || return 0
  for f in "$d"/*.md; do
    [ -e "$f" ] || continue
    printf '%s  %s\n' "$(basename "$f" .md)" "$(sed -n '1s/^# *//p' "$f")"
  done
}

# ---------------------------------------------------------------- --list
if [ "$MODE" = list ]; then open_list; exit 0; fi

# ---------------------------------------------------------------- --stale
# Grooming order: the entry groomed longest ago comes first. An entry has the line
# "- groomed: YYYY-MM-DD HH:MMZ" after a grooming pass kept it. An entry never groomed
# counts from the date in its name. Prints "<groomed or never>  <name>  <title>".
if [ "$MODE" = stale ]; then
  d="$(backlog_dir)"
  [ -d "$d" ] || exit 0
  python3 - "$d" "$COUNT" <<'PY'
import os, re, sys
d, count = sys.argv[1], int(sys.argv[2])
rows = []
for n in sorted(os.listdir(d)):
    p = os.path.join(d, n)
    if not n.endswith(".md") or not os.path.isfile(p):
        continue
    with open(p, encoding="utf-8") as fh:
        text = fh.read()
    title = next((l.lstrip("#").strip() for l in text.splitlines() if l.startswith("#")), "")
    m = re.search(r"^- groomed: (\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2})Z", text, re.M)
    if m:
        key = shown = "".join(m.groups())
    else:
        r = re.match(r"^(?:(?:\d{6}\.\d{4}|\d{3})-)?(\d{6})\.", n)
        key, shown = ("20" + r.group(1) + "0000") if r else "0" * 12, "never"
    rows.append((key, n[:-3], shown, title))
rows.sort()
for _, name, shown, title in rows[:count or None]:
    print("%-12s  %s  %s" % (shown, name, title))
PY
  exit $?
fi

echo 'backlog-triage: pass --name, --list or --stale' >&2
exit 2
