#!/usr/bin/env bash
# backlog-triage.sh - runs the task-management skill's scripts/backlog-triage.sh,
# so callers can use the command name on PATH.
# The target is relative to the real path of this file (bin/ next to skills/). This holds
# in the plugin and in any checkout of the repository. Not every system has realpath.
set -euo pipefail
src="${BASH_SOURCE[0]}"
while [ -L "$src" ]; do
  dir="$(cd -P "$(dirname "$src")" && pwd)"
  src="$(readlink "$src")"
  case "$src" in /*) ;; *) src="$dir/$src" ;; esac
done
here="$(cd -P "$(dirname "$src")" && pwd)"
exec "$here/../skills/task-management/scripts/backlog-triage.sh" "$@"
