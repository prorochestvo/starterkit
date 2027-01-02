#!/usr/bin/env bash
# test-plan-check.sh - fixture test of plan-check.sh.
# The temp dir is not removed: the test never deletes recursively. The OS cleans it.
set -uo pipefail

HERE="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
SCRIPT="$HERE/plan-check.sh"
TMP="$(mktemp -d)" || exit 1
FAILS=0

check() { # NAME EXPECTED ACTUAL
  if [ "$2" = "$3" ]; then printf 'ok   %s\n' "$1"
  else printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; FAILS=$((FAILS + 1)); fi
}

plan() { # DIR FILE STATE PRIO DAYS BOX... (a field "-" is omitted; WAITS env adds waits)
  local d="$1" f="$2" s="$3" p="$4" dy="$5"; shift 5
  { printf '# Title\n\n'
    [ "$s" = - ] || printf -- '- state: %s\n' "$s"
    [ -z "${WAITS:-}" ] || printf -- '- waits: %s\n' "$WAITS"
    [ "$p" = - ] || printf -- '- prio: %s\n' "$p"
    [ "$dy" = - ] || printf -- '- days: %s\n' "$dy"
    printf '\n## Tasks\n\n'
    local n=1 b; for b in "$@"; do printf '### [%s] Task %s: T\n' "$b" "$n"; n=$((n + 1)); done
  } > "$d/$f"
}

run() { "$SCRIPT" -d "$1" 2>&1; }

# Clean directory; skipped files; old-format plan.
C="$TMP/clean"; mkdir -p "$C/completed"
plan "$C" 261001.0001.ok.md active high 2 ' ' x -
plan "$C" completed/261001.0003.done.md active low 1 x
printf '# Index\n' > "$C/README.md"
printf '# Feedback\n' > "$C/owner-feedback-261001.md"
printf '# Review\n' > "$C/review-261001.md"
WAITS='owner; approve the scope' plan "$C" 261001.0002.ok2.md blocked-owner low 0.5 ' '
out="$(run "$C")"; rc=$?
check 'clean: no output, exit 0' '0|' "$rc|$out"

# Old format: one line, exit 0.
O="$TMP/old"; mkdir -p "$O"
printf '# Task Breakdown\n\n## Tasks\n\n### Task 1: A\n' > "$O/261001.0001.old.md"
printf '```\n### [ ] Task 1: quoted\n```\n' >> "$O/261001.0001.old.md"
out="$(run "$O")"; rc=$?
check 'old format: one note, exit 0' '0|261001.0001.old.md: old format, not checked' "$rc|$out"

# Every box closed: a reminder, exit 0 (the last commit before the review).
N="$TMP/closed"; mkdir -p "$N"
plan "$N" 261001.0001.closed.md active high 0 x X -
out="$(run "$N")"; rc=$?
check 'no open box: reminder, exit 0' '0|261001.0001.closed.md: no open box, complete the plan after its review' "$rc|$out"

# Findings.
F="$TMP/bad"; mkdir -p "$F"
plan "$F" 261001.0001.nostate.md - high 1 ' '
plan "$F" 261001.0002.badstate.md doing high 1 ' '
plan "$F" 261001.0003.badprio.md active urgent 1 ' '
plan "$F" 261001.0004.nodays.md active high - ' '
plan "$F" 261001.0005.baddays.md active high soon ' '
plan "$F" 261001.0006.nowaits.md blocked-owner high 1 ' '
plan "$F" 261001.0007.noboxes.md active high 1
WAITS='approve the scope' plan "$F" 261001.0008.badwaits.md active high 1 ' '
printf '# T\n\n- state: active\n- prio: high\n- days: 1\n\n**Status:** agreed\n\n## Tasks\n\n### [ ] Task 1: T\n' > "$F/261001.0009.status.md"
plan "$F" 261001.0010.badbox.md active high 1 x '~'
printf '### Roll out\n\n## Risks\n\n### [ ] Not a task\n' >> "$F/261001.0010.badbox.md"
plan "$F" 261001.0011.prosedays.md active high '2 to 90' ' '
plan "$F" 261001.0012.twice.md active high 1 ' '
printf '# T\n\n- state: draft\n' | cat - "$F/261001.0012.twice.md" > "$F/261001.0012.twice.tmp"
mv "$F/261001.0012.twice.tmp" "$F/261001.0012.twice.md"
expected="$(printf '%s\n' \
  '261001.0001.nostate.md: missing field: state' \
  "261001.0002.badstate.md: invalid state: 'doing'" \
  "261001.0003.badprio.md: invalid prio: 'urgent'" \
  '261001.0004.nodays.md: missing field: days' \
  "261001.0005.baddays.md: invalid days: 'soon'" \
  '261001.0006.nowaits.md: blocked-owner without waits' \
  '261001.0007.noboxes.md: no task boxes in "## Tasks"' \
  "261001.0008.badwaits.md: invalid waits, expected '<who>; <what>': 'approve the scope'" \
  '261001.0009.status.md: **Status:** line next to the state fields' \
  '261001.0010.badbox.md: 2 task heading(s) without a valid box' \
  "261001.0011.prosedays.md: invalid days: '2 to 90'" \
  '261001.0012.twice.md: repeated field: state')"
out="$(run "$F")"; rc=$?
check 'findings: text' "$expected" "$out"
check 'findings: exit 1' 1 "$rc"

# Usage errors.
"$SCRIPT" --bogus >/dev/null 2>&1; check 'unknown argument exits 2' 2 "$?"
"$SCRIPT" -d >/dev/null 2>&1; check 'missing value exits 2' 2 "$?"
"$SCRIPT" -d "$TMP/none" >/dev/null 2>&1; check 'missing dir exits 2' 2 "$?"

[ "$FAILS" -eq 0 ] && echo 'ALL PASS' || { echo "$FAILS FAILED"; exit 1; }
