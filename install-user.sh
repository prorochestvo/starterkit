#!/usr/bin/env bash
# Install the starterkit user defaults into the Claude Code user directory.
#
# Usage:
#   ./install-user.sh
#
# Writes to ${CLAUDE_CONFIG_DIR:-~/.claude}:
#   CLAUDE.md      - adds the language standard (ASD-STE100, УТР) from templates/user/.
#                    An existing file keeps its text; the section is appended once.
#   settings.json  - adds the keys of templates/user/settings.json: subagents on sonnet,
#                    the auto-compact window. A key that already has a value keeps it,
#                    and the script prints the difference.
# Run it again after an update: it adds only what is missing.

set -euo pipefail

STARTER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$STARTER_ROOT/templates/user"
DEST="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"

mkdir -p "$DEST"

if [[ ! -e "$DEST/CLAUDE.md" ]]; then
  cp "$SRC/CLAUDE.md" "$DEST/CLAUDE.md"
  echo "  + $DEST/CLAUDE.md"
elif grep -q '^## Language standard' "$DEST/CLAUDE.md"; then
  echo "  = $DEST/CLAUDE.md already has a Language standard section"
else
  { echo; sed -n '/^## Language standard/,$p' "$SRC/CLAUDE.md"; } >> "$DEST/CLAUDE.md"
  echo "  + $DEST/CLAUDE.md: Language standard section appended"
fi

python3 - "$SRC/settings.json" "$DEST/settings.json" <<'PY'
import json, os, sys
src, dest = sys.argv[1:3]
want = json.load(open(src))
have = json.load(open(dest)) if os.path.exists(dest) else {}
added, kept = [], []

def merge(want, have, path):
    for key, value in want.items():
        name = path + key
        if isinstance(value, dict):
            merge(value, have.setdefault(key, {}), name + ".")
        elif key not in have:
            have[key] = value
            added.append(name)
        elif have[key] != value:
            kept.append("%s = %s (starterkit default: %s)" % (name, json.dumps(have[key]), json.dumps(value)))

merge(want, have, "")
if added:
    json.dump(have, open(dest, "w"), indent=2, ensure_ascii=False)
    open(dest, "a").write("\n")
for name in added:
    print("  + %s: %s" % (dest, name))
for line in kept:
    print("  = %s: kept %s" % (dest, line))
if not added and not kept:
    print("  = %s already has every starterkit default" % dest)
PY
