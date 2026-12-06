#!/usr/bin/env bash
# test-backlog-triage.sh - fixture test of backlog-triage.sh --name, --list, --stale.
# Works in a temp dir. Does not call --gate or --assess (they call models).
# The temp dir is not removed: the test never deletes recursively. The OS cleans it.
set -uo pipefail

HERE="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
SCRIPT="$HERE/backlog-triage.sh"
TMP="$(mktemp -d)"
FAILS=0

check() { # NAME EXPECTED ACTUAL
  if [ "$2" = "$3" ]; then printf 'ok   %s\n' "$1"
  else printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; FAILS=$((FAILS + 1)); fi
}

B="$TMP/backlog"
mkdir -p "$B/history" "$TMP/empty"
printf '# Alpha entry\n\n- groomed: 2026-11-20 10:00Z\n' > "$B/261001.M.0001.alpha.md"
printf '# Beta entry\n\n- groomed: 2026-10-05 08:30Z\n' > "$B/261002.H.0002.beta.md"
printf '# Gamma never groomed\n' > "$B/261010.L.0003.gamma.md"
printf '# Delta legacy name\n' > "$B/260901.0004.delta.md"
printf '# Old accepted\n' > "$B/history/260801.M.0009.accepted.md"
printf 'not an entry\n' > "$B/notes.txt"

today="$(date -u +%y%m%d)"
long="$(printf 'a%.0s' $(seq 60))"

# --name: the next index counts history/ (9 + 1); both name shapes count; notes.txt is ignored.
check 'name: index counts history/' "$today.M.0010.new-entry.md" \
  "$("$SCRIPT" --name -t 'New entry' -p m -d "$B")"
check 'name: priority is uppercased' "$today.H.0010.x.md" \
  "$("$SCRIPT" --name -t 'x' -p h -d "$B")"
check 'name: slug is cut to 60 chars' "$today.L.0010.$long.md" \
  "$("$SCRIPT" --name -t "$(printf 'A%.0s' $(seq 80))" -p L -d "$B")"
check 'name: punctuation collapses' "$today.M.0010.fix-a-b-c.md" \
  "$("$SCRIPT" --name -t '  Fix: A/B (c)!  ' -p M -d "$B")"
check 'name: plan id prefix' "261101.0007-$today.M.0010.x.md" \
  "$("$SCRIPT" --name -t x -p M -P 261101.0007 -d "$B")"
check 'name: plan filename prefix' "261101.0007-$today.M.0010.x.md" \
  "$("$SCRIPT" --name -t x -p M -P .agents/plans/261101.0007.some-plan.md -d "$B")"
check 'name: legacy plan id prefix' "012-$today.M.0010.x.md" \
  "$("$SCRIPT" --name -t x -p M -P 012 -d "$B")"
check 'name: empty dir starts at 0001' "$today.M.0001.x.md" \
  "$("$SCRIPT" --name -t x -p M -d "$TMP/empty")"
"$SCRIPT" --name -t x -p M -P bogus -d "$B" >/dev/null 2>&1; check 'name: bad -P exits 1' 1 "$?"
"$SCRIPT" --name -p M -d "$B" >/dev/null 2>&1; check 'name: missing title exits 2' 2 "$?"
"$SCRIPT" --name -t x -p Z -d "$B" >/dev/null 2>&1; check 'name: bad priority exits 2' 2 "$?"

# --list: top-level entries only, sorted by name, "name  title"; history/ is not read.
expected="$(printf '%s\n' \
  '260901.0004.delta  Delta legacy name' \
  '261001.M.0001.alpha  Alpha entry' \
  '261002.H.0002.beta  Beta entry' \
  '261010.L.0003.gamma  Gamma never groomed')"
check 'list: names, titles, order, no history/' "$expected" "$("$SCRIPT" --list -d "$B")"
check 'list: missing dir prints nothing' '' "$("$SCRIPT" --list -d "$TMP/none")"

# --stale: the oldest grooming first; an entry never groomed counts from the date in its name.
expected="$(printf '%s\n' \
  'never         260901.0004.delta  Delta legacy name' \
  '202610050830  261002.H.0002.beta  Beta entry' \
  'never         261010.L.0003.gamma  Gamma never groomed' \
  '202611201000  261001.M.0001.alpha  Alpha entry')"
check 'stale: order and columns' "$expected" "$("$SCRIPT" --stale -d "$B")"
check 'stale N: first two' "$(printf '%s\n' "$expected" | head -2)" "$("$SCRIPT" --stale 2 -d "$B")"

"$SCRIPT" --bogus >/dev/null 2>&1; check 'unknown argument exits 2' 2 "$?"
"$SCRIPT" >/dev/null 2>&1; check 'no mode exits 2' 2 "$?"

[ "$FAILS" -eq 0 ] && echo 'ALL PASS' || { echo "$FAILS FAILED"; exit 1; }
