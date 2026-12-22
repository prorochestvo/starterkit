#!/usr/bin/env bash
# Tests for hooks/review-commit-msg.sh with starterkit-role: the branch rules, the
# engines, the notes for skipped engines, the AI-trailer rule and the AI attribution
# check of pull request text.
#
# Usage: plugins/core-hooks/scripts/test-review-commit-msg.sh
# The test runs in a temporary HOME and CLAUDE_CONFIG_DIR. claude and codex are stubs
# that record their arguments; nothing goes to the network. Exit 0 if every case passes.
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
    -u AI_OPENROUTER_KEY_COMMAND -u CLAUDE_PROJECT_DIR -u COMMIT_MSG_REVIEW_ACTIVE -u COMMIT_MSG_REVIEW_PR_ONLY \
    -u STARTERKIT_ANTHROPIC_KEY_COMMAND \
    HOME="$tmp/home" CLAUDE_CONFIG_DIR="$tmp/config" XDG_CONFIG_HOME="$tmp/xdg" STUB_LOG="$tmp/log" \
    PATH="$tmp/stubs:$core_bin:/usr/bin:/bin" "$hook" 2>"$tmp/err")"
  status=$?
  set -e
  err="$(cat "$tmp/err")"
  calls="$(cat "$tmp/log" 2>/dev/null || true)"
}
# run_cmd <command>: like run, but the argument is the whole shell command. With
# pr_only=1 in the environment of the call, it sets COMMIT_MSG_REVIEW_PR_ONLY=1.
run_cmd() {
  local payload
  payload="$(python3 -c 'import json,sys; print(json.dumps({"cwd": sys.argv[1],
    "tool_input": {"command": sys.argv[2]}}))' "$repo" "$1")"
  rm -f "$tmp/log"
  set +e
  out="$(printf '%s' "$payload" | env -u CODEX_HOME -u CODEX_API_KEY -u AI_OPENROUTER_KEY \
    -u AI_OPENROUTER_KEY_COMMAND -u CLAUDE_PROJECT_DIR -u COMMIT_MSG_REVIEW_ACTIVE -u COMMIT_MSG_REVIEW_PR_ONLY \
    -u STARTERKIT_ANTHROPIC_KEY_COMMAND \
    ${pr_only:+COMMIT_MSG_REVIEW_PR_ONLY=1} HOME="$tmp/home" CLAUDE_CONFIG_DIR="$tmp/config" XDG_CONFIG_HOME="$tmp/xdg" STUB_LOG="$tmp/log" \
    PATH="$tmp/stubs:$core_bin:/usr/bin:/bin" "$hook" 2>"$tmp/err")"
  status=$?
  set -e
  err="$(cat "$tmp/err")"
  calls="$(cat "$tmp/log" 2>/dev/null || true)"
}
message() { printf '%s' "$out" | python3 -c 'import json,sys; t=sys.stdin.read(); print(json.loads(t)["systemMessage"] if t.strip() else "")'; }

good="docs(readme): explain the install step"

# 1. A master-only repository with no config and no origin/HEAD has no branch rules. The
#    commit is reviewed and the note tells how to set the rules.
run "$good"
if [ "$status" -eq 0 ] && printf '%s' "$calls" | grep -q '^claude ' && message | grep -q 'no branch rules'; then
  pass "no branch rules: the commit is reviewed with a note"
else
  fail no-rules "status=$status calls='$calls' out='$out' err='$err'"
fi

# 2. A master-only repository with origin/HEAD -> master: master is reviewed, a feature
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

# 3. A master-only repository with branches.default in a project file.
mkdir -p "$repo/.claude"
printf '{"branches": {"default": "master"}}' >"$repo/.claude/starterkit.json"
run "$good"
if [ "$status" -eq 0 ] && printf '%s' "$calls" | grep -q '^claude '; then
  pass "master-only: branches.default from the project file is reviewed"
else
  fail master-project "status=$status calls='$calls' out='$out'"
fi

# 4. Claude-only: a note reports the skipped external engine; the claude lane reviews
#    with the shipped default model at medium effort.
if printf '%s' "$calls" | grep -q '^claude -p --model opus --effort medium' &&
  [ "$(printf '%s\n' "$calls" | grep -c .)" -eq 1 ] && message | grep -q 'an engine was skipped'; then
  pass "Claude-only: opus reviews, the skipped external engine is noted"
else
  fail claude-only "calls='$calls' out='$out'"
fi

# 5. A configuration with a codex entry first: the codex lane reviews at low effort; no note.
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

# 6. The branch lists of this configuration do not contain master: master is not reviewed.
rm "$repo/.claude/starterkit.json"
run "$good"
if [ "$status" -eq 0 ] && [ -z "$calls" ]; then
  pass "owner config: master is not in the owner's branch lists, so it is not reviewed"
else
  fail owner-master "status=$status calls='$calls'"
fi
printf '{"branches": {"default": "master"}}' >"$repo/.claude/starterkit.json"

# 7. AI trailer: allowed by default (Claude Code adds it), rejected if the settings
#    disable commit attribution.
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

# 8-13. AI attribution in pull request text: rejected only if attribution.pr is empty.
gen='🤖 Generated with [Claude Code](https://claude.com/claude-code)'
pr_create="gh pr create --title t --body \"Fix the bug

$gen\""
run_cmd "$pr_create"
if [ "$status" -eq 0 ] && [ -z "$calls$out" ]; then
  pass "PR text: allowed when attribution.pr is not set"
else
  fail pr-default "status=$status calls='$calls' out='$out' err='$err'"
fi
printf '{"attribution": {"pr": ""}}' >"$tmp/config/settings.json"
run_cmd "$pr_create"
if [ "$status" -eq 2 ] && printf '%s' "$err" | grep -q 'AI attribution line' && [ -z "$calls" ]; then
  pass "PR text: gh pr create is rejected when attribution.pr is empty, without a model call"
else
  fail pr-create "status=$status err='$err' calls='$calls'"
fi
printf 'Fix the bug\n\n%s\n' "$gen" >"$tmp/body.md"
run_cmd "gh pr edit 5 --body-file $(printf '%q' "$tmp/body.md")"
if [ "$status" -eq 2 ] && printf '%s' "$err" | grep -q 'AI attribution line'; then
  pass "PR text: gh pr edit --body-file is rejected"
else
  fail pr-edit-file "status=$status err='$err'"
fi
run_cmd "gh pr comment 5 --body \"\$(cat <<'EOF'
Fix the bug

$gen
EOF
)\""
if [ "$status" -eq 2 ] && printf '%s' "$err" | grep -q 'AI attribution line'; then
  pass "PR text: gh pr comment with a heredoc body is rejected"
else
  fail pr-comment-heredoc "status=$status err='$err'"
fi
run_cmd 'gh pr create --title t --body "Fix the bug"'
if [ "$status" -eq 0 ] && [ -z "$calls$out$err" ]; then
  pass "PR text: a clean body is allowed"
else
  fail pr-clean "status=$status calls='$calls' out='$out' err='$err'"
fi
run_cmd "echo \"gh pr create --body '$gen'\""
if [ "$status" -eq 0 ] && [ -z "$calls$out$err" ]; then
  pass "PR text: the words gh pr create in an echo argument are ignored"
else
  fail pr-echo "status=$status calls='$calls' out='$out' err='$err'"
fi
run_cmd "git commit -m '$good' && gh pr create --title t --body clean"
if [ "$status" -eq 0 ] && printf '%s' "$calls" | grep -q '^codex '; then
  pass "PR text: a clean gh pr create chained after git commit does not skip the commit review"
else
  fail pr-chained-commit "status=$status calls='$calls' out='$out' err='$err'"
fi
pr_only=1 run_cmd "git commit -m '$good' && gh pr create --title t --body clean"
if [ "$status" -eq 0 ] && [ -z "$calls$out$err" ]; then
  pass "PR text: a PR handler (COMMIT_MSG_REVIEW_PR_ONLY=1) skips the commit review"
else
  fail pr-only "status=$status calls='$calls' out='$out' err='$err'"
fi
run_cmd "cd . 
gh pr comment 5 --body '$gen'"
if [ "$status" -eq 2 ] && printf '%s' "$err" | grep -q 'AI attribution line'; then
  pass "PR text: a gh pr call on a new line is checked"
else
  fail pr-newline "status=$status err='$err'"
fi
run_cmd "gh pr create --title t --body-file=$(printf '%q' "$tmp/body.md")"
if [ "$status" -eq 2 ]; then
  pass "PR text: --body-file=PATH is read"
else
  fail pr-body-file-eq "status=$status err='$err'"
fi
run_cmd "gh pr create --title t -F - <<'EOF'
Fix the bug

$gen
EOF"
if [ "$status" -eq 2 ] && printf '%s' "$err" | grep -q 'AI attribution line'; then
  pass "PR text: -F - with a heredoc is checked"
else
  fail pr-stdin-heredoc "status=$status err='$err'"
fi
run_cmd "gh pr edit 5 --title 'Remove the Generated with Claude Code footer'"
if [ "$status" -eq 0 ] && [ -z "$calls$out$err" ]; then
  pass "PR text: the phrase inside a sentence is allowed"
else
  fail pr-phrase "status=$status calls='$calls' out='$out' err='$err'"
fi

# 14. A "Generated with Claude Code" line in a commit message is rejected like the trailer.
printf '{"attribution": {"commit": ""}}' >"$tmp/config/settings.json"
run "$good

$gen"
if [ "$status" -eq 2 ] && printf '%s' "$err" | grep -q 'attribution line' && [ -z "$calls" ]; then
  pass "commit: a Generated with line is rejected when attribution.commit is empty"
else
  fail commit-generated "status=$status err='$err' calls='$calls'"
fi
run "docs(readme): explain the Generated with Claude Code footer"
if [ "$status" -eq 0 ] && ! printf '%s' "$err" | grep -q 'format check'; then
  pass "commit: the phrase inside a subject is not an attribution line"
else
  fail commit-phrase "status=$status err='$err' calls='$calls'"
fi
rm "$tmp/config/settings.json"

if [ "$failures" -ne 0 ]; then
  echo "$failures failing"
  exit 1
fi
echo "all passed"
