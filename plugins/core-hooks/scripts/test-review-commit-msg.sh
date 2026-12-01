#!/usr/bin/env bash
# Tests for hooks/review-commit-msg.sh with starterkit-role: the branch rules of a
# master-only repository, the engines of a Claude-only and of the owner's configuration,
# the notes for skipped engines, and the AI-trailer rule that follows the Claude Code
# attribution setting.
#
# Usage: plugins/core-hooks/scripts/test-review-commit-msg.sh
# Runs in a temporary HOME and CLAUDE_CONFIG_DIR. claude, codex and openrouter-cli are stubs
# that record their arguments; nothing is sent over the network. Exit 0 when every case
# passes.
set -euo pipefail

here="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
hook="$here/../hooks/review-commit-msg.sh"
core_bin="$(cd -P "$here/../../core/bin" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

failures=0
pass() { echo "ok   $1"; }
fail() { echo "FAIL $1: $2"; failures=$((failures + 1)); }

mkdir -p "$tmp/home" "$tmp/config" "$tmp/stubs"
cat >"$tmp/stub" <<'EOF'
#!/bin/sh
printf '%s' "$(basename "$0")" >> "$STUB_LOG"
for a in "$@"; do printf ' %s' "$a" >> "$STUB_LOG"; done
echo >> "$STUB_LOG"
cat > /dev/null
out=""
while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done
if [ -n "$out" ]; then echo APPROVE > "$out"; else echo APPROVE; fi
EOF
chmod +x "$tmp/stub"
stub() { for name in "$@"; do ln -sf "$tmp/stub" "$tmp/stubs/$name"; done; }
stub claude

# A repository whose only branch is master, with no remote.
repo="$tmp/repo"
git init -q -b master "$repo"
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init

owner_config='{"tiers": {"medium": [
  {"model": "sol", "lane": "codex", "kinds": ["advisor"]},
  {"model": "opus", "lane": "claude", "kinds": ["advisor", "implementer"]}]},
 "branches": {"protected": ["main", "stage", "prod"], "integration": ["dev", "main", "alpha"]}}'

# run <message>: runs the hook on `git commit -m <message>` in $repo; sets status, out, err
# and calls (the stub log).
run() {
  local payload
  payload="$(python3 -c 'import json,shlex,sys; print(json.dumps({"cwd": sys.argv[1],
    "tool_input": {"command": "git commit -m " + shlex.quote(sys.argv[2])}}))' "$repo" "$1")"
  rm -f "$tmp/log"
  set +e
  out="$(printf '%s' "$payload" | env -u CODEX_HOME -u CODEX_API_KEY -u AI_OPENROUTER_KEY \
    -u AI_OPENROUTER_KEY_COMMAND -u CLAUDE_PROJECT_DIR -u COMMIT_MSG_REVIEW_ACTIVE \
    HOME="$tmp/home" CLAUDE_CONFIG_DIR="$tmp/config" XDG_CONFIG_HOME="$tmp/xdg" STUB_LOG="$tmp/log" \
    PATH="$tmp/stubs:$core_bin:/usr/bin:/bin" "$hook" 2>"$tmp/err")"
  status=$?
  set -e
  err="$(cat "$tmp/err")"
  calls="$(cat "$tmp/log" 2>/dev/null || true)"
}
message() { printf '%s' "$out" | python3 -c 'import json,sys; t=sys.stdin.read(); print(json.loads(t)["systemMessage"] if t.strip() else "")'; }

good="docs(readme): explain the install step"

# 1. master-only repository, no config, no origin/HEAD: no branch rules, so the commit is
#    reviewed and the note says how to set them.
run "$good"
if [ "$status" -eq 0 ] && printf '%s' "$calls" | grep -q '^claude ' && message | grep -q 'no branch rules'; then
  pass "no branch rules: the commit is reviewed with a note"
else
  fail no-rules "status=$status calls='$calls' out='$out' err='$err'"
fi

# 2. master-only repository with origin/HEAD -> master: master is reviewed, a feature
#    branch is not.
git -C "$repo" update-ref refs/remotes/origin/master HEAD
git -C "$repo" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/master
run "$good"
if [ "$status" -eq 0 ] && printf '%s' "$calls" | grep -q '^claude ' && ! message | grep -q 'no branch rules'; then
  pass "master-only: master is the default branch from origin/HEAD and is reviewed"
else
  fail master-origin "status=$status calls='$calls' out='$out'"
fi
git -C "$repo" checkout -q -b feature
run "$good"
if [ "$status" -eq 0 ] && [ -z "$calls$out" ]; then
  pass "master-only: a feature branch is not reviewed and costs no call"
else
  fail feature "status=$status calls='$calls' out='$out'"
fi
git -C "$repo" checkout -q master
git -C "$repo" symbolic-ref --delete refs/remotes/origin/HEAD

# 3. master-only repository with branches.default in a project file.
mkdir -p "$repo/.claude"
printf '{"branches": {"default": "master"}}' >"$repo/.claude/starterkit.json"
run "$good"
if [ "$status" -eq 0 ] && printf '%s' "$calls" | grep -q '^claude '; then
  pass "master-only: branches.default from the project file is reviewed"
else
  fail master-project "status=$status calls='$calls' out='$out'"
fi

# 4. Claude-only: the external engine is skipped with a note, claude (opus, medium) reviews.
if printf '%s' "$calls" | grep -q '^claude -p --model opus --effort medium' &&
  [ "$(printf '%s\n' "$calls" | grep -c .)" -eq 1 ] && message | grep -q 'an engine was skipped'; then
  pass "Claude-only: opus reviews, the skipped external engine is noted"
else
  fail claude-only "calls='$calls' out='$out'"
fi

# 5. The owner's configuration: codex sol at low effort reviews first; no note.
printf '%s' "$owner_config" >"$tmp/config/starterkit.json"
stub codex
mkdir -p "$tmp/home/.codex"; printf '{}' >"$tmp/home/.codex/auth.json"
sol="$("$core_bin/model-id" sol)"
run "$good"
if [ "$status" -eq 0 ] && [ -z "$out" ] && [ "$(printf '%s\n' "$calls" | grep -c .)" -eq 1 ] &&
  printf '%s' "$calls" | grep -q "^codex exec .* -m $sol -c model_reasoning_effort=low"; then
  pass "owner config: codex $sol reviews, claude is not called, no note"
else
  fail owner "status=$status calls='$calls' out='$out'"
fi

# 6. A main-only rule set does not review master; the owner's lists hold no master.
rm "$repo/.claude/starterkit.json"
run "$good"
if [ "$status" -eq 0 ] && [ -z "$calls" ]; then
  pass "owner config: master is not in the owner's branch lists, so it is not reviewed"
else
  fail owner-master "status=$status calls='$calls'"
fi
printf '{"branches": {"default": "master"}}' >"$repo/.claude/starterkit.json"

# 7. AI trailer: allowed by default (Claude Code adds it), rejected when the settings turn
#    commit attribution off.
trailer="$good

Co-Authored-By: Claude <noreply@anthropic.com>"
run "$trailer"
if [ "$status" -eq 0 ]; then
  pass "AI trailer: allowed when the Claude Code attribution setting is the default"
else
  fail trailer-default "status=$status err='$err'"
fi
printf '{"attribution": {"commit": ""}}' >"$tmp/config/settings.json"
run "$trailer"
if [ "$status" -eq 2 ] && printf '%s' "$err" | grep -q 'AI collaboration trailer' && [ -z "$calls" ] &&
  printf '%s' "$err" | grep -q 'whole Bash command was blocked'; then
  pass "AI trailer: rejected when attribution.commit is empty, without a model call"
else
  fail trailer-off "status=$status err='$err' calls='$calls'"
fi
rm "$tmp/config/settings.json"

if [ "$failures" -ne 0 ]; then
  echo "$failures failing"
  exit 1
fi
echo "all passed"
