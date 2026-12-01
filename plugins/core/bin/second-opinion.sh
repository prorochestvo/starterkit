#!/usr/bin/env bash
# Second-opinion review flow.
#
# Sends a change to reviewers outside the Anthropic family — OpenRouter models
# picked by --tier, or named with --or — and merges their verdicts into one
# ranked report, marking which findings more than one reviewer arrived at
# independently.
#
# The reviewers come from starterkit-role (roles tie-break, tie-break-3, tie-break-4) and
# the transcriber from the role normalizer. A seat that resolves to the claude lane is not
# called here: the note names it, for a claude -p call by the caller. With no reviewer
# outside the Anthropic family (a Claude-only configuration), the run is skipped with a
# note and exit 0.
#
# The reviewers get exactly the material assembled here and nothing else: no
# workspace, no shell, no file access. That is deliberate: context is cheaper to
# assemble than a reviewer with a shell in your repository is to trust; use
# --full when the diff alone is too thin to judge.
set -euo pipefail

# This file's real directory, so a link on PATH still finds the sibling helpers
# (stock macOS has no realpath).
src="${BASH_SOURCE[0]}"
while [ -L "$src" ]; do
  dir="$(cd -P "$(dirname "$src")" && pwd)"
  src="$(readlink "$src")"
  case "$src" in /*) ;; *) src="$dir/$src" ;; esac
done
BIN="$(cd -P "$(dirname "$src")" && pwd)"
unset src dir
SCHEMA="$BIN/second-opinion-schema.json"
NORM_SCHEMA="$BIN/second-opinion-normalize-schema.json"
MERGE="$BIN/second-opinion-merge.py"
ROLE="$BIN/starterkit-role"
# openrouter-cli: it can ask for reasoning, which Gemini requires (it answers 400 without).
# The name is looked up on PATH, as starterkit-role does when it checks the lane; this
# directory comes last, so the copy next to this file is the fallback.
export PATH="$PATH:$BIN"
OPENROUTER="openrouter-cli"

TARGET="working"
QUESTION=""
REPO=""
OUT=""
FULL=0
KEEP=0
TIER=2
TIMEOUT="300s"
ALLOW_SECRETS=0
MAX_BYTES=$((512 * 1024))
OR_MODELS=()

die() { printf 'second-opinion: %s\n' "$*" >&2; exit 1; }
note() { printf '%s\n' "$*" >&2; }

# role NAME: the seats of a starterkit-role role, one "MODEL<tab>LANE<tab>ALIAS" or
# "none<tab>REASON" line each. Exit 2 from the resolver (bad config) stops the run.
role() {
  local out rc=0
  out="$("$ROLE" "$1")" || rc=$?
  [ "$rc" -le 1 ] || die "starterkit-role $1 failed (exit $rc); run starterkit-role --list"
  printf '%s\n' "$out"
}

usage() {
  cat <<'USAGE'
second-opinion.sh — have non-Anthropic reviewers critique a change

  -t, --target SPEC   what to review (default: working)
        working         uncommitted changes to tracked files (git diff HEAD)
        staged          git diff --cached
        branch[:BASE]   git diff BASE...HEAD, BASE defaults to the default branch
                        (starterkit-role --branches default)
        commit:REF      git show REF
        files:A,B,C     full contents of the listed files
        -               read the material from stdin

      --or MODEL      OpenRouter reviewer, repeatable, through openrouter-cli at high reasoning
      --tier N        the escalation step of a contested call, used when --or is not given
                      (default 2); the reviewers come from starterkit-role:
                        2  the two reviewers disagree: role tie-break
                        3  high cost of error (security, architecture, R# rules): role tie-break-3
                        4  still ambiguous after 3: role tie-break-4; a claude seat of the role
                           is named in a note: ask it through claude -p yourself, it is in the
                           Anthropic family this flow excludes

  -q, --question T    what to focus on, or the claim to check; @file to read it from a file
      --full          append the current full contents of every file the diff touches
  -C, --repo DIR      repository root (default: git toplevel of the working directory)

  -o, --out FILE      merged JSON report (default: alongside the run directory)
      --timeout DUR   per-reviewer timeout (default 300s)
      --keep          keep the per-reviewer raw output directory
      --allow-secrets skip the credential scan on the outgoing material

Reviewers outside your machine see the material. The credential scan is a
backstop, not a guarantee: check what you are sending.
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    -t|--target) TARGET="$2"; shift 2 ;;
    --or) OR_MODELS+=("$2"); shift 2 ;;
    --tier) TIER="$2"; shift 2 ;;
    -q|--question) QUESTION="$2"; shift 2 ;;
    -C|--repo) REPO="$2"; shift 2 ;;
    -o|--out) OUT="$2"; shift 2 ;;
    --timeout) TIMEOUT="$2"; shift 2 ;;
    --full) FULL=1; shift ;;
    --keep) KEEP=1; shift ;;
    --allow-secrets) ALLOW_SECRETS=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

# The escalation ladder comes from the tie-break roles, applied only when --or was not
# given, so --or alone still means "these reviewers and nothing else".
case "$TIER" in 2) tie_role=tie-break ;; 3|4) tie_role="tie-break-$TIER" ;; *) die "--tier must be 2, 3 or 4" ;; esac
if [ ${#OR_MODELS[@]} -eq 0 ]; then
  skipped=""
  seats="$(role "$tie_role")"
  while IFS=$'\t' read -r model lane alias; do
    [ -n "$model" ] || continue
    case "$model:$lane" in
      none:*) skipped="$skipped
  - $lane" ;;
      *:openrouter) OR_MODELS+=("$model") ;;
      *:claude) note "second-opinion: $tie_role also names $alias (claude lane); this flow excludes the Anthropic family, so ask it through claude -p yourself" ;;
      *) skipped="$skipped
  - $alias on the $lane lane: second-opinion.sh calls OpenRouter only" ;;
    esac
  done <<< "$seats"
  [ -z "$skipped" ] || note "second-opinion: seats of $tie_role skipped:$skipped"
  if [ ${#OR_MODELS[@]} -eq 0 ]; then
    note "second-opinion: skipped - no reviewer outside the Anthropic family is available for $tie_role. NOTHING WAS REVIEWED. Configure an openrouter tier in starterkit.json, or pass --or MODEL."
    exit 0
  fi
fi

# Schema compliance is a per-model courtesy, not a guarantee: some models answer
# in a markdown table whatever the prompt asks. Rather than restrict the roster
# to well-behaved models, prose answers get a second cheap pass that transcribes
# them into the schema without judging them. The transcriber is the role normalizer,
# on the openrouter lane only.
NORMALIZER=""
seats="$(role normalizer)"
IFS=$'\t' read -r model lane alias <<< "$seats"
if [ "$lane" = openrouter ]; then
  NORMALIZER="$model"
else
  normalizer_problem="${lane:-no seat}"
  [ "$model" = none ] || normalizer_problem="$alias is on the $lane lane, not openrouter"
fi
case "$QUESTION" in
  @*) QUESTION="$(cat "${QUESTION#@}")" ;;
esac

command -v "$OPENROUTER" >/dev/null 2>&1 || die "missing OpenRouter client: $OPENROUTER"
[ -r "$SCHEMA" ] || die "missing schema: $SCHEMA"
[ -r "$NORM_SCHEMA" ] || die "missing transcription schema: $NORM_SCHEMA"
[ -r "$MERGE" ] || die "missing merger: $MERGE"

# ---------------------------------------------------------------- material ---

if [ "$TARGET" != "-" ]; then
  if [ -z "$REPO" ]; then
    REPO="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  fi
  [ -n "$REPO" ] || die "not inside a git repository; pass -C DIR or use -t -"
fi

# mktemp rather than a name built from $$: on a host where TMPDIR is unset the
# run directory lands in a world-writable /tmp, where a predictable name lets
# anyone pre-create it full of symlinks and have the first `: >` truncate
# whatever they point at.
RUN="$(mktemp -d "${TMPDIR:-/tmp}/second-opinion.XXXXXXXX")"
if [ "$KEEP" = 0 ]; then
  # find rather than a glob: `*` skips dotfiles, so a dotfile in the run
  # directory would defeat the rmdir and strand the whole tree.
  trap 'find "$RUN" -mindepth 1 -delete 2>/dev/null; rmdir "$RUN" 2>/dev/null || true' EXIT
fi

# Paths are collected NUL-delimited: git C-quotes any name holding a tab, a
# newline or a non-ASCII byte, and a quoted name fails every later -r test, so a
# line-based list drops exactly the files whose contents are hardest to guess at.
TOUCHED="$RUN/touched"
: > "$TOUCHED"

material=""
case "$TARGET" in
  -)
    material="$(cat)"
    ;;
  working)
    material="$(git -C "$REPO" diff HEAD)"
    git -C "$REPO" diff HEAD -z --name-only > "$TOUCHED"
    ;;
  staged)
    material="$(git -C "$REPO" diff --cached)"
    git -C "$REPO" diff --cached -z --name-only > "$TOUCHED"
    ;;
  branch|branch:*)
    base="${TARGET#branch}"; base="${base#:}"
    if [ -z "$base" ]; then
      base="$("$ROLE" --branches default --repo "$REPO" | head -n 1 || true)"
      case "$base" in none*|"") die "no default branch (${base#none?}); pass -t branch:BASE" ;; esac
    fi
    git -C "$REPO" rev-parse --verify "$base" >/dev/null 2>&1 || die "no such base ref: $base"
    material="$(git -C "$REPO" diff "$base...HEAD")"
    git -C "$REPO" diff "$base...HEAD" -z --name-only > "$TOUCHED"
    ;;
  commit:*)
    ref="${TARGET#commit:}"
    git -C "$REPO" rev-parse --verify "$ref" >/dev/null 2>&1 || die "no such ref: $ref"
    material="$(git -C "$REPO" show "$ref")"
    git -C "$REPO" show -z --name-only --format= "$ref" > "$TOUCHED"
    ;;
  files:*)
    # tr leaves the last element unterminated, and `read -d ''` needs the
    # delimiter to hand the value to the loop body at all.
    { printf '%s' "${TARGET#files:}" | tr ',' '\0'; printf '\0'; } > "$TOUCHED"
    while IFS= read -r -d '' f; do
      [ -n "$f" ] || continue
      path="$REPO/$f"
      [ -r "$path" ] || path="$f"
      [ -r "$path" ] || die "cannot read file: $f"
      material="$material
--- FILE $f ---
$(cat "$path")
"
    done < "$TOUCHED"
    ;;
  *) die "unknown target: $TARGET (try --help)" ;;
esac

[ -n "$(printf '%s' "$material" | tr -d '[:space:]')" ] || die "nothing to review for target '$TARGET'"

if [ "$FULL" = 1 ]; then
  while IFS= read -r -d '' f; do
    [ -n "$f" ] || continue
    [ -r "$REPO/$f" ] || continue
    material="$material

--- CURRENT FULL CONTENTS: $f ---
$(cat "$REPO/$f")"
  done < "$TOUCHED"
fi

size=$(printf '%s' "$material" | wc -c | tr -d ' ')
if [ "$size" -gt "$MAX_BYTES" ]; then
  die "material is ${size} bytes, over the ${MAX_BYTES} limit; narrow the target or drop --full"
fi

# --------------------------------------------------------- credential scan ---

if [ "$ALLOW_SECRETS" = 0 ]; then
  hits="$(printf '%s' "$material" | grep -nEi \
    -e '(api[_-]?key|secret|passwd|password|token|credential)[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']{8,}' \
    -e 'sk-[A-Za-z0-9_-]{20,}' \
    -e 'gh[pousr]_[A-Za-z0-9][A-Za-z0-9_.-]{14,}[A-Za-z0-9]' \
    -e 'github_pat_[A-Za-z0-9_]{16,}' \
    -e 'AKIA[0-9A-Z]{16}' \
    -e 'xox[baprs]-[A-Za-z0-9-]{10,}' \
    -e 'BEGIN [A-Z ]*PRIVATE KEY' \
    | cut -d: -f1 | tr '\n' ' ' || true)"
  if [ -n "$hits" ]; then
    note "second-opinion: possible credentials on lines: $hits"
    note "second-opinion: refusing to send. Inspect those lines, then re-run with --allow-secrets if they are false positives."
    exit 2
  fi
fi

# ------------------------------------------------------------------ prompt ---

read -r -d '' INSTRUCTION <<'PROMPT' || true
You are an independent reviewer brought in for a second opinion on a change
another AI assistant produced. You are not the author and owe the author nothing.

Report only defects you can point at concretely, each with the location, what is
wrong, and the concrete failure it causes: inputs or state leading to wrong
behaviour. Severity is P0 for data loss, a security hole, or breakage on the
common path; P1 for wrong under a realistic input; P2 for maintainability, a
missing test, or a broken contract; P3 for a nit. Rank most severe first.

Mark a finding "confirmed" only when the material on hand proves it. Anything
resting on code you were not shown is "unverified", and you must say what
evidence would settle it. Do not invent findings to appear diligent: if the
change is correct, say so and return an empty findings list. No summary of what
the code does, no praise, no restating the request.

You have no file access, no shell and no tools, and the paths named below do not
exist where you are running. Everything you are given is in the material. Reason
from the material alone, and mark as "unverified" whatever it does not settle.
PROMPT

if [ -n "$QUESTION" ]; then
  context="What the author wants checked:
$QUESTION"
else
  context="No focus was supplied; judge the change on its own terms."
fi

prompt="$INSTRUCTION

$context

--- BEGIN MATERIAL ---
$material
--- END MATERIAL ---"

# ----------------------------------------------------------------- reviews ---

[ -n "$OUT" ] || OUT="$RUN/report.json"

manifest="$RUN/manifest.json"

# A stalled OpenRouter connection would otherwise hang `wait` for as long as the
# API cares to keep the socket open, holding the whole panel hostage.
case "$TIMEOUT" in
  *m) OPENROUTER_TIMEOUT=$(( ${TIMEOUT%m} * 60 )) ;;
  *s) OPENROUTER_TIMEOUT="${TIMEOUT%s}" ;;
  *[0-9]) OPENROUTER_TIMEOUT="$TIMEOUT" ;;
  *) OPENROUTER_TIMEOUT=300 ;;
esac
: > "$RUN/entries"
: > "$RUN/files"

slug() { printf '%s' "$1" | tr '/:' '__'; }

note "second-opinion: ${size} bytes to ${#OR_MODELS[@]} OpenRouter reviewer(s)..."

# The index keeps the path unique when the same model is listed twice, which is
# a legitimate way to ask one model for two independent passes; without it both
# subshells would write the same file concurrently and corrupt each other.
idx=0

# Repeated models get a distinct label as well as a distinct file. The merger
# refuses to cluster two findings from one reviewer, so without this a second
# pass of the same model could never corroborate the first — and corroboration
# is the only thing a repeated pass is for.
label_for() {
  if grep -Fq "\"reviewer\":\"$1\"" "$RUN/entries" 2>/dev/null; then
    printf '%s#%s' "$1" "$2"
  else
    printf '%s' "$1"
  fi
}

schema_text="$(cat "$SCHEMA")"
or_prompt="$prompt

Respond with a single JSON object and nothing else, matching this schema:
$schema_text"
for m in "${OR_MODELS[@]}"; do
  idx=$((idx + 1))
  f="$RUN/or.$idx.$(slug "$m").json"
  label="$(label_for "$m" "$idx")"
  printf '{"reviewer":"%s","engine":"openrouter","file":"%s"}\n' "$label" "$f" >> "$RUN/entries"
  printf '%s\t%s\n' "$label" "$f" >> "$RUN/files"
  (
    printf '%s' "$or_prompt" | "$OPENROUTER" --caller second-opinion -m "$m" --think high -n 16000 --timeout "$OPENROUTER_TIMEOUT" > "$f" 2> "$f.err" || true
  ) &
done

wait

# Transcribe any reviewer that answered in prose. This judges nothing: the
# normalizer is told to carry findings across verbatim, so a reviewer's opinion
# survives its refusal to fill in a schema.
NORMALIZE="$BIN/second-opinion-normalize.py"
while IFS=$'\t' read -r reviewer f; do
  [ -n "$f" ] || continue
  engine="openrouter"
  if prose="$(python3 "$NORMALIZE" check "$f" "$engine")"; then
    if [ -z "$NORMALIZER" ]; then
      note "second-opinion: $reviewer answered in prose and no transcriber is available ($normalizer_problem); its findings are lost"
      python3 -c 'import json,sys; print(json.dumps({"status": "ERROR",
        "error": "no transcriber for the prose answer of %s" % sys.argv[1]}))' "$reviewer" > "$f"
      continue
    fi
    note "second-opinion: $reviewer answered in prose, transcribing with $NORMALIZER"
    printf 'Transcribe the code review below into the required schema. Carry every
finding across exactly as written: do not add findings, do not drop findings, do
not re-judge severity or confidence. Where the review omits a field, infer the
most conservative value it supports. The overall verdict is "approve" only if
the review reports no P0 and no P1.

First decide whether the text is a review at all. If it is a refusal, an
apology, an error, a request for more material, a plan for a review not yet
done, or anything else that does not actually report on code, set is_review to
false, say in "reason" what it is instead, and leave findings empty. Never
transcribe a non-review into an approval.

Respond with a single JSON object and nothing else, matching this schema:
%s

--- REVIEW TEXT ---
%s' "$(cat "$NORM_SCHEMA")" "$prose" | "$OPENROUTER" --caller second-opinion -m "$NORMALIZER" -n 16000 \
      --timeout "$OPENROUTER_TIMEOUT" \
      > "$f.norm" 2> "$f.norm.err" || true
    # normalize.py stamps the file itself when it rejects a transcription, but it
    # cannot do so if it never runs or dies on a signal. Stamping again here costs
    # nothing and closes the one gap that would leave mineable prose on disk.
    if ! python3 "$NORMALIZE" apply "$f" "$engine" "$f.norm"; then
      note "second-opinion: transcription failed for $reviewer; its findings are lost"
      python3 -c 'import json,sys; print(json.dumps({"status": "ERROR",
        "error": "transcription failed for %s" % sys.argv[1]}))' "$reviewer" > "$f"
    fi
  fi
done < "$RUN/files"

python3 -c 'import json,sys
print(json.dumps([json.loads(l) for l in open(sys.argv[1]) if l.strip()]))' "$RUN/entries" > "$manifest"

merge_rc=0
python3 "$MERGE" "$manifest" "$OUT" || merge_rc=$?

for e in "$RUN"/*.err; do
  [ -s "$e" ] || continue
  note ""
  note "stderr from $(basename "$e" .err):"
  sed 's/^/    /' "$e" >&2
done

if [ "$KEEP" = 1 ]; then
  note ""
  note "raw reviewer output kept in $RUN"
fi
exit "$merge_rc"
