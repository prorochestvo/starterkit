#!/usr/bin/env bash
# PreToolUse hook (matcher: Bash). Intercepts `git commit` commands, sends the
# commit message to a reviewer for a check against commit conventions.
#
# Only messages that land on a shared branch are reviewed: commits on the
# default, protected or integration branches that `starterkit-role --branches`
# names for the repository (the squash that closes a feature branch), and
# `gh pr merge --squash`. Work-in-progress commits on any other branch are
# squashed away later, so they pass unreviewed and cost no model call. When the
# resolver names no branch (no branches key in starterkit.json and no
# origin/HEAD), every commit is reviewed and a note says why.
#
# The engines are the seats of the role commit-msg-review, in order (see
# "Engines" below); the next one runs only when the previous returned nothing
# usable, so a quota lapse, an outage, or a missing binary downgrades the review
# instead of skipping it.
# Exit 2 blocks the commit and feeds the reasons back to the agent so it rewrites
# the message; reviewer failures fail open so an API outage never bricks commits.
# A skipped engine, and a review that no engine gave, show a note to the user
# (systemMessage).
set -u

# Recursion guard: never re-enter if a review is active.
[ "${COMMIT_MSG_REVIEW_ACTIVE:-}" = "1" ] && exit 0

# Hooks inherit a non-interactive PATH; on Linux that omits ~/.local/bin. The usual
# install directories go last, so the PATH the hook got (core's bin/ first) keeps its order.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin"

payload=$(cat)
# Read a dotted field of the hook payload; python3 is required by with-core.sh anyway.
field() { printf '%s' "$payload" | python3 -c 'import json,sys
d=json.load(sys.stdin)
for k in sys.argv[1].split("."): d=d.get(k) if isinstance(d,dict) else None
print(d if isinstance(d,str) else "", end="")' "$1" 2>/dev/null; }
cmd=$(field tool_input.command) || exit 0
[ -n "$cmd" ] || exit 0
cwd=$(field cwd)
[ -n "$cwd" ] || cwd=$PWD
repo=$cwd

# Notes for the user, shown as one systemMessage when the hook exits 0.
notes=""
add_note() { notes="$notes${notes:+ }$1"; }
finish() {
  [ -n "$notes" ] && printf '%s' "commit-msg-review: $notes" |
    python3 -c 'import json,sys; print(json.dumps({"systemMessage": sys.stdin.read()}))'
  exit 0
}

# gh pr merge --squash: its subject and body become the commit on the base
# branch, so they get the full review. Without --subject GitHub would record
# the PR title unreviewed, so that form is refused.
read -r -d '' GH_MERGE <<'PY' || true
import os, re, shlex, sys
cmd = sys.stdin.read()
# A `"$(cat <<'EOF' ... EOF)"` body is literal text: inline it as one quoted word.
cmd = re.sub(r"\"\$\(cat\s*<<-?[ \t]*(['\"]?)(\w+)\1[ \t]*\n(.*?)\n[ \t]*\2[ \t]*\n\s*\)\"",
             lambda h: shlex.quote(h.group(3)), cmd, flags=re.S)
# Tokenise the whole command so a quoted multi-line --body stays one token;
# the merge's arguments end at the next shell separator.
lexer = shlex.shlex(cmd, posix=True, punctuation_chars=";&|()")
lexer.whitespace_split = True
try:
    tokens = list(lexer)
except ValueError:
    sys.exit(1)
start = next((k + 3 for k in range(len(tokens) - 2)
              if tokens[k:k + 3] == ["gh", "pr", "merge"]
              and (k == 0 or set(tokens[k - 1]) <= set(";&|()"))), None)
if start is None:
    sys.exit(1)
args = []
for t in tokens[start:]:
    if set(t) <= set(";&|()"):
        break
    args.append(t)
if "--squash" not in args and "-s" not in args:
    sys.exit(1)
subject = body = None
i = 0
while i < len(args):
    a = args[i]
    if a in ("--subject", "-t") and i + 1 < len(args):
        subject = args[i + 1]; i += 1
    elif a.startswith("--subject="):
        subject = a.split("=", 1)[1]
    elif a in ("--body", "-b") and i + 1 < len(args):
        body = args[i + 1]; i += 1
    elif a.startswith("--body="):
        body = a.split("=", 1)[1]
    elif a in ("--body-file", "-F") and i + 1 < len(args):
        path = args[i + 1]; i += 1
        body = open(path, encoding="utf-8").read() if os.path.isfile(path) else ""
    i += 1
if subject is None:
    print("NOSUBJECT")
    sys.exit(0)
if any("$(" in t or "`" in t for t in (subject, body or "")):
    print("UNRESOLVED")
    sys.exit(0)
out = subject.strip("\n")
if body and body.strip():
    out += "\n\n" + body.strip("\n")
sys.stdout.write(out)
PY
gh_msg=$(printf '%s' "$cmd" | python3 -c "$GH_MERGE" 2>/dev/null) || gh_msg=""
if [ "$gh_msg" = "NOSUBJECT" ]; then
  echo "gh pr merge --squash needs --subject (and --body): the squash message lands on the base branch and is reviewed here." >&2
  exit 2
fi
if [ "$gh_msg" = "UNRESOLVED" ]; then
  echo "gh pr merge --squash: write --subject and --body as literal text (or --body-file <file>); a command substitution cannot be reviewed before it runs." >&2
  exit 2
fi

# A real `git commit` invocation: at the start of the command or after a
# separator (incl. newline) - never the words "git commit" inside an
# argument (e.g. echo). Allows env-var prefixes (VAR=1 git ...) and any
# global options between `git` and `commit`; the trailing boundary
# (space, separator, or end) keeps `git commit-tree` out while accepting
# `git commit&&...`. False positives are safe: a command with no message
# that can be read off it exits below without a model call.
# Anchoring to line start only would miss `git add && git commit`.
sep=';&|('$'\n'
re_commit='(^|['"$sep"'])[[:space:]]*([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*git([[:space:]]+[^'"$sep"'[:space:]]+)*[[:space:]]+commit([[:space:]'"$sep"')]|$)'
if [ -z "$gh_msg" ]; then
  [[ "$cmd" =~ $re_commit ]] || exit 0

  # The repository the commit runs in: a `cd DIR` before the commit and a
  # `git -C DIR` move it away from the session cwd. A detached HEAD or an
  # unreadable branch is reviewed, as before this gate existed.
  read -r -d '' TARGET <<'PY' || true
import os, re, shlex, sys
cmd, d = sys.stdin.read(), sys.argv[1]
head = re.split(r"\bgit\b[^;&|\n]*\bcommit\b", cmd, maxsplit=1)[0]
# Variables assigned earlier in the same command (`W=/path; cd "$W"`) are expanded too, so a
# shell variable does not hide a feature branch and trigger a review it does not need.
assigned = {}
for a in re.finditer(r"(?:^|[;&|(\n])\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)=([^\s;&|]+)", head):
    try:
        assigned[a.group(1)] = shlex.split(a.group(2))[0]
    except (ValueError, IndexError):
        pass
def resolve(base, raw):
    try:
        raw = shlex.split(raw)[0]
    except (ValueError, IndexError):
        return base
    raw = re.sub(r"\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?", lambda v: assigned.get(v.group(1), v.group(0)), raw)
    return os.path.join(base, os.path.expandvars(os.path.expanduser(raw)))
for m in re.finditer(r"(?:^|[;&|(\n])\s*cd\s+(\S+)", head):
    d = resolve(d, m.group(1))
m = re.search(r"\bgit((?:\s+\S+)*?)\s+commit\b", cmd)
if m:
    c = re.search(r"-C\s+(\S+)", m.group(1))
    if c:
        d = resolve(d, c.group(1))
print(d)
PY
  repo=$(printf '%s' "$cmd" | python3 -c "$TARGET" "$cwd" 2>/dev/null) || repo=$cwd
  branch=$(git -C "$repo" symbolic-ref --short -q HEAD 2>/dev/null) || branch=""
  if [ -n "$branch" ]; then
    # The default, protected and integration names. A "none REASON" value, or an error
    # line of the resolver, gives the reason when no name is found.
    names=" "; reason=""
    while IFS=$'\t' read -r key value; do
      case "$key" in
        default|protected|integration)
          case "$value" in "none "*) reason=${value#none } ;; *) names="$names$value " ;; esac ;;
        *) [ -z "$key" ] || reason="$key${value:+ $value}" ;;
      esac
    done <<< "$(starterkit-role --branches --repo "$repo" 2>&1)"
    case "$names" in
      *" $branch "*) ;;
      *[![:space:]]*) exit 0 ;;
      *) add_note "no branch rules for this repository (${reason:-starterkit-role gave no names}); every commit is reviewed. Set branches.default in starterkit.json, or set origin/HEAD." ;;
    esac
  fi
fi

# No message-flag prefilter: the message is parsed out of the command below
# by a shell lexer, which handles tabs, line continuations and quoting that
# a regex prefilter kept missing.

# The format rules are measured here, not asked of a model. A free-tier model
# cannot count characters: it reported a 52-character header as 73 and 82, and
# the same message drew REJECT, APPROVE, REJECT on three runs. When the message
# can be read straight off the command, the header shape, its length, the "!"
# marker, the trailing period, the blank line and the 72-column wrap are
# decided here and only the judgement rules go to the model. When it cannot
# (no -m/-F message, command substitution, --cleanup, --trailer, an
# unreadable -F file), the hook exits 0 without a model call: the whole
# shell command is never sent to a reviewer.
read -r -d '' EXTRACT <<'PY' || true
import os, re, shlex, sys
cmd = sys.stdin.read()
if "$(" in cmd or "`" in cmd or "--cleanup" in cmd or "--trailer" in cmd:
    sys.exit(1)
heredoc = re.search(r"<<-?[ \t]*(['\"]?)(\w+)\1[^\n]*\n(.*?)\n[ \t]*\2[ \t]*(?:\n|$)", cmd, re.S)
if heredoc and re.search(r"(?:^|\s)(?:-F\s*-|--file(?:=|\s+)-)(?:\s|$)", cmd):
    sys.stdout.write(heredoc.group(3))
    sys.exit(0)
lexer = shlex.shlex(cmd, posix=True, punctuation_chars=";&|()")
lexer.whitespace_split = True
try:
    tokens = list(lexer)
except ValueError:
    sys.exit(1)
messages, in_commit, seen_git, i = [], False, False, 0
while i < len(tokens):
    tok = tokens[i]
    if set(tok) <= set(";&|()"):
        if in_commit:
            break
        seen_git = False
    elif tok == "git":
        seen_git = True
    elif seen_git and tok == "commit":
        in_commit = True
    elif in_commit:
        if tok in ("-m", "--message") and i + 1 < len(tokens):
            messages.append(tokens[i + 1]); i += 1
        elif tok.startswith("--message="):
            messages.append(tok.split("=", 1)[1])
        elif re.fullmatch(r"-[A-Za-z]+m", tok) and i + 1 < len(tokens):
            # combined short flags ending in m (`-am`): the next token is the message
            messages.append(tokens[i + 1]); i += 1
        elif tok.startswith("-m") and len(tok) > 2:
            messages.append(tok[2:])
        elif tok in ("-F", "--file") and i + 1 < len(tokens):
            path = tokens[i + 1]
            if path == "-" or not os.path.isfile(path):
                sys.exit(1)
            messages.append(open(path, encoding="utf-8").read().rstrip("\n")); i += 1
    i += 1
if not messages:
    sys.exit(1)
sys.stdout.write("\n\n".join(m.strip("\n") for m in messages))
PY

BLOCKED="The whole Bash command was blocked, including any command chained before the commit (for example git add): run those again."

read -r -d '' FORMAT <<'PY' || true
import re, sys
msg = sys.stdin.read().rstrip("\n")
lines = msg.split("\n")
header, problems = lines[0], []
types = "feat|fix|refactor|docs|test|chore|revert"
if re.match(r"^[a-z]+(\([^)]*\))?!:", header):
    problems.append('header carries a "!" breaking-change marker; use a BREAKING CHANGE: footer')
elif not re.match(r"^(%s)(\([a-z0-9][a-z0-9._/-]*\))?: \S" % types, header):
    problems.append("header is not <type>(<scope>): <subject> with type one of %s and a lowercase scope" % types.replace("|", ", "))
if len(header) > 72:
    problems.append("header is %d characters; the limit is 72" % len(header))
if header.rstrip().endswith("."):
    problems.append("header ends with a period")
if len(lines) > 1 and lines[1].strip():
    problems.append("no blank line between the subject and the body")
for number, line in enumerate(lines[1:], 2):
    if len(line) > 72 and not re.search(r"https?://", line):
        problems.append("line %d is %d characters; wrap the body at 72" % (number, len(line)))
if sys.argv[1] == "1" and re.search(r"(?im)^(co-authored-by:.*\b(claude|anthropic|gpt|openai|gemini|copilot)\b|claude-session:)", msg):
    problems.append("AI collaboration trailer")
print("\n".join("- " + p for p in problems))
PY

# AI attribution: forbidden when the user's Claude Code settings turn commit attribution
# off (attribution.commit "" or includeCoAuthoredBy false), as the owner's do; allowed
# when Claude Code adds it, which is its default. Local, then project, then user settings:
# the first file that sets either key decides.
read -r -d '' ATTRIBUTION <<'PY' || true
import json, os, sys
project, home = sys.argv[1], sys.argv[2]
for path in (os.path.join(project, ".claude", "settings.local.json"),
             os.path.join(project, ".claude", "settings.json"),
             os.path.join(home, "settings.json")):
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, ValueError):
        continue
    if not isinstance(data, dict):
        continue
    commit = (data.get("attribution") or {}).get("commit") if isinstance(data.get("attribution"), dict) else None
    if commit is not None:
        print(1 if commit == "" else 0)
        sys.exit(0)
    if "includeCoAuthoredBy" in data:
        print(1 if data["includeCoAuthoredBy"] is False else 0)
        sys.exit(0)
print(0)
PY
no_ai_trailer=$(python3 -c "$ATTRIBUTION" "${CLAUDE_PROJECT_DIR:-$repo}" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" 2>/dev/null) || no_ai_trailer=0
if [ "$no_ai_trailer" = 1 ]; then
  rule4="4. Mentions of AI collaboration (e.g., Claude-Session, Co-Authored-By AI) are strictly forbidden."
else
  rule4="4. AI attribution (a Co-Authored-By trailer, a \"Generated with\" line) is allowed; do not comment on it."
fi

judgement_rules="1. Subject: imperative mood (\"add\", not \"added\"/\"adds\"); starts lowercase except proper nouns, brands, and acronyms; identifiers, file paths, and code tokens keep literal casing.
2. Body, if present: short, explaining what and why, not how. When the change took a default, a decision record belongs there: the choice, the alternative rejected, and what would reverse it. A violation is enumerating details the diff already shows (file lists, endpoint lists, env var wiring) or a body far longer than the change warrants (well over 150 words).
3. Task references (e.g., Jira tickets, GitHub issues like GM-111) are optional but must be placed at the very end of the message on a new line.
$rule4
5. The message must be in English, professional, and free of profanity."
answer_format="Reply with exactly APPROVE or REJECT on the first line; if REJECT, list each violation on the following lines as a \"- R<n>: \" bullet, where <n> is the number of the rule above that the message breaks, then output a line that is exactly FIXED: followed by a corrected commit message (subject, plus body only if the original had one) that preserves the original intent and complies with every rule. Output nothing else."

if [ -n "$gh_msg" ]; then
  msg=$gh_msg
else
  msg=$(printf '%s' "$cmd" | python3 -c "$EXTRACT" 2>/dev/null) || msg=""
fi
if [ -n "$msg" ]; then
  format=$(printf '%s' "$msg" | python3 -c "$FORMAT" "$no_ai_trailer" 2>/dev/null) || format=""
  if [ -n "$format" ]; then
    {
      echo "Commit message rejected by the format check (measured, not model-judged):"
      printf '%s\n' "$format"
      echo "$BLOCKED"
    } >&2
    exit 2
  fi
  # A lowercase first letter settles the casing rule by measurement: luna
  # flagged "chore: snapshot consolidated skills" as uppercase on 1 of 3 runs.
  # An uppercase one stays with the model, which can tell a brand or acronym.
  rules="$judgement_rules"
  subject=$(printf '%s\n' "$msg" | head -n 1 | sed 's/^[^:]*: //')
  case "$subject" in
    [a-z]*) rules=$(printf '%s\n' "$judgement_rules" | sed 's/; starts lowercase except proper nouns, brands, and acronyms; identifiers, file paths, and code tokens keep literal casing\./. Casing is already verified; do not comment on it./') ;;
  esac
  prompt="You are reviewing a git commit message. Its format is already verified by code - the header shape and type, its length, the absence of a \"!\" marker and of a trailing period, the blank line after the subject, and the 72-column wrap. Do not judge or comment on any of those. Review only these rules:
$rules

Commit message:
$msg

Do not use any tools. Approve unless there is a clear violation. $answer_format"
else
  # The message cannot be read off the command: pass unreviewed, no model call.
  exit 0
fi

# Engines: the seats of the role commit-msg-review, in order (by default an
# external medium advisor, then a Claude medium advisor). The first usable
# verdict wins; the next seat runs only when the previous one returned nothing
# usable (quota, capacity, outage, missing binary). No verdict fails open.
# Budget: 45s for an external engine and 60s for claude, under the 150s hook
# timeout in hooks.json.
seats=$(starterkit-role commit-msg-review 2>&1)

# bounded SECS CMD...: perl's alarm survives exec; macOS ships no timeout(1). Without
# perl the hook timeout in hooks.json is the only bound.
bounded() {
  local secs=$1; shift
  if command -v perl >/dev/null 2>&1; then perl -e 'alarm shift; exec @ARGV' "$secs" "$@"; else "$@"; fi
}

# run_engine MODEL LANE: the raw answer of one engine.
run_engine() {
  local model=$1 lane=$2 out
  case "$lane" in
    codex)
      command -v codex >/dev/null 2>&1 || return 1
      out=$(mktemp) || return 1
      # stdin with no prompt argument is the whole prompt; -o keeps only the answer.
      printf '%s' "$prompt" | COMMIT_MSG_REVIEW_ACTIVE=1 bounded 45 \
        codex exec --ephemeral --skip-git-repo-check --ignore-user-config -s read-only \
        -m "$model" -c model_reasoning_effort="low" -o "$out" >/dev/null 2>&1
      cat "$out"; rm -f "$out" ;;
    claude)
      command -v claude >/dev/null 2>&1 || return 1
      # --setting-sources "" loads no user hooks, so the review cannot re-enter itself.
      printf '%s' "$prompt" | COMMIT_MSG_REVIEW_ACTIVE=1 bounded 60 \
        claude -p --model "$model" --effort medium --setting-sources "" --tools "" 2>/dev/null ;;
    openrouter)
      command -v openrouter-cli >/dev/null 2>&1 || return 1
      # A model without "/" is an openrouter-cli tier, not a model id.
      case "$model" in */*) set -- -m "$model" ;; *) set -- -t "$model" ;; esac
      printf '%s' "$prompt" | COMMIT_MSG_REVIEW_ACTIVE=1 bounded 45 \
        openrouter-cli --caller commit-msg-review "$@" 2>/dev/null ;;
    *) return 1 ;;
  esac
}

# What makes an engine "failed" is an unusable verdict, not a matched error
# string: CLI error wording changes between versions, an answer that is neither
# APPROVE nor REJECT does not. A genuine REJECT from any engine is final and
# never falls through.
#
# Models sometimes prepend blank lines or markdown emphasis; judge by the exact
# first word, cleaned - "REJECTED: service unavailable" is a reviewer error,
# not a rejection, and "cannot APPROVE" must not approve.
verdict=""
word=""
used=""
while IFS=$'\t' read -r model lane alias; do
  [ -n "$model" ] || continue
  if [ "$model" = none ]; then
    add_note "an engine was skipped: $lane."
    continue
  fi
  case "$lane" in claude|codex|openrouter) ;; *)
    add_note "starterkit-role gave no engine: $model $lane."
    continue ;;
  esac
  raw=$(run_engine "$model" "$lane") || raw=""
  if [ -z "$raw" ]; then
    add_note "$alias ($lane) gave no answer."
    continue
  fi
  cleaned=$(printf '%s\n' "$raw" | awk '!/^[[:space:]]*```/' | awk 'p||NF{p=1; print}')
  first=$(printf '%s\n' "$cleaned" | tr -d '*`' | awk 'NF{print; exit}')
  candidate=$(printf '%s\n' "$first" | awk '{gsub(/[^A-Za-z]/, "", $1); print toupper($1)}')
  case "$candidate" in
    APPROVE|REJECT) verdict="$cleaned"; word="$candidate"; used="$lane $model"; break ;;
  esac
  add_note "$alias ($lane) gave no usable verdict."
done <<< "$seats"

# No engine produced a verdict: fail open, an API outage must never brick commits.
if [ -z "$word" ]; then
  add_note "no engine gave a verdict; the message was not reviewed."
  finish
fi

case "$word" in
  APPROVE) finish ;;
  REJECT)
    violations=$(printf '%s\n' "$verdict" | awk 'NR>1 && /^\**FIXED\**:?/{exit} NR>1{print}')
    fixed=$(printf '%s\n' "$verdict" | awk 'f{print} /^\**FIXED\**:?/{sub(/^\**FIXED\**:?\**[[:space:]]*/, ""); if ($0!="") print; f=1}')
    # Block only on a substantive rejection: at least one "- " bullet or a
    # non-blank correction. Bare REJECT, whitespace, or stray prose after a
    # REJECT-ish first line is a malformed reply, not a verdict: fail open.
    # A violation must name the rule it breaks; luna's false rejects named none.
    has_bullets=$(printf '%s\n' "$violations" | grep -cE '^[[:space:]]*- \**R[0-9]+' || true)
    [ "$has_bullets" -eq 0 ] && finish
    # A REJECT whose own reasoning ends in APPROVE talked itself out of the
    # rejection (luna, 2026-10-10: "... no other violations. APPROVE.").
    # APPROVE must open the line or follow a sentence end, so "cannot APPROVE"
    # and "DISAPPROVE" still reject; only the text before FIXED: counts.
    if printf '%s\n' "$violations" | awk 'NF{last=$0} END{exit !(last ~ /(^|[.!?][[:space:]]+)[*]*APPROVE[.!]?[*]*[[:space:]]*$/)}'; then
      finish
    fi
    # A "correction" identical to the message is a REJECT that found nothing:
    # luna has answered "No clear violations found" under a REJECT header.
    if [ -n "${msg:-}" ] && [ "$(printf '%s' "$fixed" | tr -d '[:space:]')" = "$(printf '%s' "$msg" | tr -d '[:space:]')" ]; then
      finish
    fi
    {
      echo "Commit message rejected by AI review ($used). Violations:"
      printf '%s\n' "$violations"
      if [ -n "$fixed" ]; then
        echo ""
        echo "Reviewer-corrected message (same rules, intent preserved). Retry the"
        echo "commit with it verbatim, adjusting only if it misstates the change:"
        echo ""
        printf '%s\n' "$fixed"
      fi
      echo "$BLOCKED"
      [ -z "$notes" ] || echo "Note: $notes"
    } >&2
    exit 2
    ;;
  *) finish ;;
esac
