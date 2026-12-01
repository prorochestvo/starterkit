#!/usr/bin/env bash
# Hook launcher for core-hooks: runs one hook of this plugin with the core plugin's
# bin/ first on PATH.
#
# Usage (from hooks/hooks.json): with-core.sh <hook file name under hooks/>
#
# Claude Code puts the bin/ of a plugin on the PATH of the Bash tool, but not on the PATH
# of a hook. Thus a hook cannot find a core helper (for example model-id) by command name.
# The launcher finds the installed core plugin in
# ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json, puts its bin/ first
# on PATH, and executes the hook with the original stdin.
#
# Dedupe: the user settings.json in the same configuration directory can register a hook
# command that names a file with the base name of this hook. The hook then runs from the
# settings, so the launcher exits 0 without output and the hook does not run twice.
#
# Entry order: core@starterkit has priority over core@<other marketplace>. In one key, an
# entry whose projectPath is $CLAUDE_PROJECT_DIR (local or project scope) has priority
# over a user-scope entry. An entry is valid only if its installPath/bin is a directory.
#
# Disabled hooks: if starterkit-role --hook-disabled finds the hook in hooks.disabled of
# starterkit.json, the launcher exits 0. It shows no note, because the user disabled the
# hook. If starterkit.json is invalid, the launcher skips the hook and shows a note.
#
# If core is not installed, the launcher prints one line to stderr and exits 0. If the hook
# file is absent or not executable, it exits 0 without output. If python3 is absent, no
# hook can run: the launcher exits 0 and shows a note (systemMessage), so the hooks do not
# stop without a signal. A hook that the launcher finds runs with its own exit status.
set -u

hook="${1:-}"
root="${CLAUDE_PLUGIN_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
target="$root/hooks/$hook"
if [ -z "$hook" ] || [ ! -f "$target" ] || [ ! -x "$target" ]; then
  exit 0
fi

# note TEXT: show TEXT to the user. JSON output with systemMessage works for every hook event.
note() {
  local text="${1//\\/\\\\}"
  text="${text//\"/\\\"}"
  printf '{"systemMessage": "%s"}\n' "${text//$'\n'/ }"
}

if ! command -v python3 >/dev/null 2>&1; then
  note "core-hooks: python3 is not on PATH, so the hook $hook did not run. Install Python 3 as python3, or disable the core-hooks plugin."
  exit 0
fi

registry="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json"
settings="$(dirname "$(dirname "$registry")")/settings.json"
registered="$(python3 - "$settings" "$hook" <<'PY'
import json, os, shlex, sys

settings, hook = sys.argv[1], sys.argv[2]
try:
    with open(settings, encoding="utf-8") as f:
        events = json.load(f).get("hooks", {})
except (OSError, ValueError, AttributeError):
    sys.exit(0)
if not isinstance(events, dict):
    sys.exit(0)

for groups in events.values():
    for group in groups if isinstance(groups, list) else []:
        handlers = group.get("hooks", []) if isinstance(group, dict) else []
        for handler in handlers if isinstance(handlers, list) else []:
            command = handler.get("command") if isinstance(handler, dict) else None
            if not isinstance(command, str):
                continue
            try:
                words = shlex.split(command)
            except ValueError:
                words = command.split()
            if any(os.path.basename(w) == hook for w in words):
                print("registered")
                sys.exit(0)
PY
)"
if [ -n "$registered" ]; then
  exit 0
fi

core_bin="$(python3 - "$registry" "${CLAUDE_PROJECT_DIR:-}" <<'PY'
import json, os, sys

registry, project = sys.argv[1], sys.argv[2]
try:
    with open(registry, encoding="utf-8") as f:
        plugins = json.load(f).get("plugins", {})
except (OSError, ValueError, AttributeError):
    sys.exit(0)
if not isinstance(plugins, dict):
    sys.exit(0)

keys = sorted((k for k in plugins if k.split("@", 1)[0] == "core"),
              key=lambda k: (k != "core@starterkit", k))
for key in keys:
    entries = plugins.get(key)
    if not isinstance(entries, list):
        continue
    entries = [e for e in entries if isinstance(e, dict)]
    ranked = [e for e in entries if project and e.get("projectPath") == project]
    ranked += [e for e in entries if e.get("scope") == "user"]
    for entry in ranked:
        path = os.path.join(str(entry.get("installPath", "")), "bin")
        if entry.get("installPath") and os.path.isdir(path):
            print(path)
            sys.exit(0)
PY
)"

if [ -z "$core_bin" ]; then
  echo "core-hooks: the core plugin is not installed; install core@starterkit (hook $hook skipped)" >&2
  exit 0
fi

if [ -x "$core_bin/starterkit-role" ]; then
  problem="$("$core_bin/starterkit-role" --hook-disabled "$hook" 2>&1)"
  case $? in
    0) exit 0 ;;
    2) note "core-hooks: hook $hook skipped: $problem"; exit 0 ;;
  esac
fi

export PATH="$core_bin:$PATH"
exec "$target"
